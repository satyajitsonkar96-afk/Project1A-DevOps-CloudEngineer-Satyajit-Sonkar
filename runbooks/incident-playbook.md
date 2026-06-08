# Incident Response Playbook

This document defines NovaPay Digital Bank’s incident management protocol, severity classifications, communication templates, and includes the postmortem report for the **Friday 5:07 PM Incident**.

---

## 1. Incident Severity Classifications & Response SLAs

| Severity | Description | Response SLA | Mitigation target |
| :--- | :--- | :---: | :---: |
| **SEV 1 - Critical** | Core banking services (payments, deposits) are offline or degraded for >5% of customers. | **< 5 mins** | < 15 mins |
| **SEV 2 - High** | Major system component degraded (e.g., card registration offline), but core payment processing remains operational. | **< 10 mins** | < 1 hour |
| **SEV 3 - Medium** | Non-critical service degraded (e.g., monthly statement downloads are slow). | **< 30 mins** | < 4 hours |
| **SEV 4 - Low** | Minor UI or cosmetic bugs. No impact on banking transactions. | **< 4 hours** | Next sprint |

---

## 2. 7-Step Incident Response Workflow

```
Step 1: Detection & Alerting (Prometheus -> PagerDuty)
     |
     v
Step 2: Triage & Severity Assessment (Assign Commander)
     |
     v
Step 3: Internal Communications (Notify CISO, VP Eng)
     |
     v
Step 4: Containment & Rollback (Initiate Istio traffic switch)
     |
     v
Step 5: Recovery Verification (Verify HTTP status 200, logs clean)
     |
     v
Step 6: Customer & External Comms (Status Page update, RBI reporting)
     |
     v
Step 7: Postmortem & Remediation (Root cause analysis, pipeline fixes)
```

---

## 3. Communication Templates

### SEV 1 Internal Broadcast (Slack/Email)
```
[INCIDENT IN PROGRESS - SEV 1] Core Payment Services Degradation
- Incident Commander: [Name]
- Bridge Link: [Zoom/Teams URL]
- Summary: Core payment transactions experiencing high timeout rates. The automated rollback runner has been triggered. Triaging root cause.
```

### SEV 1 Customer-Facing Status Page Update
```
Investigating: We are currently experiencing transaction delays on payment transfers. Our engineering team is investigating the issue. Card payments and ATMs remain unaffected. Next update in 15 minutes.
```

### RBI Incident Notification Template (Required for outages exceeding 30 minutes)
```
To: Reserve Bank of India - Technology Risk Oversight Department
Subject: Incident Notification - NovaPay Digital Bank

Regulated Entity Name: NovaPay Digital Bank
Date/Time of Outage: [YYYY-MM-DD] [HH:MM] IST
Total Duration: [Minutes]
Impacted Services: Core UPI / Payment Gateway
Root Cause: [Summary]
Remediation Action: Automated pipeline rollback executed. Traffic successfully restored.
```

---

## 4. Friday 5:07 PM Incident Postmortem Report

### Incident Metadata
*   **Incident Title:** Connection Pool Exhaustion & Payment Gateway Timeouts during Hotfix Rollout
*   **Severity:** SEV 1 - Critical
*   **Date:** Friday, June 8th, 2026
*   **Trigger Time:** 5:07 PM IST
*   **Mitigation Time:** 5:12 PM IST
*   **Total Outage Duration:** 5 minutes
*   **Impact:** 12% of customer transaction requests returned HTTP 500 errors.

### Chronological Timeline of Events

*   **17:00 IST:** Developer merges a "critical hotfix" directly into the production branch, bypassing the staging environment validation. The hotfix intended to resolve a minor downstream API mapping bug.
*   **17:07 IST:** The canary deployment goes live (1% of traffic routed to the new code).
*   **17:08 IST:** SRE monitoring detects a simultaneous spike in database connections on the PostgreSQL primary node and down-stream payment gateway timeouts. The following alerts fire in Prometheus:
    *   `ALERT: HTTP 500 error rate at 12%` (Critical Threshold: 5%)
    *   `ALERT: PostgreSQL connection pool exhaustion on primary` (High)
    *   `ALERT: Downstream payment gateway timeout rate at 35%` (Critical)
*   **17:09 IST:** SRE team triages the alerts. Incident Commander classifies the event as **SEV 1 - Critical** and initiates the war room bridge.
*   **17:10 IST:** The automated pipeline rollback runner (triggered by the HTTP 500 error rate alert) initiates traffic re-routing.
*   **17:11 IST:** Istio VirtualService weights are updated, routing 100% of production traffic back to the stable container images.
*   **17:12 IST:** Connection pool usage drops to normal. Error rate drops to 0%. Incident is mitigated.
*   **17:30 IST:** SRE team logs the Incident details and opens this postmortem review.

### Root Cause Analysis

1.  **Direct Main Push (The Human Vector):** The developer bypassed standard code review and staging verification because branch protection rules on `main` had temporary exceptions enabled for hotfixes.
2.  **Missing Database Connection Leak Detection (The Software Vector):** The hotfix code introduced an database connection leak in the Spring Boot Hibernate interceptor. The connection pooler (`pgBouncer`) became saturated, exhausting active database slots.
3.  **Downstream Gateway Timeout Cascade:** Because database connections were blocked, the microservice could not write audit records, causing outbound HTTP threads contacting the payment gateway to block, triggering timeouts.

### Pipeline Gates: What Bypassed vs What Saved Us?

*   **Bypassed Gate:** SAST/Quality and Container scanning gates were run, but since the developer merged directly, there was no staging soak phase to execute integration or DAST tests which would have caught database locks.
*   **What Saved Us:** The **Category A Automated Rollback Gate** worked as designed. Within 3 minutes of the error rate breaching the 5% threshold, Prometheus metrics triggered Alertmanager, which routed the instruction to the Istio VirtualService router to shift traffic.

### Action Items & Corrective Remediations

- [x] **Enforce Strict Branch Protection:** Remove all administrator bypass allowances. All hotfixes *must* run through an expedited staging integration pipeline before merging.
- [x] **Implement OPA Policy for Resource Limits:** Write and deploy OPA Rego rules to reject deployments with missing memory limits and pool caps.
- [x] **Enable Lock Timeout Policies:** Enforce `SET lock_timeout = '2s'` on all Spring Boot database transactions to prevent locking tables during high volumes.

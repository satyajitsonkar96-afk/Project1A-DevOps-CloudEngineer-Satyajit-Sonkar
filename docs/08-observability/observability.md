# Deliverable 8: Observability & DORA Metrics Strategy

To establish audit-ready transparency and maintain high availability, NovaPay Digital Bank implements a comprehensive observability stack based on **Prometheus**, **Grafana**, and **OpenTelemetry**. This document details the monitoring metrics, dashboards design, and alerting paths.

---

## 1. DORA Metrics Implementation

We track the four DORA metrics to measure our delivery performance and stability against elite industry standards:

```
[DORA Metrics Architecture]
   |
   +--> Deployment Frequency (DF) -------> Target: Multiple times per day
   |
   +--> Lead Time for Changes (LTFC) ----> Target: < 2 hours (Commit to Prod)
   |
   +--> Change Failure Rate (CFR) -------> Target: < 5% (Rollback Frequency)
   |
   +--> Mean Time to Restore (MTTR) ------> Target: < 15 minutes (Auto-rollback)
```

1.  **Deployment Frequency (DF):**
    *   *Measurement:* Daily count of successful deployments to the `production` namespace.
    *   *Elite Target:* Multiple deployments per day.
2.  **Lead Time for Changes (LTFC):**
    *   *Measurement:* Average timestamp difference: Commit Merge to Main $\rightarrow$ Production deployment completion.
    *   *Elite Target:* $< 2$ hours.
3.  **Change Failure Rate (CFR):**
    *   *Measurement:* (Number of rollbacks + number of hotfixes deployed) / Total number of production deployments.
    *   *Elite Target:* $< 5\%$.
4.  **Mean Time to Restore (MTTR):**
    *   *Measurement:* Average timestamp difference: Prometheus alert firing $\rightarrow$ automated/manual rollback verification.
    *   *Elite Target:* $< 15$ minutes.

---

## 2. 15+ Pipeline-Specific Metrics

We collect metrics across three key delivery categories:

### A. Build Metrics
1.  **Build Success Rate:** Ratio of successful CI pipeline runs to total runs. (Target: $> 95\%$).
2.  **Unit Test Pass Rate:** Number of passing unit tests / Total unit tests executed. (Target: $100\%$).
3.  **Code Coverage Percentage:** Line and branch coverage reported by JaCoCo. (Target: $\ge 80\%$).
4.  **Build Execution Duration:** Total time required to compile and build containers. (Target: $< 10$ minutes).
5.  **Flaky Test Index:** Identification of test cases that fail and pass on the same commit hash.

### B. Compliance Metrics
6.  **Quality Gate Pass Rate:** Percentage of SonarQube runs that pass the security profile gate on the first run.
7.  **Open CVE Count:** Count of unresolved CVEs in the staging container registry. (Target: $0$).
8.  **License Violation Count:** Number of third-party dependencies violating license blacklists. (Target: $0$).
9.  **OPA Admission Rejections:** Daily count of pods rejected by the Kubernetes OPA admission controller.
10. **Bypassed Gate Count:** Count of exceptions approved by the CISO or Tech Leads. (Target: $< 1$ per month).

### C. Deployment Metrics
11. **Deployment Success Rate:** Percentage of deployments that reach 100% traffic without triggering a rollback.
12. **Canary Promotion Speed:** Time taken to advance from 1% canary weight to 100% stable weight.
13. **Rollback Execution Duration:** Time between rollback trigger and complete traffic redirection. (Target: $< 2$ minutes).
14. **Connection Pool Usage:** Max connections utilized on PostgreSQL databases during deployment. (Target: $< 80\%$).
15. **Istio HTTP 5xx Count:** Total server-side error counts captured at the ingress gateway.

---

## 3. Dashboard Designs (3 Panels)

We define three custom Grafana dashboards to serve different stakeholders:

### 1. Engineering Operations Dashboard (Real-time Pipeline & Infrastructure)
*   **Target Audience:** SREs, Developers, and DevOps Engineers.
*   **Metrics Shown:**
    *   Active pipeline run statuses (Build, Scan, Test, Deploy).
    *   Container health (CPU/Memory utilization per pod, Kubernetes restart logs).
    *   Application metrics (HTTP requests per second, HTTP 500 error rates, latency percentiles p50/p90/p99).
    *   PostgreSQL connection pool depth and cache hit rates on Redis.

### 2. Management Executive Dashboard (Software Delivery Performance)
*   **Target Audience:** CTO, VP of Engineering, and Release Managers.
*   **Metrics Shown:**
    *   Weekly DORA scorecard (Deployment Frequency, Lead Time, CFR, MTTR).
    *   SLA compliance rates per microservice.
    *   Cloud cost forecasting (Terraform Infracost estimates vs actual spending).
    *   Developer velocity metrics (commit volume, PR triage time).

### 3. Regulatory Audit Dashboard (Audit-Ready Compliance Evidence)
*   **Target Audience:** Compliance Officers, Internal Auditors, and RBI Inspectors.
*   **Metrics Shown:**
    *   History of code deployment approvals showing dual signatures (VP Eng + CISO).
    *   Cryptographic signature hashes verifying Cosign container image validation.
    *   History of OPA policy evaluations and exceptions granted.
    *   SBOM artifact references for all container images currently running in production.

---

## 4. Alerting & Escalation Paths

Alerts are routed dynamically based on severity:

```
[Metric Breach] 
   |
   +--> Critical (SEV 1) ----> Auto-Rollback + PagerDuty Pager (Ops Team)
   |
   +--> High (SEV 2) --------> Slack notification + PagerDuty Alert (SRE Team)
   |
   +--> Warning (SEV 3) -----> Slack Alert (Developer Channel)
```

1.  **Critical (SEV 1):** Routes via Alertmanager directly to the **Automated Rollback Runner** and PagerDuty. SREs receive high-priority calls.
2.  **High (SEV 2):** Routes to the Slack `#ops-alerts` channel and creates a Jira incident ticket. If not acknowledged within 15 minutes, escalates to a SEV 1 pager alert.
3.  **Warning (SEV 3):** Routes to developer Slack channels for routine triage.

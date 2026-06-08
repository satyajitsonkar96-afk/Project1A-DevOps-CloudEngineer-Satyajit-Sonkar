# Deliverable 6: Automated Rollback Specification

Automated rollback is the primary safeguard that allows NovaPay Digital Bank to deploy multiple times per day without risking availability. This document defines our rollback taxonomy, trigger thresholds, Prometheus alerting rules, and the 8-step rollback execution workflow.

---

## 1. Rollback Trigger Taxonomy

Rollback events are classified into three categories based on impact severity and detection speed:

```
[Category A: Immediate (<60s)] --------> HTTP 5xx > 5%, OOM, CrashLoopBackOff, DB Exhaustion
                                        (Automated Traffic Re-Route)

[Category B: Escalated (<15m)] --------> Latency P99 > 2x, Alert Unacked in 15 min
                                        (Ops Alerted, Automated Rollback)

[Category C: Manual] -----------------> Business SLO drop, Customer complaints
                                        (DBA/Release Manager Sign-Off)
```

### Category A: Immediate Rollback ($< 60$ seconds)
*   **Triggers:**
    1.  HTTP 5xx server error rate exceeds **5%** for a rolling 60-second window.
    2.  Container restarted due to Out-Of-Memory (OOM) kills or transitions to `CrashLoopBackOff`.
    3.  PostgreSQL connection pool exhaustion on primary databases (return code `57014` or no connection available).
    4.  Kubernetes Readiness probe failures sustained for 3 consecutive checks.
*   **Detection Method:** Prometheus metrics collected from Istio ingress gateway sidecars and Kubernetes API server events.
*   **Remediation Action:** The pipeline triggers an instant rollback. Istio redirects traffic weights back to the previous stable pods. No human intervention is required.

### Category B: Escalated Rollback ($< 15$ minutes)
*   **Triggers:**
    1.  Canary p99 latency exceeds **2x baseline** ($> 300\text{ms}$) for 5 consecutive minutes.
    2.  Error budget burn rate exceeds **10x normal** for 10 minutes.
    3.  Transaction success rate drops by **$> 2\%$** below the rolling 7-day baseline.
    4.  Resource saturation: CPU utilization exceeds **90%** or Memory utilization exceeds **85%** for a sustained 5-minute window.
*   **Detection Method:** Alertmanager fires a routing alert to the on-call SRE engineer.
*   **Remediation Action:** If the on-call engineer does not acknowledge the alert and initiate mitigation within **15 minutes**, the monitoring stack triggers an automated rollback.

### Category C: Manual Decision Rollback
*   **Triggers:**
    1.  Post-deployment business SLO degradation (e.g., slight increase in settlement latency).
    2.  Customer support ticketing spikes indicating anomalies not caught by server metrics.
    3.  Retroactive security/compliance flags (e.g., security team detects an overlooked dependency vulnerability).
*   **Detection Method:** Business intelligence dashboards, support queues, or security scans.
*   **Remediation Action:** Initiated by the Release Manager or Lead DBA after reviewing system logs.

---

## 2. The 8-Step Rollback Execution Workflow

When a rollback is triggered, the SRE platform executes the following sequence:

```
Step 1: Detect Metric Breach (Prometheus/Loki)
     |
     v
Step 2: Core Alert Routing (Alertmanager to Pipeline)
     |
     v
Step 3: Freeze Active Pipeline (Block subsequent deployments)
     |
     v
Step 4: Execute Route Switch (Istio weights 100% stable version)
     |
     v
Step 5: Post-Rollback Verify (Smoke tests, compare error rates)
     |
     v
Step 6: Notify Stakeholders (Slack, PagerDuty, Jira Tickets)
     |
     v
Step 7: Triage & Audit Logging (Lock logs, capture telemetry)
     |
     v
Step 8: Post-Mortem (Conduct blameless root cause analysis)
```

1.  **Detect:** Prometheus detects a metric breach (e.g., HTTP 5xx error rate at 12%).
2.  **Correlate:** Alertmanager groups the metric event and matches it to the recent deployment ID.
3.  **Freeze:** The pipeline blocks any active or queued deployments to prevent compounding production issues.
4.  **Rollback (Traffic Switch):** The rollback runner updates the Istio `VirtualService` manifest, reverting the destination target weight to the previous stable release. Traffic shifts within < 1 second.
5.  **Verify:** Post-rollback smoke tests are executed against the stable pods. Monitoring verifies error rates drop below baseline.
6.  **Notify:** Trigger notification channels (PagerDuty, Slack, Email) to alert on-call teams, business sponsors, and the CISO.
7.  **Incident Logging:** Write a JSON incident report payload to the audit bucket, capturing the timeline, commit hash, and trigger metric telemetry.
8.  **Post-Mortem:** Open a Jira ticket for a blameless post-mortem review. The team must identify why the pipeline gates did not prevent the failure.

---

## 3. Prometheus Alerting Rules

Below are the alerting rules defined in Prometheus format, used to monitor and trigger rollbacks for NovaPay microservices:

### Alert 1: HTTP 5xx Error Rate Threshold
```yaml
groups:
  - name: novapay_deployment_alerts
    rules:
      - alert: NovaPayHTTP5xxRateCritical
        expr: |
          sum(rate(istio_requests_total{response_code=~"5.."}[1m])) 
          / 
          sum(rate(istio_requests_total[1m])) * 100 > 5
        for: 1m
        labels:
          severity: critical
          action: auto-rollback
        annotations:
          summary: "NovaPay application HTTP 5xx error rate is critical"
          description: "HTTP 5xx error rate has exceeded 5% for 1 minute on version {{ $labels.version }}. Triggering automated rollback."
```

### Alert 2: Database Connection Pool Exhaustion
```yaml
      - alert: NovaPayDatabasePoolExhaustion
        expr: |
          pg_stat_activity_count{state="active"} 
          / 
          pg_settings_max_connections * 100 > 95
        for: 30s
        labels:
          severity: critical
          action: auto-rollback
        annotations:
          summary: "PostgreSQL connection pool exhausted"
          description: "Database connections have reached {{ $value }}% of max capacity. Triggering automated rollback."
```

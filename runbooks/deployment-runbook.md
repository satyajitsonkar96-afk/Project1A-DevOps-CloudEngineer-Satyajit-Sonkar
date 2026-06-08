# Production Deployment Runbook

This document defines the production deployment execution procedure for NovaPay Digital Bank microservices.

---

## 1. Pre-Deployment Checklist (8 Items)

Before switching production traffic, the Release Engineer must verify and attach evidence for the following items:

- [ ] **1. Signed Commit Check:** Verify that the target release tag contains 100% GPG-signed commits.
    *   *Evidence:* `git log --show-signature -n 1` returns valid signature logs.
- [ ] **2. SAST Quality Gate Pass:** Verify the SonarQube quality gate is marked green.
    *   *Evidence:* Attach the SonarQube analysis summary PDF or JSON payload URL.
- [ ] **3. Trivy Security Scan:** Verify container image scan reports zero Critical CVEs.
    *   *Evidence:* Attach scan output: `trivy image --severity CRITICAL --exit-code 1 novapay-app:${VERSION}`.
- [ ] **4. Database Schema Match:** Verify that the `pgroll` Expand and Migrate phases are complete.
    *   *Evidence:* Running `pgroll status` shows the database is in the active, backward-compatible dual-schema state.
- [ ] **5. Pact Contract Check:** Verify contract integration verification passes against consumer registries.
    *   *Evidence:* Pact broker webhook returns a successful validation status.
- [ ] **6. CAB Approval Signature:** Verify that the Change Advisory Board has authorized the release window.
    *   *Evidence:* CAB change request ID signed off in Jira Service Management.
- [ ] **7. Deployment Blackout Check:** Verify the release window does not conflict with payment settlement periods or major festivals.
    *   *Evidence:* Checked against the NovaPay Blackout Calendar.
- [ ] **8. On-Call Staff Confirmation:** Confirm that primary/secondary SRE engineers and the Database Administrator are active.
    *   *Evidence:* On-call roster confirmed on PagerDuty.

---

## 2. Step-by-Step Execution Procedure

```
                 +-----------------------------------+
                 | Deploy pods in Passive Namespace  |
                 +-----------------+-----------------+
                                   |
                                   v
                 +-----------------------------------+
                 |   Run automated Smoke Test Suite  |
                 +-----------------+-----------------+
                                   |
              +--------------------+--------------------+
              |                                         |
              v (Tests Pass)                            v (Tests Fail)
+-----------------------------+           +-----------------------------+
| Switch weights via Istio    |           |   Abort & scale down green  |
| VirtualService manifest     |           |        deployment           |
+-------------+---------------+           +-----------------------------+
              |
              v
+-----------------------------+
| Monitor Canary for 15 mins  |
+-------------+---------------+
              |
              +-----------------------------+
              |                             |
              v (Errors > 5% or latency)    v (Healthy)
+-----------------------------+           +-----------------------------+
| Trigger Category A Rollback |           | Promote to 100% traffic &   |
|     (Revert Istio weights)  |           |     initiate draining       |
+-----------------------------+           +-----------------------------+
```

### Steps:
1.  **Deploy Passive Namespace:** Deploy the new container image version to the passive namespace (`green`):
    ```bash
    kubectl apply -n novapay-prod-green -f k8s/deployment.yaml
    ```
2.  **Verify Pod Startup:** Ensure that all pods transition to `Running` and readiness probes pass:
    ```bash
    kubectl wait --namespace novapay-prod-green --for=condition=ready pod -l app=novapay --timeout=120s
    ```
3.  **Execute Smoke Tests:** Run tests against the private green service endpoint:
    ```bash
    ./scripts/verify-deployment.sh --url https://green.novapay.internal/health
    ```
4.  **Initiate Traffic Switch:** Apply the updated Istio VirtualService manifest routing 1% of traffic to the green pods:
    ```yaml
    apiVersion: networking.istio.io/v1alpha3
    kind: VirtualService
    metadata:
      name: novapay-app
      namespace: novapay-prod
    spec:
      hosts:
      - "api.novapay.com"
      http:
      - route:
        - destination:
            host: novapay-service-blue
          weight: 99
        - destination:
            host: novapay-service-green
          weight: 1
    ```
5.  **Monitor Canary (Bake Period):** Observe Prometheus and Grafana panels. Check for latency spikes, HTTP 500 error rates, and PostgreSQL pool exhaustion.
6.  **Full Promotion:** If metrics are stable after 15 minutes, progress traffic to 10%, then 50%, and finally 100% over the next 60 minutes.
7.  **Initiate Draining:** Terminate the blue pods using connection draining hooks to allow active transactions to complete gracefully.

---

## 3. Post-Deployment Verification

*   **Endpoint Health:** Check external endpoints return successful headers: `curl -I -s https://api.novapay.com/health | grep "HTTP/2 200"`.
*   **Log Verification:** Review Kubernetes container logs for stacktraces: `kubectl logs -n novapay-prod-green -l app=novapay --tail=100 | grep -i "exception"`.
*   **Prometheus Check:** Ensure database connections remain below warning thresholds (max 80% usage).

---

## 4. Rollback Procedure (Emergency Reversion)

If any metric breaches Category A thresholds:
1.  **Immediate Revert:** Update the Istio VirtualService weights to route 100% of traffic to the blue service:
    ```bash
    kubectl apply -f k8s/istio-virtualservice-blue-active.yaml
    ```
2.  **Decommission Canary:** Scale down the green deployment pods to 0 to free cluster resources:
    ```bash
    kubectl scale --namespace novapay-prod-green deployment/novapay --replicas=0
    ```
3.  **Log Incident:** Record the incident time, metrics, and commit hash in the SRE postmortem log.

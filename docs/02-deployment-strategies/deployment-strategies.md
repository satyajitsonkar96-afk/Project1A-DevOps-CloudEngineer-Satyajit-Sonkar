# Deliverable 2: Zero-Downtime Deployment Strategies

To support NovaPay Digital Bank’s transition to zero-downtime releases, this document details our **Blue-Green** and **Canary** deployment architectures. These designs ensure continuous uptime, graceful transaction draining, and statistically validated traffic promotions.

---

## 1. Blue-Green Deployment Architecture

Blue-Green deployments maintain two identical production environment namespaces (`novapay-prod-blue` and `novapay-prod-green`). At any time, one environment serves live traffic while the other receives the new deployment, allowing offline smoke-testing before switching traffic.

### 5-Step Traffic Switching Protocol

```
Step 1: Deploy to Staging/Green ---> Step 2: Post-Deploy Smoke Test (Green Only)
                                                 |
                                                 v
Step 4: Connection Draining (Blue) <--- Step 3: Switch VirtualService weight (100% Green)
        |
        v
Step 5: Idle Old Environment (Blue)
```

1.  **Deployment to Passive Environment:** The CI/CD pipeline deploys the new image version $V_N$ to the passive namespace (e.g., `green`), while the active namespace (`blue`) continues serving 100% of live production traffic running $V_{N-1}$.
2.  **Post-Deployment Smoke Testing:** Automated smoke tests run against the private service endpoint for the `green` namespace to verify database connectivity, caching, and dependencies.
3.  **Atomic Traffic Routing Switch:** The pipeline updates the Istio `VirtualService` manifest, altering the route weights. Traffic shifts atomically from 100% `blue` to 100% `green`.
4.  **Connection Draining (Graceful Shutdown):** The passive pod controller initiates connection draining.
    *   **HTTP Connections:** A 30-second draining window is enforced to allow in-flight HTTP requests to complete.
    *   **Payment Transactions:** A 5-minute timeout window is provided for long-running payment settlement jobs before terminating worker processes.
5.  **Idle/Deprecation Phase:** The `blue` environment is kept idle for a 24-hour bake period. If anomalies occur, traffic can be redirected back to `blue` instantly. After 24 hours, the `blue` pods are scaled down to 0, leaving `green` as the new active baseline.

---

## 2. Progressive Canary Deployment Sequence

Canary deployments progressively shift small percentages of live production traffic to a new version, monitoring system and business health metrics before expanding the rollout.

### 4-Phase Canary Rollout

```
[Phase 1: Canary] (1-2% traffic, 15 min)
       | (Error rate < 0.1%, p99 latency < 200ms)
       v
[Phase 2: Early Adopter] (5-10% traffic, 30 min)
       | (No critical alerts, Error rate < 0.05%)
       v
[Phase 3: Expansion] (25-50% traffic, 60 min)
       | (All SLOs met, no performance degradation)
       v
[Phase 4: Full Rollout] (100% traffic, 24 hr bake)
```

| Phase | Traffic Weight | Duration | Success Criteria | Promotion / Rollback Action |
| :--- | :---: | :---: | :--- | :--- |
| **1. Canary** | 1% – 2% | 15 mins | HTTP Error rate < 0.1%, p99 Latency < 200ms, DB connection leaks = 0 | If metrics are met, promote to Phase 2. If thresholds are breached, trigger **instant auto-rollback** (< 60s). |
| **2. Early Adopter** | 5% – 10% | 30 mins | HTTP Error rate < 0.05%, CPU utilization < 75%, no high/critical alerts | If metrics are met, promote to Phase 3. If any alerts fire, auto-rollback. |
| **3. Expansion** | 25% – 50% | 60 mins | p99 Latency < 250ms (no degradation vs baseline), no downstream payment timeout spikes | If metrics are met, promote to 100% traffic. If anomalies occur, auto-rollback. |
| **4. Full Rollout** | 100% | 24 hours | 100% SLO compliance on business transactions, no memory leaks or restarts | Mark deployment as stable in Git repository; delete old deployment pods. |

### Statistical Promotion Analytics

Rather than relying on raw thresholds, NovaPay uses statistical tests to compare canary metrics with a rolling 7-day production baseline:

1.  **Welch’s t-test (Latency Validation):** We compare the latency distributions of the canary pods ($X_C$) against the production baseline ($X_P$). A two-sample Welch's t-test is run to evaluate:
    $$t = \frac{\bar{X}_C - \bar{X}_P}{\sqrt{\frac{s_C^2}{N_C} + \frac{s_P^2}{N_P}}}$$
    The canary is blocked if the difference is statistically significant ($p < 0.05$) with a mean latency increase exceeding 15%.
2.  **Chi-Squared Test (Error Rate Proportions):** We compare the proportion of failed requests to total requests. If the chi-squared statistic indicates a significant increase in error rates ($p < 0.05$), the canary is rolled back automatically.

---

## 3. Session Management & State Persistence

In a zero-downtime banking application, switching users between two environments or traffic pools must not log users out or disrupt active sessions.

### Distributed Redis Cache
*   NovaPay implements a shared **Redis 7 Cluster** (3 master nodes, 3 replicas) deployed in a central database namespace (`novapay-shared`).
*   Microservices in both the blue/canary and green environments connect to this Redis cluster for session storage. Session IDs are stored as signed browser cookies.
*   When traffic routes shift from blue to green, requests are routed to the green pods, which pull the session state from the shared Redis cluster. The user experiences no logout or UI disruption.

### Graceful Connection Draining
To prevent cutting off database transactions or API requests, the pods employ lifecycle hooks:
*   Upon receiving `SIGTERM`, Spring Boot microservices transition to a draining state:
    *   No new incoming TCP connections are accepted.
    *   Active HTTP connection threads are allowed to process for up to 30 seconds.
    *   Active payment settlement routines read from RabbitMQ queues are allowed up to 5 minutes to finish processing and commit transaction states to PostgreSQL.
    *   PostgreSQL connection poolers (`pgBouncer`) manage connection scaling and ensure that client terminations do not leak primary database connections.

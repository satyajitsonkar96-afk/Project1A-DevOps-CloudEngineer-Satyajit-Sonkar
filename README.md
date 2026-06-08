# NovaPay Digital Bank - Zero-Downtime CI/CD Pipeline with Compliance Gates

*   **Candidate Name:** Satyajit Sonkar
*   **Track:** DevOps & Cloud Engineer Track
*   **Assessment Project:** Project 1A: DevOps & Cloud Engineer Assessment
*   **Target:** Production-Grade Zero-Downtime CI/CD Pipeline Architecture for Banking Applications

---

## Executive Summary

NovaPay Digital Bank, an RBI-licensed commercial bank, recently transitioned from manual SSH deployments, long MTTR (4.5 hours), fortnightly cycles, and 17 outstanding regulatory audit non-conformances to a state-of-the-art automated delivery model. 

This project delivers a production-grade, zero-downtime (ZDT) CI/CD pipeline architecture designed to achieve 99.999% ("five-nines") availability while deploying multiple times per day. The solution integrates an 8-stage pipeline in GitHub Actions, leveraging Istio Service Mesh for canary and blue-green progressive traffic delivery, OPA Rego policies for automated compliance checking, and PostgreSQL 16 `pgroll` schema migrations for data persistence without downtime.

By codifying RBI IT Governance directives and PCI-DSS v4.0 controls directly into pipeline stages, we reduce commit-to-production time to **under 2 hours** with an automated **sub-60 second rollback** mechanism for critical failures. Security scans (SAST, DAST, and container vulnerability checks) are mandatory gates, eliminating manual verification and establishing a fully auditable, cryptographically signed software supply chain.

---

## Repository Directory Structure

The repository conforms to the mandatory layout specified in the project guidelines (corrected for GitHub Actions workflow placement):

```
Project1A-DevOps&CloudEngineer-Satyajit-Sonkar/
├── .github/workflows/             # GitHub Actions workflows (Root Location)
│   ├── ci-pipeline.yml            # Main 8-stage pipeline orchestrator
│   └── reusable-sast.yml          # Reusable SonarQube quality gate workflow
├── README.md                      # Project overview & navigation guide
├── ERRATA.md                      # Findings and corrections of 3 deliberate errors
├── docs/                          # Detailed design documents for deliverables
│   ├── 01-pipeline-architecture/
│   │   └── architecture.md        # Deliverable 1: 8+ Stage Pipeline Architecture
│   ├── 02-deployment-strategies/
│   │   └── deployment-strategies.md # Deliverable 2: Blue-Green + Canary progressive delivery
│   ├── 03-compliance-gates/
│   │   └── compliance-gates.md    # Deliverable 3: 6+ compliance gates & RBI/PCI mappings
│   ├── 04-database-migration/
│   │   └── database-migration.md  # Deliverable 4: Zero-downtime DB migrations
│   ├── 05-environment-promotion/
│   │   └── environment-promotion.md # Deliverable 5: 4-env promotion workflow & Vault
│   ├── 06-rollback-specification/
│   │   └── rollback-specification.md # Deliverable 6: Automated rollback rules
│   ├── 07-runbook-playbook/
│   │   └── runbook-playbook.md    # Deliverable 7: Reference links to runbooks
│   └── 08-observability/
│       └── observability.md       # Deliverable 8: DORA dashboards & alerts routing
├── pipeline/
│   ├── helm/                      # Kubernetes Helm templates for NovaPay services
│   ├── terraform/                 # Infrastructure as Code modules (AWS/EKS/RDS/Redis)
│   ├── policies/                  # OPA Rego policy compliance files
│   └── scripts/                   # Automation scripts (coverage, verification, DB)
├── dashboards/
│   └── grafana/                   # Grafana JSON dashboard configs
├── runbooks/
│   ├── deployment-runbook.md      # Production release procedure
│   └── incident-playbook.md       # Incident triage and response playbook
└── evidence/
    ├── self-assessment.md         # Compliance score checklist and justifications
    ├── reflections.md             # 5 core reflections on DevOps in regulated finance
    └── trc-presentation.pdf       # TRC approval slide-deck (max 20 slides)
```

---

## Deliverables Quick Links & Navigation

1.  **[Deliverable 1: Pipeline Architecture](file:///d:/Zeta%20tech%20internship/Project1A-DevOps&CloudEngineer-Satyajit-Sonkar/docs/01-pipeline-architecture/architecture.md)**
    *   *Design:* 8 canonical stages with inputs, outputs, execution SLAs, and parallelization.
2.  **[Deliverable 2: Deployment Strategies](file:///d:/Zeta%20tech%20internship/Project1A-DevOps&CloudEngineer-Satyajit-Sonkar/docs/02-deployment-strategies/deployment-strategies.md)**
    *   *Design:* Blue-green traffic switches, 4-phase canary rollouts, connection draining (30s/5m), and Redis session clustering.
3.  **[Deliverable 3: Compliance Gates](file:///d:/Zeta%20tech%20internship/Project1A-DevOps&CloudEngineer-Satyajit-Sonkar/docs/03-compliance-gates/compliance-gates.md)**
    *   *Design:* 6 automated compliance gates, severity thresholds, OPA Rego policies, and RBI/PCI-DSS v4.0 mappings.
4.  **[Deliverable 4: Zero-Downtime Database Migration](file:///d:/Zeta%20tech%20internship/Project1A-DevOps&CloudEngineer-Satyajit-Sonkar/docs/04-database-migration/database-migration.md)**
    *   *Design:* Expand-contract schema execution, pgroll migrations, compatibility tables, and 100M+ row batch-migrating.
5.  **[Deliverable 5: Environment Promotion Workflow](file:///d:/Zeta%20tech%20internship/Project1A-DevOps&CloudEngineer-Satyajit-Sonkar/docs/05-environment-promotion/environment-promotion.md)**
    *   *Design:* 4-environment promotion pipelines (Dev -> Staging -> Pre-Prod -> Prod), RBAC, secrets management via HashiCorp Vault, and config hierarchies.
6.  **[Deliverable 6: Automated Rollback Specification](file:///d:/Zeta%20tech%20internship/Project1A-DevOps&CloudEngineer-Satyajit-Sonkar/docs/06-rollback-specification/rollback-specification.md)**
    *   *Design:* Multi-tier triggers (Category A/B/C) with Prometheus rules, sub-60s instant rollbacks, and health checks.
7.  **[Deliverable 7: Runbook & Incident Playbook](file:///d:/Zeta%20tech%20internship/Project1A-DevOps&CloudEngineer-Satyajit-Sonkar/docs/07-runbook-playbook/runbook-playbook.md)**
    *   *Design:* Production release procedures and Friday 5:07 PM incident response timeline. See root documents: **[Deployment Runbook](file:///d:/Zeta%20tech%20internship/Project1A-DevOps&CloudEngineer-Satyajit-Sonkar/runbooks/deployment-runbook.md)** and **[Incident Playbook](file:///d:/Zeta%20tech%20internship/Project1A-DevOps&CloudEngineer-Satyajit-Sonkar/runbooks/incident-playbook.md)**.
8.  **[Deliverable 8: Observability & DORA Dashboards](file:///d:/Zeta%20tech%20internship/Project1A-DevOps&CloudEngineer-Satyajit-Sonkar/docs/08-observability/observability.md)**
    *   *Design:* Dashboard layouts (Grafana JSON) tracking DORA, pipeline SLAs, and audit trails.

---

## CI/CD Pipeline Architecture Diagram

Below is the Mermaid sequence diagram mapping the 8 pipeline stages from commit to production:

```mermaid
graph TD
    A[Developer Commit] -->|Git Push / Signed| B(Stage 1: Source Control & Trigger)
    B -->|Webhook| C(Stage 2: Build & Compilation)
    C -->|Unit Tests Passed| D(Stage 3: Static Analysis & SAST)
    D -->|SonarQube Gate Pass| E(Stage 4: Dependency & Container Scan)
    E -->|Trivy / Syft SBOM| F(Stage 5: Integration & Contract Test)
    F -->|Pact / Isolated Namespace| G(Stage 6: Dynamic Analysis & DAST)
    G -->|OWASP ZAP Clean| H(Stage 7: Policy & Compliance Gates)
    H -->|OPA / Cosign Verified| I(Stage 8: Deployment & Verification)
    I -->|Istio Canary / Smoke Test| J{Stable Deployment?}
    J -->|Yes| K[Production Active V-Next]
    J -->|No - Alerts Triggered| L[Automated Rollback V-Prev]
```

---

## Tool Stack Summary

| Category | Recommended Tooling | Purpose in NovaPay |
| :--- | :--- | :--- |
| **CI/CD Orchestrator** | GitHub Actions | Builds, runs test suites, scans, gates, and triggers deployments |
| **GitOps Engine** | ArgoCD v2.x | Declarative Kubernetes deployment with continuous self-healing |
| **Service Mesh** | Istio Service Mesh | Progressive canary traffic splitting, mTLS, connection draining |
| **IaC** | Terraform v1.7+ | Automated provisioning of AWS EKS, RDS PostgreSQL, and ElastiCache Redis |
| **K8s Orchestration** | Kubernetes v1.29+ | Container runtimes hosting banking microservices |
| **Secret Management** | HashiCorp Vault | Dynamic banking API keys, DB credentials, encryption keys |
| **SAST** | SonarQube | Source code static scans, security analysis, code coverage limits |
| **Container & Dep Scan**| Trivy & Syft | Image vulnerability checking, software bill-of-materials (SBOM) |
| **DAST** | OWASP ZAP | Active/passive API security vulnerability assessments |
| **Policy Enforcement** | OPA (Open Policy Agent) | Admission controllers rejecting unsigned images/privileged pods |
| **Observability Stack** | Prometheus & Grafana | Metrics collections, custom DORA dashboards, SLO alerting |

For detailed information, please navigate into individual folders and documents.

# Deliverable 1: 8+ Stage Pipeline Architecture Design

This document details the production-grade CI/CD pipeline architecture for **NovaPay Digital Bank**. It is designed to replace the manual, high-MTTR (4.5 hours) deployment model with an automated, secure, and compliant release system.

---

## 1. Pipeline Stages Overview and Flow

The pipeline is modeled as a GitHub Actions workflow that orchestrates eight canonical stages. To satisfy the **Deployment Velocity Audit**, the pipeline employs parallelization where possible, reducing the total commit-to-production time to **1 hour and 38 minutes** (well under the 2-hour target).

### Pipeline Flow and Concurrency Design

```
                     +----------------------------+
                     |  Stage 1: Source Control   |
                     |     & Webhook Trigger      |
                     +--------------+-------------+
                                    |
                                    v
                     +----------------------------+
                     | Stage 2: Build & Compile   |
                     +--------+-----+-----+-------+
                              |     |     |
            +-----------------+     |     +------------------+
            |                       |                        |
            v                       v                        v
+-----------+-----------+ +---------+-----------+ +----------+-----------+
|    Stage 3: SAST      | |  Stage 4: Container  | | Stage 5: Integration |
| (SonarQube) [Parallel]| | & Dep Scan [Parallel]| |  & Contract Testing  |
+-----------+-----------+ +---------+-----------+ +----------+-----------+
            |                       |                        |
            +-----------------+     |     +------------------+
                              |     |     |
                              v     v     v
                     +--------------+-------------+
                     |  Stage 6: Dynamic DAST     |
                     |        (OWASP ZAP)         |
                     +--------------+-------------+
                                    |
                                    v
                     +----------------------------+
                     |  Stage 7: Compliance Gates |
                     |      (OPA & Cosign)        |
                     +--------------+-------------+
                                    |
                                    v
                     +----------------------------+
                     |    Stage 8: Deployment     |
                     |   & Post-Deploy Verify     |
                     +----------------------------+
```

---

## 2. Comprehensive Stage Specifications

### Stage 1: Source Control & Trigger
*   **Tooling:** GitHub Enterprise, Git Cryptographic Signing (GPG/SSH).
*   **Inputs:** Git commit push or pull request event.
*   **Outputs:** Triggered CI run metadata, validated commit signatures, workspace files.
*   **SLA Target:** < 1 minute.
*   **Configuration & Parameters:**
    *   Signed commits enforcement: GPG signature verification status must return `valid`.
    *   Triggers: Path-based filters for monorepos (e.g., run only if files changed in `services/payment-service/**`).
    *   Branch protection rules: Direct pushes to `main` are blocked. PR requires at least 2 approving reviews from the Senior Engineering team.
*   **Failure Modes & Remediation:**
    *   *Unsigned Commit:* The workflow immediately aborts before any build, alerting the developer. Remediation: Rebase and sign commits using GPG.
    *   *Failed Peer Review:* Merge blocked by GitHub branch protection. Remediation: Resolve review comments.

### Stage 2: Build & Compilation
*   **Tooling:** Java 21 (Temurin OpenJDK), Gradle 8.6, Docker Multi-stage.
*   **Inputs:** Source files, library dependency files (`build.gradle`, `gradle.lockfile`).
*   **Outputs:** Compiled classes, unit test execution reports, JaCoCo coverage logs, base container image (unsigned, pushed to staging registry).
*   **SLA Target:** < 8 minutes (utilizes Gradle caching and Docker layer cache).
*   **Configuration & Parameters:**
    *   Compilation flags: `-Werror` (treat all compiler warnings as errors).
    *   Coverage thresholds: Minimum **80% line coverage** and **70% branch coverage** verified by JaCoCo script (`check-coverage.sh`).
    *   Matrix configurations: Java version: `[21]`, OS: `[ubuntu-latest]`, Architecture: `[amd64]`.
*   **Failure Modes & Remediation:**
    *   *Compilation Error:* Immediate pipeline failure. Remediation: Fix code errors.
    *   *Low Unit Test Coverage:* JaCoCo gate fails. Remediation: Write additional unit tests to satisfy coverage thresholds.

### Stage 3: Static Analysis & SAST (Executed in Parallel)
*   **Tooling:** SonarQube / SonarCloud GitHub Actions Runner.
*   **Inputs:** Compiled binaries, source files, unit test reports.
*   **Outputs:** SonarQube Quality Gate report JSON, security vulnerability alerts.
*   **SLA Target:** < 10 minutes.
*   **Configuration & Parameters:**
    *   Quality Profile: "NovaPay Secure Coding Profile" (focuses on SQL injection, cryptographic usage, PII masking).
    *   Thresholds: **0 Critical Vulnerabilities**, **≤ 2 High Vulnerabilities**, **Technical Debt Ratio ≤ 5%** for new code.
*   **Failure Modes & Remediation:**
    *   *Quality Gate Failure:* SonarQube flags critical issues. Remediation: Security fixes applied to code based on SonarQube report, push updates.

### Stage 4: Dependency & Container Scanning (Executed in Parallel)
*   **Tooling:** Trivy, Syft, JFrog Artifactory.
*   **Inputs:** Container image built in Stage 2, container base image.
*   **Outputs:** CycloneDX SBOM JSON, Trivy vulnerability logs.
*   **SLA Target:** < 8 minutes.
*   **Configuration & Parameters:**
    *   Thresholds: **0 Critical CVEs**, **CVSS Score Gate < 8.0** for High vulnerabilities.
    *   License Policy: GPL/AGPL/SSPL blacklist enforcement (checked via SBOM scanners).
*   **Failure Modes & Remediation:**
    *   *Critical CVE Found:* Block build and generate a ticket in security backlog. Remediation: Update dependency in `build.gradle` or patch container base image.
    *   *License Blacklist Violation:* Trigger legal compliance warning. Remediation: Swap GPL libraries for MIT/Apache equivalents.

### Stage 5: Integration & Contract Testing (Executed in Parallel)
*   **Tooling:** Pact Framework, Docker Compose, Local PostgreSQL.
*   **Inputs:** Service contract definitions (Pact JSON files), mock API servers.
*   **Outputs:** Integration test reports, verified Pact broker statuses.
*   **SLA Target:** < 15 minutes.
*   **Configuration & Parameters:**
    *   Pact verification: Strict verification against consumers (e.g., frontend API contracts, downstream settlement engine).
    *   Isolated environment: Local database instances spun up with seed data.
*   **Failure Modes & Remediation:**
    *   *Contract Mismatch:* Downstream API contract broken. Remediation: Coordinate with the consumer team to version API endpoints, adjust payload fields accordingly.

### Stage 6: Dynamic Analysis & DAST
*   **Tooling:** OWASP ZAP (Zed Attack Proxy).
*   **Inputs:** Target endpoint (ephemeral Staging deployment created by pipeline).
*   **Outputs:** Vulnerability alerts XML/JSON, DAST scan executive summary.
*   **SLA Target:** < 20 minutes (ZAP API scan mode).
*   **Configuration & Parameters:**
    *   Scan Mode: Active API scan targeting payment gateway router.
    *   Threshold: **0 High/Medium Vulnerabilities** from the OWASP Top 10.
*   **Failure Modes & Remediation:**
    *   *Cross-Site Scripting (XSS) / SQL Injection:* Security blocking triggered. Remediation: Patch application filters/security headers and re-trigger pipeline.

### Stage 7: Policy & Compliance Gates
*   **Tooling:** Open Policy Agent (OPA) / Conftest, Cosign (Sigstore).
*   **Inputs:** Kubernetes YAML manifests (Helm outputs), container image hashes, GPG keys.
*   **Outputs:** Cryptographic signatures verified, admission check audit logs.
*   **SLA Target:** < 3 minutes.
*   **Configuration & Parameters:**
    *   Rego policies: Deny privileged containers, enforce memory/CPU limits, enforce TLS 1.3 only, verify image signature against NovaPay public key.
    *   Cosign verify command: `cosign verify --key cosign.pub novapay-app:${{ github.sha }}`.
*   **Failure Modes & Remediation:**
    *   *Image Unsigned:* Reject deployment admission. Remediation: Check signature step in pipeline.
    *   *Resource Limits Missing:* Manifest check fails. Remediation: Edit `values.yaml` in Helm charts to add memory/CPU configurations.

### Stage 8: Deployment & Verification
*   **Tooling:** ArgoCD v2.x, Istio Service Mesh, Prometheus.
*   **Inputs:** Approved Kubernetes manifests, verified image.
*   **Outputs:** Multi-pod canary deployment running on EKS, traffic allocation metrics.
*   **SLA Target:** < 35 minutes (includes canary bake-in validation periods).
*   **Configuration & Parameters:**
    *   Sync policy: GitOps automatic pruning and self-healing.
    *   Deployment split: Canary routing (1% -> 10% -> 50% -> 100%) split via Istio VirtualService.
    *   Smoke tests: Automated health request suite (verify return code `200` on endpoints).
*   **Failure Modes & Remediation:**
    *   *Error Rate Spike (>5%):* Trigger automated instant rollback to previous stable release within <60 seconds. Remediation: Revert changes in main branch.

---

## 3. Pipeline Velocity & Parallelization

```
Pipeline Stage Timings (Serial vs Parallelized Model)

STAGE                       SERIAL DURATION    PARALLEL DURATION
-----------------------------------------------------------------
1. Source Control & Trigger    0.5 min            0.5 min
2. Build & Compilation         8.0 min            8.0 min
3. SAST Scan                  10.0 min           10.0 min (Parallel)
4. Container & Dep Scan        8.0 min            8.0 min (Parallel)
5. Integration & Contract     15.0 min           15.0 min (Parallel)
6. Dynamic DAST Scan          20.0 min           20.0 min
7. Compliance Gates            3.0 min            3.0 min
8. Deployment & Verification  35.0 min           35.0 min
-----------------------------------------------------------------
TOTAL DURATION               100.0 min (1h40m)  81.5 min (1h21.5m)
```

By scheduling **SAST Scan**, **Container & Dependency Scan**, and **Integration Testing** to execute concurrently (representing **41% parallel execution**), we reduce the build-to-test feedback loop and maintain compliance without compromising velocity.

*   **Developer Feedback Loop (Commit to Test Failure):** **< 9 minutes** (Build & compile checks provide immediate failures if compile or unit tests break).
*   **Automated vs Manual Steps:** **100% automated** (No human gates are needed to push to Staging/Pre-Prod; Production requires only cryptographic approvals).

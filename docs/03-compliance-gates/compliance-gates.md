# Deliverable 3: Compliance Gates & Regulatory Mappings

In regulated banking environments, CI/CD pipelines cannot prioritize velocity over safety. This document details the **6 automated compliance gates** integrated into the NovaPay pipeline, including numeric thresholds, exception paths, and direct mappings to the **RBI Master Direction on IT Risk** and **PCI-DSS v4.0**.

---

## 1. Compliance Gate Specifications

The pipeline enforces six mandatory gates. If any gate fails, the pipeline halts immediately, triggers alerting, and creates an audit trail entry.

### Gate 1: Source Control & Commit Signatures
*   **Tooling:** GitHub Enterprise, Git commit signature verification.
*   **Threshold:** **100% of commits** in the branch history must be signed with valid, verified GPG/SSH keys registered to authenticated NovaPay developers.
*   **Exception Process:** No exceptions allowed. Unsigned code cannot deploy to any environment.
*   **Audit Trail Record:** Git commit SHA, committer ID, GPG key ID, signature verification status.

### Gate 2: Static Analysis (SAST)
*   **Tooling:** SonarQube.
*   **Threshold:**
    *   **0 Critical** vulnerabilities.
    *   **≤ 2 High** vulnerabilities.
    *   **≥ 80% line coverage** and **≥ 70% branch coverage** on new code.
    *   **Technical Debt Ratio ≤ 5%**.
*   **Exception Process:** 
    *   *Approver:* CISO (Chief Information Security Officer) or designated Security Lead.
    *   *Mechanism:* Submit a formal vulnerability exception ticket. If approved, the pipeline bypasses the block using a temporary environment variable bypass token.
    *   *Expiry:* Auto-expires in **14 days**. A re-scan will fail if the issue is not patched within this window.
*   **Audit Trail Record:** SonarQube Project Key, Quality Gate status, list of open issues, exception approval ticket ID.

### Gate 3: Dependency Vulnerability Scanning
*   **Tooling:** Trivy.
*   **Threshold:** 
    *   **0 Critical CVEs** (CVSS ≥ 9.0).
    *   **0 License violations** (Blacklisted licenses: GPL v3, AGPL, SSPL).
*   **Exception Process:**
    *   *Approver:* Technical Lead (vulnerabilities) / Legal Compliance Team (licenses).
    *   *Window:* 72-hour temporary waiver for vulnerabilities with no available vendor patch.
*   **Audit Trail Record:** SBOM output hash, CVE list, license compliance report hash, approval logs.

### Gate 4: Dynamic Analysis (DAST)
*   **Tooling:** OWASP ZAP.
*   **Threshold:** **0 High or Medium vulnerabilities** from the OWASP Top 10.
*   **Exception Process:**
    *   *Approver:* Head of Technology Risk Committee (TRC).
    *   *Process:* Requires a documented risk acceptance form detailing compensating controls (e.g., WAF rules protecting the endpoint).
    *   *Expiry:* 30 days.
*   **Audit Trail Record:** DAST run ID, target URL, alerts count, risk acceptance ID.

### Gate 5: Infrastructure as Code (IaC) Scanning
*   **Tooling:** Checkov, OPA / Conftest.
*   **Threshold:** **100% compliance** with security policy files:
    *   No privileged containers allowed in Helm/Kubernetes manifests.
    *   CPU and Memory resource limits/requests must be explicitly set on all containers.
    *   Strict mTLS must be enabled inside Istio service mesh configuration.
*   **Exception Process:** Tech Lead exception sign-off (expires in 30 days).
*   **Audit Trail Record:** Terraform/Helm files hashes, OPA rules evaluated, compliance test results.

### Gate 6: Supply Chain Provenance & Image Signing
*   **Tooling:** Cosign (Sigstore), OPA Admission Controller.
*   **Threshold:** Container images must be cryptographically signed by the pipeline’s private signing key. The Kubernetes admission controller rejects any image running in the production namespace that does not have a verified signature.
*   **Exception Process:** No exceptions allowed in the `production` namespace.
*   **Audit Trail Record:** Cosign signature payload, public key digest, EKS admission controller audit log.

---

## 2. Regulatory & Industry Standard Mappings

Each pipeline gate maps directly to RBI regulatory guidelines and PCI-DSS requirements to ensure compliance can be demonstrated to auditors.

### RBI IT Governance & Risk Master Direction (2023) Mappings

| RBI Section | Summary of Requirement | Pipeline Gate Control Implementation |
| :--- | :--- | :--- |
| **Section 4.2** | Change management processes must include testing, approval, and rollback procedures. | Automated CI/CD pipeline triggers, dual-peer approvals (PR gates), and sub-60 second automated rollback triggers. |
| **Section 4.3** | Segregation of duties must be enforced between development and deployment. | Kubernetes RBAC: developers have read-only access. Production deployments are executed solely by the pipeline using secret service-account tokens. |
| **Section 5.1** | Vulnerability assessments must be performed regularly on all applications. | Mandatory SAST (SonarQube) and dependency scanning (Trivy) gates built directly into the commit pipeline. |
| **Section 5.4** | Encryption of data in transit and at rest is mandatory for sensitive financial data. | Policy Gate: OPA Rego rules enforce that all Helm service manifests contain Istio mTLS configurations and database tables encrypt PII columns. |
| **Section 6.1** | Comprehensive audit trails must be recorded for all system modifications. | Immutable change record: every deployment generates a signed JSON audit trail payload stored in a read-only S3 audit bucket. |
| **Section 7.2** | Third-party software risk and dependencies must be reviewed. | Trivy dependency checks and Syft SBOM generation for open-source component validation. |

### PCI-DSS v4.0 Compliance Mappings

| PCI-DSS Req | Requirement Title | Pipeline Gate Control Implementation |
| :--- | :--- | :--- |
| **Req 6.2** | Bespoke software security development. | SAST scanning gates prevent common injection vulnerabilities (SQLi, XSS) before builds finish. |
| **Req 6.3** | Security vulnerability management. | Dependency scans block packages with Critical CVEs and flag outdated libraries. |
| **Req 6.4** | Public-facing web application protection. | Dynamic DAST scans running against ephemeral test pods verify runtime endpoints. |
| **Req 6.5** | Change management processes. | Multi-tier environment promotions (Staging -> Pre-Prod -> Prod) with automated validation gates and manual CAB approval steps. |
| **Req 10.2** | Audit log recording. | Pipeline logs are pushed to an immutable audit store for historical trace verification. |
| **Req 11.4** | Penetration testing (Corrected from 11.3). | DAST automation plus scheduled trigger for yearly external penetration tests. |

---

## 3. Structured Audit Trail JSON Schema

To prove to RBI auditors and PCI QSAs that gates were run and passed, the pipeline writes a signed JSON metadata file to an immutable audit bucket on each run.

```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "title": "NovaPayPipelineAuditTrail",
  "type": "object",
  "properties": {
    "run_id": { "type": "string" },
    "timestamp": { "type": "string", "format": "date-time" },
    "repository": { "type": "string" },
    "commit_sha": { "type": "string" },
    "triggered_by": { "type": "string" },
    "gates": {
      "type": "array",
      "items": {
        "type": "object",
        "properties": {
          "gate_name": { "type": "string" },
          "status": { "type": "string", "enum": ["PASSED", "WARNING", "BYPASSED", "FAILED"] },
          "tool_version": { "type": "string" },
          "metrics": { "type": "object" },
          "bypass_details": {
            "type": "object",
            "properties": {
              "approved_by": { "type": "string" },
              "ticket_id": { "type": "string" },
              "expiry_date": { "type": "string", "format": "date-time" }
            }
          }
        },
        "required": ["gate_name", "status"]
      }
    },
    "cosign_signature": { "type": "string" }
  },
  "required": ["run_id", "timestamp", "commit_sha", "gates"]
}
```

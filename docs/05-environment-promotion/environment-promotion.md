# Deliverable 5: Environment Promotion Workflow

NovaPay Digital Bank utilizes a strict **4-Environment Model** to manage and validate software deployments from code check-in to production. This document details the purpose, access controls, promotion criteria, configurations hierarchy, and data management procedures for each environment.

---

## 1. The 4-Environment Model Specifications

```
+-----------+       +---------------+       +---------------+       +--------------+
|    DEV    | ----> |    STAGING    | ----> |   PRE-PROD    | ----> |  PRODUCTION  |
+-----------+       +---------------+       +---------------+       +--------------+
  Synthetic           Anonymized              Masked Copy             Real Banking
  Data                Mock Data               of Production           Live Data
```

| Environment | Purpose | Data Profile | Access Control (RBAC) | Deployment Trigger |
| :--- | :--- | :--- | :--- | :--- |
| **Dev** | Sandbox for developer testing and initial integration validation. | 100% Synthetic data. No customer details. | Read-Write for all engineering teams. | Automatic trigger on commit push to any feature branch. |
| **Staging** | QA validation, regression suites, and integration tests. | Anonymized data and mock service endpoints. | Read-Only for developers. Read-Write for QA automation runners. | Automatic trigger on merging Pull Request to `main`. |
| **Pre-Prod** | UAT (User Acceptance Testing) and performance regression tests. | Masked copy of production data. Sensitive PII is obfuscated. | No developer write access. Read-Only for Ops. | Manual promotion trigger via GitHub Release Tag creation. |
| **Production** | Live banking environment serving commercial traffic. | Real transaction and customer banking data. | Emergency access only via Vault break-glass (Dual-approval). | GitOps automated sync triggered by CAB approval. |

---

## 2. Strict Promotion Criteria

To transition software builds between environments, they must satisfy specific quality and security criteria.

```
STAGING PROMOTION
   | - Unit test suite passes
   | - Code coverage >= 80% line
   v
PRE-PROD PROMOTION
   | - SAST quality profile passed
   | - trivy dependency scan (0 Critical CVEs)
   | - Pact contract tests passed
   v
PRODUCTION PROMOTION
   | - DAST API scan clean
   | - OPA admission policy checklist pass
   | - Dual-role approval (VP Eng + CISO)
   | - Technology Risk Committee (TRC) window
```

### Staging Promotion Criteria (Dev $\rightarrow$ Staging)
- [ ] Unit test suite execution reports show 100% success.
- [ ] JaCoCo code coverage analysis reports $\ge 80\%$ line and $\ge 70\%$ branch coverage.
- [ ] The build compiles successfully on the standard Docker multi-stage environment.

### Pre-Prod Promotion Criteria (Staging $\rightarrow$ Pre-Prod)
- [ ] SonarQube quality gate reports 0 Critical vulnerabilities, $\le 2$ High vulnerabilities.
- [ ] Trivy container scan reports 0 Critical CVEs and no blacklisted licenses.
- [ ] Pact consumer contract tests verify compatibility with all downstream payment APIs.
- [ ] Automatic deployment to the Pre-Prod namespace via ArgoCD.

### Production Promotion Criteria (Pre-Prod $\rightarrow$ Production)
- [ ] DAST scan reports no High/Medium vulnerabilities on the Pre-Prod environment.
- [ ] OPA admission check validates that Helm charts do not request privileged containers.
- [ ] Cryptographic signing validation: Cosign verifies the image hash signature.
- [ ] Dual-role approval: VP of Engineering signs off on velocity metrics, and CISO signs off on security compliance.
- [ ] Technology Risk Committee (TRC) window confirmation (cannot deploy during blackout windows).

---

## 3. Configuration Management & secrets (HashiCorp Vault)

### Configuration Hierarchy
NovaPay maintains application configuration within a GitOps repository (`novapay-gitops-manifests`), separated from the source code. Configuration overrides are structured in a hierarchical overlay:

```
                  +--------------------------------+
                  |           Base Configuration   |
                  |     (Common to all environments)|
                  +---------------+----------------+
                                  |
                                  v
                  +---------------+----------------+
                  |  Environment-Specific Overrides |
                  | (e.g. Hostnames, Scaling limits)|
                  +---------------+----------------+
                                  |
                                  v
                  +---------------+----------------+
                  |    Service-Specific Overrides   |
                  |   (JVM Memory options, Queues) |
                  +--------------------------------+
```

### HashiCorp Vault Secrets Management
To prevent exposing sensitive passwords and API keys in source code (credential leakage):
1.  **Dynamic Secrets:** Secrets are injected at runtime using the **Vault Agent Sidecar Injector** on EKS.
2.  **No Hardcoded Secrets:** Application configurations reference Vault secret paths (e.g., `vault:secret/data/production/database#password`) instead of raw values.
3.  **Transit Cryptography:** Vault manages the keys for PostgreSQL columns decryption. The application calls Vault’s Transit API to encrypt and decrypt sensitive fields without handling raw encryption keys.
4.  **Audit Logging:** Every secrets read request is logged by Vault, showing which pod and service account requested the secret.

---

## 4. Data Management & Masking Guidelines

For compliance with the **RBI Master Direction on IT Governance**, customer transaction data must not be exposed to developers in non-production environments:

1.  **Production Data Masking:** Data copied from Production to Pre-Prod must pass through an automated ETL pipeline that performs:
    *   *Obfuscation:* Mask credit card numbers (PANs) to match `4532-XXXX-XXXX-1234` (PCI-DSS compliance).
    *   *Anonymization:* Replace customer names, email addresses, and phone numbers with generated data using cryptographic hashes.
    *   *Hashing:* Re-hash banking identifiers using salt hashes.
2.  **Zero Developer Access to Raw Backups:** Developers are restricted from downloading production or pre-production database backups. Backups are encrypted at rest using KMS keys managed by security teams.

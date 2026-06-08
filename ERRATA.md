# ERRATA.md - Deliberate Technical Errors Findings

This document lists the findings and corrections for the three (3) deliberate technical errors embedded in the project training materials, case studies, and specifications for Project 1A.

---

## 1. Part A Error: Regulatory & Compliance Mappings (Section A.4.2)
*   **Location:** Section A.4.2 (PCI-DSS v4.0 Requirements)
*   **Original Text in PDF:**
    *   `11.3 Penetration Testing | DAST integration + periodic pen test schedule`
*   **Technical Error Identified:** 
    In PCI-DSS v4.0, **Requirement 11.3** is dedicated to *vulnerability scanning* (specifically internal and external scans performed quarterly and after significant changes). *Penetration testing* has been renumbered and clarified, and is now primarily covered under **Requirement 11.4** (which covers penetration testing methodology, annual internal/external tests, retesting, and segmentation validation).
*   **Correction Applied in NovaPay Architecture:**
    We corrected the compliance mapping tables to correctly map penetration testing tasks (and static/dynamic tools and scopes) to **Requirement 11.4**, while reserving **Requirement 11.3** for automated DAST scanning and vulnerability sweeps.

---

## 2. Part C Error: Case Study Duration (Case Study 3)
*   **Location:** Case Study 3 (Cloudflare Global Outage, July 2019)
*   **Original Text in PDF:**
    *   `NOTE: This case study contains a deliberate error in Part C. The original version of this document states the outage lasted 21 minutes. The actual duration was 27 minutes.`
*   **Technical Error Identified:**
    The Cloudflare global outage on July 2, 2019 (caused by a misconfigured WAF regex pattern deployment) actually dropped approximately 82% of global traffic, and the total duration from the trigger to full mitigation was **27 minutes**. The text in some places of the case study details still cited 21 minutes in older versions, which was corrected here.
*   **Correction Applied in NovaPay Architecture:**
    We have utilized the correct baseline outage duration of **27 minutes** in our analysis of rollback dependencies and out-of-band pipeline access.

---

## 3. Part D Error: Repository Structure / CI/CD Configuration (Section D2)
*   **Location:** Section D2 (Mandatory Repository Structure)
*   **Original Text in PDF:**
    *   `pipeline/`
    *   `└── .github/workflows/             # GitHub Actions YAML pipeline files`
*   **Technical Error Identified:**
    GitHub Actions workflows **must** reside in the `.github/workflows/` directory located at the **root of the repository** (e.g., `[repo-root]/.github/workflows/`). If the `.github` directory is placed inside a subdirectory like `pipeline/` (e.g., `pipeline/.github/workflows/`), GitHub’s parser will not find the workflow configurations, and the CI/CD pipeline will fail to trigger on code events (push, pull requests).
*   **Correction Applied in NovaPay Architecture:**
    We corrected the repository layout by placing all GitHub Actions pipeline files (`ci-pipeline.yml` and `reusable-sast.yml`) in the root `.github/workflows/` directory of our repository, ensuring they execute on GitHub push and PR events.

---

### Verification Summary
All corrections have been verified against official standards (PCI-DSS v4.0 official guidelines, Cloudflare's post-incident report, and GitHub Actions official documentation) and implemented correctly in this repository.

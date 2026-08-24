# CI/CD Execution Guide — GitHub Actions Pipeline

This guide outlines the 13-stage GitHub Actions CI/CD deployment & testing pipeline configured in `.github/workflows/deploy-and-test.yml`.

---

## 1. Workflow Triggers

The workflow triggers automatically on:
- **`push`** to `main` or `master` branch.
- **`pull_request`** targeting `main` or `master` branch.
- **`workflow_dispatch`** (manual trigger from GitHub Actions tab).

---

## 2. Pipeline Stages Overview

```
Stage 1: Repository Checkout
  ↓
Stage 2: Setup Python & Install Dependencies (Selenium, pandas, openpyxl)
  ↓
Stage 3: Build Static Web Application Bundle
  ↓
Stage 4: Code & Workflow Static Analysis
  ↓
Stage 5: Deploy Application Bundle to GitHub Pages
  ↓
Stage 6: Wait for Live Deployment Readiness (Polling HTTP 200)
  ↓
Stage 7: Live Endpoint Verification
  ↓
Stage 8: Execute Selenium E2E Tests (400+ E2E, Unit, Load, Validation, Deploy)
  ↓
Stage 9: Generate Interactive HTML Reports & Dashboard
  ↓
Stage 10: Generate Excel Workbooks & Defect Summaries
  ↓
Stage 11: Upload All Reports & Screenshots as GitHub Action Artifacts (Retention: 30 Days)
  ↓
Stage 12: Publish Markdown Execution Summary to $GITHUB_STEP_SUMMARY
  ↓
Stage 13: Store Historical Results for Trend Metrics
```

---

## 3. Mandatory Live Target Rule

> [!IMPORTANT]
> Selenium tests in CI **never** run against `localhost` or local servers. Tests strictly execute against the **live deployment URL** (`https://<username>.github.io/<repository-name>/` or dynamically assigned GitHub Pages deployment URL).

---

## 4. Viewing Workflow Artifacts in GitHub

1. Navigate to the **Actions** tab in your GitHub repository.
2. Click on the latest workflow run.
3. Scroll down to the **Artifacts** section.
4. Download `Automation-Test-Execution-Reports.zip` to retrieve all Excel reports, HTML dashboards, JSON results, screenshots, and logs.
5. View the formatted markdown summary directly under the **Summary** view of the job run.

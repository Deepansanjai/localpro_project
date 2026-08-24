# Troubleshooting Guide — Phase 7 Automation & CI/CD Pipeline

This document provides resolutions for common issues during test execution and pipeline deployment.

---

## 1. ChromeDriver / Browser Initialization Issues

### Symptom: `SessionNotCreatedException` or `WebDriverException`
- **Cause**: Chrome version on the system does not match ChromeDriver binaries, or missing display server in CI.
- **Resolution**:
  - Ensure Selenium 4 is installed (`pip install selenium>=4.15.0`). Selenium 4 manages ChromeDrivers automatically.
  - Verify Chrome browser is installed on your OS.
  - In CI environment (Ubuntu), ensure `--headless=new` and `--no-sandbox` flags are enabled in `DriverFactory`.

---

## 2. Live Deployment Timeout / HTTP Non-200 Response

### Symptom: Stage 6 Polling times out or returns HTTP 404 / 500
- **Cause**: GitHub Pages build is still processing or repository pages permission settings are incomplete.
- **Resolution**:
  - Verify GitHub Pages is turned ON under **Settings > Pages** in your GitHub repository.
  - Ensure **Source** is set to **GitHub Actions**.
  - Check workflow permissions in `.github/workflows/deploy-and-test.yml`:
    ```yaml
    permissions:
      contents: write
      pages: write
      id-token: write
    ```

---

## 3. Pipeline Failure due to Pass Percentage Threshold

### Symptom: Workflow fails at Stage 8 with exit code 1
- **Cause**: The pass rate of executed test cases fell below the mandatory **95.0% threshold**.
- **Resolution**:
  - Download the `Automation-Test-Execution-Reports` artifact zip.
  - Open `Failed_Test_Cases.xlsx` or `execution-report.html`.
  - Check failure stack traces and failure reasons.
  - Resolve application defects or adjust selector timeouts in `automation/config/config.py`.

---

## 4. Missing Excel or HTML Reports

### Symptom: Excel or HTML reports not generated in output directory
- **Cause**: Missing `openpyxl`, `pandas`, or `jinja2` dependencies.
- **Resolution**:
  - Re-install dependencies:
    ```bash
    pip install pandas openpyxl jinja2
    ```

# Local Execution Guide — Selenium Automation Framework

This guide provides instructions for running the Phase 7 Selenium Automation Framework locally on your machine.

---

## 1. Prerequisites

- **Python 3.9+** installed (`python --version`)
- **Google Chrome** browser installed
- **Git** installed

---

## 2. Environment Setup

1. Open your terminal in the root repository directory:
   ```bash
   cd stitch_localpro_marketplace_ui_ux
   ```

2. (Optional) Create and activate a Python virtual environment:
   ```bash
   python -m venv venv
   # On Windows:
   venv\Scripts\activate
   # On Linux/Mac:
   source venv/bin/activate
   ```

3. Install required Python packages:
   ```bash
   pip install -r automation/requirements.txt
   ```

---

## 3. Configuration Settings

The framework can be configured using environment variables:

| Environment Variable | Default Value | Description |
|---|---|---|
| `BASE_URL` | `https://Deepansanjai.github.io/localpro_project` | Live deployment URL under test |
| `HEADLESS` | `true` | Set to `false` to view browser UI while running |
| `WINDOW_WIDTH` | `1920` | Browser window width |
| `WINDOW_HEIGHT` | `1080` | Browser window height |
| `PASS_RATE_THRESHOLD` | `95.0` | Minimum pass rate required to pass pipeline gate |

### Running in Headed Mode (Visual Browser Execution)
To see Google Chrome run the tests visually:
```powershell
# On PowerShell:
$env:HEADLESS="false"
python automation/run_tests.py
```

### Running against a Custom BASE_URL
```powershell
$env:BASE_URL="https://yourusername.github.io/yourrepo"
python automation/run_tests.py
```

---

## 4. Execution Commands

Run all test suites (400+ E2E, 300 Unit, 300 Load, 300 Validation, 300 Deploy):
```bash
python automation/run_tests.py
```

---

## 5. Viewing Generated Reports

After execution completes, open the generated outputs in `automation/Test Results/`:

- **Excel Workbooks**: Located in `automation/Test Results/Excel/`
  - `Automation_Test_Report.xlsx` (6 sheets: Executed Test Cases, Passed Tests, Failed Tests, Skipped Tests, Execution Metrics, Defect Summary)
  - `Failed_Test_Cases.xlsx`
  - `Passed_Test_Cases.xlsx`
  - `Summary_Report.xlsx`
- **HTML Dashboards**: Located in `automation/Test Results/HTML/`
  - Open `execution-report.html` or `dashboard.html` in Chrome/Edge/Firefox.
- **Markdown Summary**: Located in `automation/Test Results/Summary/summary.md`
- **JSON Results**: Located in `automation/Test Results/JSON/execution-results.json`
- **Screenshots**: Located in `automation/Test Results/Screenshots/`
- **Logs**: Located in `automation/Test Results/Logs/automation.log`

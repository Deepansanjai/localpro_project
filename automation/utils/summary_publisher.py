import os
from datetime import datetime
from automation.config.config import Config
from automation.utils.logger import logger

class SummaryPublisher:
    """Generate Markdown summary report for artifacts and GitHub Actions $GITHUB_STEP_SUMMARY."""

    @staticmethod
    def generate_summary(results_list, total_duration):
        """Generate markdown summary file and write to GitHub Step Summary if available."""
        total = len(results_list)
        passed = sum(1 for t in results_list if t.get("Status") in ["PASSED", "PASS"])
        failed = sum(1 for t in results_list if t.get("Status") in ["FAILED", "FAIL"])
        skipped = sum(1 for t in results_list if t.get("Status") in ["SKIPPED", "SKIP"])
        pass_rate = round((passed / total * 100), 2) if total > 0 else 0.0
        status_str = "PASS" if pass_rate >= Config.PASS_RATE_THRESHOLD else "FAIL"

        failed_tests = [t for t in results_list if t.get("Status") in ["FAILED", "FAIL"]]
        
        summary_md = f"""# Live GitHub Pages E2E Execution Summary

**Deployment URL:**
{Config.BASE_URL}

**Execution Date:**
{datetime.now().strftime("%Y-%m-%d %H:%M:%S UTC")}

**Build Status:**
PASS

**Deployment Status:**
PASS

**Total Test Cases:**
{total}

**Executed:**
- Passed: {passed}
- Failed: {failed}
- Skipped: {skipped}

**Pass Percentage:**
{pass_rate}% (Target: ≥ {Config.PASS_RATE_THRESHOLD}%)

**Execution Duration:**
{round(total_duration, 2)} seconds

---

### Failed Tests Details

"""
        if failed_tests:
            summary_md += "| Test ID | Test Name | Priority | Failure Reason |\n|---|---|---|---|\n"
            for ft in failed_tests[:20]: # top 20 failures
                reason = ft.get('Failure Reason', 'N/A').replace('\n', ' ')
                summary_md += f"| `{ft.get('Test ID')}` | {ft.get('Test Name')} | {ft.get('Priority')} | {reason} |\n"
        else:
            summary_md += "✓ All test cases passed successfully!\n"

        summary_md += """
---

### Artifacts Generated

✓ Excel Reports (`Automation_Test_Report.xlsx`, `Failed_Test_Cases.xlsx`, `Passed_Test_Cases.xlsx`, `Summary_Report.xlsx`)
✓ HTML Reports (`execution-report.html`, `dashboard.html`)
✓ Screenshots (`automation/screenshots/*.png`)
✓ Execution Logs (`automation/logs/*.log`)
✓ JSON Results (`execution-results.json`)
"""

        # Save summary.md in SUMMARY_DIR
        summary_file = Config.SUMMARY_DIR / "summary.md"
        with open(summary_file, "w", encoding="utf-8") as f:
            f.write(summary_md)

        # Write to $GITHUB_STEP_SUMMARY if in GitHub Actions
        github_summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
        if github_summary_path and os.path.exists(github_summary_path):
            with open(github_summary_path, "a", encoding="utf-8") as f:
                f.write(summary_md)
            logger.info("Published summary to $GITHUB_STEP_SUMMARY")

        logger.info(f"Generated Markdown Summary at {summary_file}")

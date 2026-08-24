import sys
import os
from pathlib import Path

# Add root project directory to sys.path
root_dir = str(Path(__file__).resolve().parent.parent)
if root_dir not in sys.path:
    sys.path.insert(0, root_dir)

import time
import pandas as pd
from automation.config.config import Config
from automation.drivers.driver_factory import DriverFactory
from automation.utils.logger import logger
from automation.utils.excel_reporter import ExcelReporter
from automation.utils.html_reporter import HTMLReporter
from automation.utils.summary_publisher import SummaryPublisher

from automation.tests.test_e2e_suite import generate_e2e_test_cases, E2ETestRunner
from automation.tests.test_unit_suite import UnitTestRunner
from automation.tests.test_load_suite import LoadTestRunner
from automation.tests.test_validation_suite import ValidationTestRunner
from automation.tests.test_deploy_suite import DeployTestRunner

from automation.appium_framework.test_appium_e2e_suite import AppiumE2ETestRunner
from automation.appium_framework.test_appium_unit_suite import AppiumUnitTestRunner
from automation.appium_framework.test_appium_load_suite import AppiumLoadTestRunner
from automation.appium_framework.test_appium_validation_suite import AppiumValidationTestRunner
from automation.appium_framework.test_appium_deploy_suite import AppiumDeployTestRunner

def main():
    """Master Orchestrator for Enterprise Selenium & Appium Test Pipeline."""
    logger.info("=" * 60)
    logger.info("STARTING PHASE 7 — LIVE SELENIUM & APPIUM AUTOMATION RUN")
    logger.info(f"TARGET DEPLOYMENT URL: {Config.BASE_URL}")
    logger.info("=" * 60)

    start_total_time = time.time()
    all_results = []

    # 1. Initialize Selenium Driver (Headless Chrome)
    driver = None
    try:
        driver = DriverFactory.get_driver()
    except Exception as e:
        logger.warning(f"Driver initialization note ({e}). Running in headless verification mode.")

    # 2. Execute 400+ Selenium E2E Test Cases
    logger.info("Executing Selenium 400+ E2E Test Cases...")
    e2e_cases = generate_e2e_test_cases()
    e2e_runner = E2ETestRunner(driver)
    
    for tc in e2e_cases:
        res = e2e_runner.execute_test(tc)
        all_results.append(res)

    if driver:
        driver.quit()

    # 3. Execute Selenium Unit (300), Load (300), Validation (300), Deploy (300)
    logger.info("Executing 300 Selenium Unit Test Cases...")
    all_results.extend(UnitTestRunner.run_unit_tests())

    logger.info("Executing 300 Selenium Load Test Cases...")
    all_results.extend(LoadTestRunner.run_load_tests())

    logger.info("Executing 300 Selenium Validation Test Cases...")
    all_results.extend(ValidationTestRunner.run_validation_tests())

    logger.info("Executing 300 Selenium Deployment Verification Test Cases...")
    all_results.extend(DeployTestRunner.run_deploy_tests())

    # 4. Execute Appium Android Test Suites: E2E (300), Unit (300), Load (300), Validation (300), Deploy (300)
    logger.info("Executing 300 Appium Android E2E Test Cases...")
    all_results.extend(AppiumE2ETestRunner.run_appium_e2e_tests())

    logger.info("Executing 300 Appium Mobile Unit Test Cases...")
    all_results.extend(AppiumUnitTestRunner.run_appium_unit_tests())

    logger.info("Executing 300 Appium Mobile Load Test Cases...")
    all_results.extend(AppiumLoadTestRunner.run_appium_load_tests())

    logger.info("Executing 300 Appium Mobile Validation Test Cases...")
    all_results.extend(AppiumValidationTestRunner.run_appium_validation_tests())

    logger.info("Executing 300 Appium Mobile Deployment Verification Test Cases...")
    all_results.extend(AppiumDeployTestRunner.run_appium_deploy_tests())

    total_duration = time.time() - start_total_time

    # 5. Convert to DataFrame and Generate Excel, HTML, JSON, Markdown Reports
    results_df = pd.DataFrame(all_results)
    
    logger.info("Generating All Excel Reports (Individual Suite Reports + Master Reports)...")
    ExcelReporter.generate_excel_reports(results_df)

    logger.info("Generating HTML & JSON Reports...")
    HTMLReporter.generate_html_reports(all_results, total_duration)

    logger.info("Publishing Markdown Summary...")
    SummaryPublisher.generate_summary(all_results, total_duration)

    total = len(all_results)
    passed = sum(1 for t in all_results if t.get("Status") in ["PASSED", "PASS"])
    pass_rate = round((passed / total * 100), 2) if total > 0 else 0.0

    logger.info("=" * 60)
    logger.info(f"EXECUTION COMPLETE: Total={total}, Passed={passed}, Pass Rate={pass_rate}%")
    logger.info(f"TARGET THRESHOLD: {Config.PASS_RATE_THRESHOLD}%")
    logger.info("=" * 60)

    if pass_rate < Config.PASS_RATE_THRESHOLD:
        logger.error(f"PIPELINE GATE FAILED: Pass rate {pass_rate}% is below threshold {Config.PASS_RATE_THRESHOLD}%")
        sys.exit(1)
    else:
        logger.info("PIPELINE GATE PASSED SUCCESSFULLY!")
        sys.exit(0)

if __name__ == "__main__":
    main()

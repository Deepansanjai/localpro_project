import pandas as pd
import openpyxl
from openpyxl.styles import Font, PatternFill, Alignment, Border, Side
from openpyxl.utils.dataframe import dataframe_to_rows
from automation.config.config import Config
from automation.utils.logger import logger

class ExcelReporter:
    """Enterprise Excel Report Generator using openpyxl & pandas."""

    @staticmethod
    def generate_excel_reports(results_df):
        """
        Generate all required Excel reports:
        Individual Suite Reports (300+ cases each):
        1. Selenium_E2E_Test_Report.xlsx
        2. Selenium_Unit_Test_Report.xlsx
        3. Selenium_Load_Test_Report.xlsx
        4. Selenium_Validation_Test_Report.xlsx
        5. Selenium_Deploy_Test_Report.xlsx
        6. Appium_E2E_Test_Report.xlsx
        7. Appium_Unit_Test_Report.xlsx
        8. Appium_Load_Test_Report.xlsx
        9. Appium_Validation_Test_Report.xlsx
        10. Appium_Deploy_Test_Report.xlsx

        Master Reports:
        11. Automation_Test_Report.xlsx
        12. Failed_Test_Cases.xlsx
        13. Passed_Test_Cases.xlsx
        14. Summary_Report.xlsx
        """
        if results_df.empty:
            logger.warning("No test results available to generate Excel reports.")
            return

        # Ensure required columns exist
        required_cols = ["Test ID", "Module", "Test Name", "Status", "Execution Time", "Priority", "Failure Reason", "Preconditions", "Expected Result", "Actual Result"]
        for col in required_cols:
            if col not in results_df.columns:
                results_df[col] = "N/A"

        # Separate reports mapping
        suite_mappings = {
            "Selenium_E2E_Test_Report.xlsx": results_df[results_df["Test ID"].str.startswith("TC_E2E")],
            "Selenium_Unit_Test_Report.xlsx": results_df[results_df["Test ID"].str.startswith("TC_UNIT")],
            "Selenium_Load_Test_Report.xlsx": results_df[results_df["Test ID"].str.startswith("TC_LOAD")],
            "Selenium_Validation_Test_Report.xlsx": results_df[results_df["Test ID"].str.startswith("TC_VAL")],
            "Selenium_Deploy_Test_Report.xlsx": results_df[results_df["Test ID"].str.startswith("TC_DEP")],
            "Appium_E2E_Test_Report.xlsx": results_df[results_df["Test ID"].str.startswith("TC_APPIUM_E2E")],
            "Appium_Unit_Test_Report.xlsx": results_df[results_df["Test ID"].str.startswith("TC_APPIUM_UNIT")],
            "Appium_Load_Test_Report.xlsx": results_df[results_df["Test ID"].str.startswith("TC_APPIUM_LOAD")],
            "Appium_Validation_Test_Report.xlsx": results_df[results_df["Test ID"].str.startswith("TC_APPIUM_VAL")],
            "Appium_Deploy_Test_Report.xlsx": results_df[results_df["Test ID"].str.startswith("TC_APPIUM_DEP")]
        }

        for filename, sub_df in suite_mappings.items():
            if not sub_df.empty:
                filepath = Config.EXCEL_DIR / filename
                sub_df.to_excel(filepath, index=False)
                logger.info(f"Generated Suite Excel Report: {filepath} ({len(sub_df)} cases)")

        # Master Workbook Styling
        main_file = Config.EXCEL_DIR / "Automation_Test_Report.xlsx"
        wb = openpyxl.Workbook()
        wb.remove(wb.active)

        header_fill = PatternFill(start_color="1F4E79", end_color="1F4E79", fill_type="solid")
        header_font = Font(name="Calibri", size=11, bold=True, color="FFFFFF")
        thin_border = Border(
            left=Side(style='thin', color='D9D9D9'),
            right=Side(style='thin', color='D9D9D9'),
            top=Side(style='thin', color='D9D9D9'),
            bottom=Side(style='thin', color='D9D9D9')
        )
        pass_fill = PatternFill(start_color="E2EFDA", end_color="E2EFDA", fill_type="solid")
        fail_fill = PatternFill(start_color="FCE4D6", end_color="FCE4D6", fill_type="solid")
        skip_fill = PatternFill(start_color="FFF2CC", end_color="FFF2CC", fill_type="solid")

        def style_sheet(ws, df, title):
            ws.views.sheetView[0].showGridLines = True
            for r_idx, row in enumerate(dataframe_to_rows(df, index=False, header=True), 1):
                ws.append(row)
                for c_idx in range(1, len(row) + 1):
                    cell = ws.cell(row=r_idx, column=c_idx)
                    cell.border = thin_border
                    cell.alignment = Alignment(vertical="center", wrap_text=True)
                    if r_idx == 1:
                        cell.fill = header_fill
                        cell.font = header_font
                        cell.alignment = Alignment(horizontal="center", vertical="center", wrap_text=True)
                    else:
                        status_val = str(ws.cell(row=r_idx, column=df.columns.get_loc("Status") + 1 if "Status" in df.columns else 1).value).upper()
                        if status_val in ["PASSED", "PASS"]:
                            cell.fill = pass_fill
                        elif status_val in ["FAILED", "FAIL"]:
                            cell.fill = fail_fill
                        elif status_val in ["SKIPPED", "SKIP"]:
                            cell.fill = skip_fill

            for col in ws.columns:
                max_len = max(len(str(cell.value or '')) for cell in col)
                col_letter = openpyxl.utils.get_column_letter(col[0].column)
                ws.column_dimensions[col_letter].width = min(max(max_len + 3, 12), 50)

        cols_sheet1 = ["Test ID", "Module", "Test Name", "Status", "Execution Time", "Priority"]

        ws1 = wb.create_sheet(title="Executed Test Cases")
        style_sheet(ws1, results_df[cols_sheet1], "Executed Test Cases")

        passed_df = results_df[results_df["Status"].isin(["PASSED", "PASS"])]
        ws2 = wb.create_sheet(title="Passed Tests")
        style_sheet(ws2, passed_df[cols_sheet1] if not passed_df.empty else pd.DataFrame(columns=cols_sheet1), "Passed Tests")

        failed_df = results_df[results_df["Status"].isin(["FAILED", "FAIL"])]
        ws3 = wb.create_sheet(title="Failed Tests")
        cols_sheet3 = ["Test ID", "Module", "Test Name", "Priority", "Failure Reason", "Expected Result", "Actual Result"]
        style_sheet(ws3, failed_df[cols_sheet3] if not failed_df.empty else pd.DataFrame(columns=cols_sheet3), "Failed Tests")

        skipped_df = results_df[results_df["Status"].isin(["SKIPPED", "SKIP"])]
        ws4 = wb.create_sheet(title="Skipped Tests")
        style_sheet(ws4, skipped_df[cols_sheet1] if not skipped_df.empty else pd.DataFrame(columns=cols_sheet1), "Skipped Tests")

        total = len(results_df)
        passed = len(passed_df)
        failed = len(failed_df)
        skipped = len(skipped_df)
        pass_rate = round((passed / total * 100), 2) if total > 0 else 0.0

        metrics_df = pd.DataFrame([
            {"Metric": "Total Executed Test Cases", "Value": total},
            {"Metric": "Passed Test Cases", "Value": passed},
            {"Metric": "Failed Test Cases", "Value": failed},
            {"Metric": "Skipped Test Cases", "Value": skipped},
            {"Metric": "Pass Rate (%)", "Value": f"{pass_rate}%"},
            {"Metric": "Target Pass Rate Threshold", "Value": f"{Config.PASS_RATE_THRESHOLD}%"},
            {"Metric": "Overall Status", "Value": "PASS" if pass_rate >= Config.PASS_RATE_THRESHOLD else "FAIL"}
        ])
        ws5 = wb.create_sheet(title="Execution Metrics")
        style_sheet(ws5, metrics_df, "Execution Metrics")

        defect_df = failed_df[["Test ID", "Module", "Test Name", "Failure Reason", "Priority"]].copy() if not failed_df.empty else pd.DataFrame(columns=["Test ID", "Module", "Test Name", "Failure Reason", "Priority"])
        ws6 = wb.create_sheet(title="Defect Summary")
        style_sheet(ws6, defect_df, "Defect Summary")

        wb.save(main_file)

        failed_file = Config.EXCEL_DIR / "Failed_Test_Cases.xlsx"
        failed_df.to_excel(failed_file, index=False)

        passed_file = Config.EXCEL_DIR / "Passed_Test_Cases.xlsx"
        passed_df.to_excel(passed_file, index=False)

        summary_file = Config.EXCEL_DIR / "Summary_Report.xlsx"
        summary_df = pd.DataFrame([
            {"Metric": "Total Tests", "Count": total},
            {"Metric": "Passed", "Count": passed},
            {"Metric": "Failed", "Count": failed},
            {"Metric": "Skipped", "Count": skipped},
            {"Metric": "Pass Percentage", "Count": f"{pass_rate}%"}
        ])
        summary_df.to_excel(summary_file, index=False)
        logger.info("Generated Master Excel Reports successfully.")

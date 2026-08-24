from selenium.webdriver.common.by import By
from automation.pages.base_page import BasePage

class FormsPage(BasePage):
    """Page Object for Forms, Problem Description, Wizard, File Uploads."""
    
    PROBLEM_DESC_INPUT = (By.CSS_SELECTOR, "textarea, input[name='description']")
    CATEGORY_SELECT = (By.CSS_SELECTOR, "select[name='category'], .category-dropdown")
    SUBMIT_JOB_BTN = (By.CSS_SELECTOR, "button[type='submit'], .submit-job-btn")
    FILE_INPUT = (By.CSS_SELECTOR, "input[type='file']")
    SUCCESS_BANNER = (By.CSS_SELECTOR, ".success-banner, .alert-success")

    def submit_problem(self, description, category="Plumbing"):
        """Fill and submit problem description form."""
        if self.is_displayed(self.PROBLEM_DESC_INPUT):
            self.enter_text(self.PROBLEM_DESC_INPUT, description)
            if self.is_displayed(self.SUBMIT_JOB_BTN):
                self.safe_click(self.SUBMIT_JOB_BTN)

    def upload_file(self, file_path):
        """Upload file using file input element."""
        if self.is_displayed(self.FILE_INPUT):
            element = self.find(self.FILE_INPUT)
            element.send_keys(file_path)

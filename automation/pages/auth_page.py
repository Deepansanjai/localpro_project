from selenium.webdriver.common.by import By
from automation.pages.base_page import BasePage

class AuthPage(BasePage):
    """Page Object for Authentication (Login / Register / Roles)."""
    
    EMAIL_INPUT = (By.CSS_SELECTOR, "input[type='email'], input[name='email'], input[id*='email']")
    PASSWORD_INPUT = (By.CSS_SELECTOR, "input[type='password'], input[name='password'], input[id*='pass']")
    LOGIN_SUBMIT_BTN = (By.CSS_SELECTOR, "button[type='submit'], input[type='submit']")
    ROLE_CUSTOMER_BTN = (By.CSS_SELECTOR, "button[id*='customer'], div[class*='role-customer']")
    ROLE_PRO_BTN = (By.CSS_SELECTOR, "button[id*='worker'], div[class*='role-pro']")
    ERROR_ALERT = (By.CSS_SELECTOR, ".error-message, .alert-danger, [role='alert']")

    def perform_login(self, email, password):
        """Execute login attempt."""
        if self.is_displayed(self.EMAIL_INPUT):
            self.enter_text(self.EMAIL_INPUT, email)
            self.enter_text(self.PASSWORD_INPUT, password)
            self.safe_click(self.LOGIN_SUBMIT_BTN)

    def select_role(self, is_professional=False):
        """Select role in onboarding/role selection."""
        target = self.ROLE_PRO_BTN if is_professional else self.ROLE_CUSTOMER_BTN
        if self.is_displayed(target):
            self.safe_click(target)

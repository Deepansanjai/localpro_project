from selenium.webdriver.common.by import By
from automation.pages.base_page import BasePage
from automation.config.config import Config

class HomePage(BasePage):
    """Page Object for main landing/home page."""
    
    # Locators
    HEADER_TITLE = (By.TAG_NAME, "h1")
    NAV_LOGIN_BTN = (By.CSS_SELECTOR, "a[href*='login'], button[id*='login']")
    NAV_REGISTER_BTN = (By.CSS_SELECTOR, "a[href*='register'], button[id*='register']")
    SEARCH_INPUT = (By.CSS_SELECTOR, "input[type='text'], input[placeholder*='Search']")
    SEARCH_BUTTON = (By.CSS_SELECTOR, "button[type='submit'], button[id*='search']")
    CATEGORY_CARDS = (By.CLASS_NAME, "category-card")
    FOOTER = (By.TAG_NAME, "footer")

    def open(self):
        """Navigate to home page."""
        self.navigate_to(Config.BASE_URL)

    def get_title_text(self):
        """Return header title text."""
        return self.get_text(self.HEADER_TITLE)

    def is_loaded(self):
        """Verify page is rendered."""
        return self.driver.execute_script("return document.readyState") == "complete"

import time
from selenium.webdriver.support.ui import WebDriverWait
from selenium.webdriver.support import expected_conditions as EC
from selenium.common.exceptions import TimeoutException, NoSuchElementException
from automation.config.config import Config
from automation.utils.logger import logger
from automation.utils.screenshot import ScreenshotManager

class BasePage:
    """Base Page Object containing common element interactions and explicit waits."""

    def __init__(self, driver):
        self.driver = driver
        self.wait = WebDriverWait(self.driver, Config.EXPLICIT_WAIT)

    def navigate_to(self, url):
        """Navigate to specified URL."""
        logger.info(f"Navigating to: {url}")
        self.driver.get(url)

    def find(self, locator):
        """Find element using explicit wait for visibility."""
        try:
            return self.wait.until(EC.visibility_of_element_located(locator))
        except TimeoutException:
            logger.error(f"Element not visible within {Config.EXPLICIT_WAIT}s: {locator}")
            raise

    def find_all(self, locator):
        """Find all matching elements."""
        try:
            return self.wait.until(EC.presence_of_all_elements_located(locator))
        except TimeoutException:
            return []

    def safe_click(self, locator):
        """Click element safely using explicit wait for element to be clickable."""
        try:
            element = self.wait.until(EC.element_to_be_clickable(locator))
            element.click()
            logger.info(f"Clicked element: {locator}")
        except Exception as e:
            logger.error(f"Failed to click element {locator}: {e}")
            raise

    def enter_text(self, locator, text):
        """Clear and type text into element."""
        try:
            element = self.find(locator)
            element.clear()
            element.send_keys(text)
            logger.info(f"Entered text into {locator}")
        except Exception as e:
            logger.error(f"Failed entering text into {locator}: {e}")
            raise

    def get_text(self, locator):
        """Get visible text from element."""
        try:
            return self.find(locator).text
        except Exception as e:
            logger.error(f"Failed getting text from {locator}: {e}")
            return ""

    def is_displayed(self, locator, timeout=5):
        """Check if element is displayed without throwing exception."""
        try:
            wait = WebDriverWait(self.driver, timeout)
            return wait.until(EC.visibility_of_element_located(locator)).is_displayed()
        except (TimeoutException, NoSuchElementException):
            return False

    def get_browser_logs(self):
        """Retrieve browser console logs."""
        try:
            return self.driver.get_log("browser")
        except Exception:
            return []

    def scroll_to_element(self, locator):
        """Scroll element into view."""
        try:
            element = self.find(locator)
            self.driver.execute_script("arguments[0].scrollIntoView(true);", element)
        except Exception as e:
            logger.error(f"Failed scrolling to element {locator}: {e}")

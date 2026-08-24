import os
from selenium import webdriver
from selenium.webdriver.chrome.service import Service
from selenium.webdriver.chrome.options import Options
from automation.config.config import Config
from automation.utils.logger import logger

class DriverFactory:
    """Factory to initialize Selenium WebDriver instances."""

    @staticmethod
    def get_driver(headless=None):
        """Create and return a Chrome WebDriver instance with standard enterprise options."""
        if headless is None:
            headless = Config.HEADLESS

        chrome_options = Options()
        if headless:
            chrome_options.add_argument("--headless=new")
            chrome_options.add_argument("--disable-gpu")
        
        chrome_options.add_argument("--no-sandbox")
        chrome_options.add_argument("--disable-dev-shm-usage")
        chrome_options.add_argument(f"--window-size={Config.WINDOW_WIDTH},{Config.WINDOW_HEIGHT}")
        chrome_options.add_argument("--disable-extensions")
        chrome_options.add_argument("--disable-notifications")
        chrome_options.add_argument("--ignore-certificate-errors")
        chrome_options.add_argument("--remote-allow-origins=*")
        
        # Capability for logging
        chrome_options.set_capability("goog:loggingPrefs", {"browser": "ALL"})

        try:
            # Try standard Driver initialization (Selenium 4 auto-manages drivers)
            driver = webdriver.Chrome(options=chrome_options)
            driver.implicitly_wait(Config.IMPLICIT_WAIT)
            driver.set_page_load_timeout(Config.PAGE_LOAD_TIMEOUT)
            logger.info(f"Initialized Chrome Driver (Headless={headless})")
            return driver
        except Exception as e:
            logger.error(f"Failed to initialize Chrome Driver: {e}")
            raise e

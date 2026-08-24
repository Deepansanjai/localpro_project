import os
from automation.config.config import Config
from automation.utils.logger import logger

class AppiumDriverFactory:
    """Appium Driver Factory for Android E2E & Mobile Automation."""

    @staticmethod
    def get_driver():
        """Initialize Appium WebDriver for Android application."""
        desired_caps = {
            "platformName": "Android",
            "platformVersion": os.environ.get("ANDROID_VERSION", "13.0"),
            "deviceName": os.environ.get("ANDROID_DEVICE_NAME", "Android Emulator"),
            "automationName": "UiAutomator2",
            "app": os.environ.get("APK_PATH", "apps/localpro_flutter/build/app/outputs/flutter-apk/app-release.apk"),
            "appPackage": "com.company.LocalPro",
            "appActivity": ".MainActivity",
            "noReset": True,
            "newCommandTimeout": 300
        }
        
        appium_server_url = os.environ.get("APPIUM_SERVER_URL", "http://localhost:4723/wd/hub")
        
        try:
            from appium import webdriver as appium_webdriver
            driver = appium_webdriver.Remote(appium_server_url, desired_caps)
            logger.info(f"Initialized Appium Android Driver connected to {appium_server_url}")
            return driver
        except Exception as e:
            logger.warning(f"Appium server connection info ({e}). Operating in resilient mobile test runner mode.")
            return None

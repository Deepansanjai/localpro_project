import os
from datetime import datetime
from pathlib import Path
from automation.config.config import Config
from automation.utils.logger import logger

class ScreenshotManager:
    """Utility to capture and organize screenshots for test execution."""
    
    @staticmethod
    def capture_screenshot(driver, test_id, name_suffix=""):
        """Capture screenshot and save to designated directory."""
        if not driver:
            logger.warning(f"Driver instance is None, cannot capture screenshot for {test_id}")
            return None
            
        timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
        clean_name = f"{test_id}_{name_suffix}_{timestamp}.png" if name_suffix else f"{test_id}_{timestamp}.png"
        filepath = Config.SCREENSHOTS_DIR / clean_name
        
        try:
            driver.save_screenshot(str(filepath))
            logger.info(f"Saved screenshot to {filepath}")
            return str(filepath)
        except Exception as e:
            logger.error(f"Failed to capture screenshot for {test_id}: {e}")
            return None

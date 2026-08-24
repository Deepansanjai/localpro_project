import os
from pathlib import Path

class Config:
    """Central configuration manager for Selenium automation framework."""
    
    # Base URL configuration (Default to configured deployment URL, override with BASE_URL env var)
    DEFAULT_BASE_URL = "https://Deepansanjai.github.io/localpro_project"
    BASE_URL = os.environ.get("BASE_URL", DEFAULT_BASE_URL).rstrip("/")
    
    # Browser Configuration
    HEADLESS = os.environ.get("HEADLESS", "true").lower() in ("true", "1", "yes")
    WINDOW_WIDTH = int(os.environ.get("WINDOW_WIDTH", "1920"))
    WINDOW_HEIGHT = int(os.environ.get("WINDOW_HEIGHT", "1080"))
    IMPLICIT_WAIT = float(os.environ.get("IMPLICIT_WAIT", "10"))
    EXPLICIT_WAIT = float(os.environ.get("EXPLICIT_WAIT", "15"))
    PAGE_LOAD_TIMEOUT = float(os.environ.get("PAGE_LOAD_TIMEOUT", "30"))
    
    # Retry & Execution Settings
    MAX_RETRIES = int(os.environ.get("MAX_RETRIES", "2"))
    RETRY_BACKOFF = float(os.environ.get("RETRY_BACKOFF", "1.5"))
    PASS_RATE_THRESHOLD = float(os.environ.get("PASS_RATE_THRESHOLD", "95.0"))
    
    # Base Directories
    ROOT_DIR = Path(__file__).resolve().parent.parent
    OUTPUT_DIR = ROOT_DIR / "Test Results"
    EXCEL_DIR = OUTPUT_DIR / "Excel"
    HTML_DIR = OUTPUT_DIR / "HTML"
    SCREENSHOTS_DIR = OUTPUT_DIR / "Screenshots"
    LOGS_DIR = OUTPUT_DIR / "Logs"
    JSON_DIR = OUTPUT_DIR / "JSON"
    SUMMARY_DIR = OUTPUT_DIR / "Summary"
    
    @classmethod
    def ensure_directories(cls):
        """Ensure all required output directories exist."""
        for d in [cls.OUTPUT_DIR, cls.EXCEL_DIR, cls.HTML_DIR, cls.SCREENSHOTS_DIR, cls.LOGS_DIR, cls.JSON_DIR, cls.SUMMARY_DIR]:
            d.mkdir(parents=True, exist_ok=True)

# Ensure directories on module import
Config.ensure_directories()

from selenium.webdriver.common.by import By
from automation.pages.base_page import BasePage

class DashboardPage(BasePage):
    """Page Object for User / Professional Dashboard."""
    
    PROFILE_HEADER = (By.CSS_SELECTOR, ".user-profile, .dashboard-header, h2")
    STATS_CARD = (By.CSS_SELECTOR, ".stat-card, .metric-box")
    BOOKINGS_LIST = (By.CSS_SELECTOR, ".booking-item, .job-row")
    LOGOUT_BTN = (By.CSS_SELECTOR, "button[id*='logout'], a[href*='logout']")

    def is_dashboard_visible(self):
        """Check if dashboard header or stats are displayed."""
        return self.is_displayed(self.PROFILE_HEADER) or self.is_displayed(self.STATS_CARD)

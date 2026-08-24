import random
import string

class TestData:
    """Provider for mock test data and parametrized inputs."""

    @staticmethod
    def random_email():
        """Generate random valid email."""
        rand_str = ''.join(random.choices(string.ascii_lowercase + string.digits, k=8))
        return f"testuser_{rand_str}@example.com"

    @staticmethod
    def random_phone():
        """Generate 10-digit phone number."""
        return "+1" + "".join(random.choices(string.digits, k=10))

    VALID_CREDENTIALS = [
        {"email": "customer@localpro.com", "password": "Password123!", "role": "Customer"},
        {"email": "pro@localpro.com", "password": "ProPassword123!", "role": "Worker"},
        {"email": "admin@localpro.com", "password": "AdminPassword123!", "role": "Admin"}
    ]

    INVALID_CREDENTIALS = [
        {"email": "invalid_email", "password": "short", "error": "Invalid email format"},
        {"email": "nonexistent@localpro.com", "password": "WrongPassword", "error": "User not found"},
        {"email": "", "password": "", "error": "Required fields empty"}
    ]

    SERVICES = [
        "Plumbing Repair", "Electrical Wiring", "House Cleaning", 
        "Lawn Mowing", "Handyman Services", "HVAC Maintenance"
    ]

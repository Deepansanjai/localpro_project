import pytest
from fastapi.testclient import TestClient
try:
    from main import app
except ImportError:
    from backend.main import app

client = TestClient(app)

def test_send_and_verify_otp():
    # Test Send OTP
    response = client.post("/api/auth/send-otp", json={"phone_number": "+91 9876543210"})
    assert response.status_code == 200
    data = response.json()
    assert data["success"] is True
    assert "otp" in data
    otp_code = data["otp"]

    # Test Verify OTP
    verify_resp = client.post("/api/auth/verify-otp", json={"phone_number": "+91 9876543210", "otp": otp_code})
    assert verify_resp.status_code == 200
    verify_data = verify_resp.json()
    assert verify_data["success"] is True

def test_old_password_verification_and_change():
    # Verify Old Password
    verify_old = client.post("/api/auth/verify-old-password", json={"account_identifier": "test@example.com", "old_password": "oldpassword123"})
    assert verify_old.status_code == 200
    assert verify_old.json()["success"] is True

    # Change Password
    change_resp = client.post("/api/auth/change-password", json={"account_identifier": "test@example.com", "new_password": "newpassword123"})
    assert change_resp.status_code == 200
    assert change_resp.json()["success"] is True

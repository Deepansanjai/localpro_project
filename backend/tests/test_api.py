import pytest
from fastapi.testclient import TestClient
from main import app

client = TestClient(app)

def test_health_check():
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "healthy", "service": "LocalPro FastAPI Backend"}

def test_classify_problem_plumbing():
    response = client.post(
        "/api/ai/classify",
        json={"problem_description": "My kitchen sink is leaking water continuously"}
    )
    assert response.status_code == 200
    data = response.json()
    assert data["category"] == "Plumbing"
    assert data["urgency"] in ["HIGH", "EMERGENCY"]
    assert "Pipe Fitting" in data["required_skills"]

def test_classify_problem_ac():
    response = client.post(
        "/api/ai/classify",
        json={"problem_description": "Air conditioner is blowing warm air and compressor makes noise"}
    )
    assert response.status_code == 200
    data = response.json()
    assert data["category"] == "Ac Repair"
    assert data["price_min"] > 0

def test_recommend_workers():
    # Register a real worker first
    reg_resp = client.post(
        "/api/workers/register",
        json={
            "id": "w_test_plumber",
            "name": "Ramesh Kumar",
            "title": "Master Pipe Specialist",
            "category": "Plumbing",
            "rating": 4.9,
            "trust_score": 95,
            "hourly_rate": 45.0,
            "is_verified": True,
            "skills": ["Pipe Fitting", "Leak Detection", "Drain Cleaning"],
            "lat": 12.9340,
            "lng": 77.6220,
        }
    )
    assert reg_resp.status_code == 200

    response = client.post(
        "/api/matching/recommend",
        json={
            "category": "Plumbing",
            "problem_description": "Water leak in sink pipe",
            "latitude": 12.9352,
            "longitude": 77.6245
        }
    )
    assert response.status_code == 200
    data = response.json()
    assert data["total_matches"] > 0
    top_match = data["matches"][0]
    assert "match_score_percent" in top_match
    assert top_match["match_score_percent"] >= 60

def test_workers_and_bookings_crud():
    # Get all workers
    workers_resp = client.get("/api/workers")
    assert workers_resp.status_code == 200
    assert workers_resp.json()["total"] >= 1

    # Create real booking
    booking_resp = client.post(
        "/api/bookings/create",
        json={
            "customer_name": "Test Customer",
            "worker_id": "w_test_plumber",
            "worker_name": "Ramesh Kumar",
            "category": "Plumbing",
            "problem_text": "Sink leaking water",
            "address": "Koramangala, Bangalore",
            "total_cost": 65.0,
        }
    )
    assert booking_resp.status_code == 200
    assert booking_resp.json()["success"] is True
    assert booking_resp.json()["booking"]["status"] == "requested"

    # Get all bookings
    list_resp = client.get("/api/bookings")
    assert list_resp.status_code == 200
    assert list_resp.json()["total"] >= 1

def test_demand_analytics():
    response = client.get("/api/analytics/demand?region=Bangalore_Koramangala")
    assert response.status_code == 200
    data = response.json()
    assert data["demand_status"] in ["HIGH_DEMAND", "NORMAL_DEMAND"]
    assert len(data["top_requested_categories"]) > 0

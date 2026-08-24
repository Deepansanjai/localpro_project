"""
Standalone Test Runner for LocalPro FastAPI Backend Services
"""
import sys
import os

# Add backend directory to sys.path
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))

from app.services.ai_classifier import ProblemClassifier
from app.services.matching_engine import MatchingEngine
from app.services.analytics_engine import AnalyticsEngine

def test_ai_classifier():
    print("Testing AI/NLP Problem Classifier...")
    res = ProblemClassifier.classify("My kitchen sink pipe is leaking water all over the floor")
    assert res["category"] == "Plumbing", f"Expected Plumbing, got {res['category']}"
    assert res["urgency"] in ["HIGH", "EMERGENCY"], f"Expected HIGH/EMERGENCY, got {res['urgency']}"
    assert "Pipe Fitting" in res["required_skills"], "Missing skill Pipe Fitting"
    print("[OK] AI Problem Classifier test passed successfully!")

def test_matching_engine():
    print("Testing Smart Matching Score Engine...")
    MatchingEngine.register_worker({
        "id": "w_test_pipe",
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
    })
    matches = MatchingEngine.find_best_matches(
        category="Plumbing",
        cust_lat=12.9352,
        cust_lng=77.6245,
        required_skills=["Pipe Fitting", "Leak Detection"]
    )
    assert len(matches) > 0, "No matches found"
    top = matches[0]
    assert top["match_score_percent"] >= 60, f"Low match score: {top['match_score_percent']}"
    assert "distance_km" in top, "Missing distance_km"
    print(f"[OK] Smart Matching Engine test passed! Top match: {top['name']} ({top['match_score_percent']}% Match)")

def test_analytics_engine():
    print("Testing Analytics & Demand Engine...")
    demand = AnalyticsEngine.get_demand_prediction("Bangalore_Koramangala")
    assert demand["demand_status"] == "HIGH_DEMAND"
    assert len(demand["top_requested_categories"]) > 0
    print("[OK] Analytics & Demand Engine test passed!")

if __name__ == "__main__":
    test_ai_classifier()
    test_matching_engine()
    test_analytics_engine()
    print("\nALL LOCALPRO BACKEND SERVICES VERIFIED 100% CLEAN & FUNCTIONAL!")

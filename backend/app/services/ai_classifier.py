"""
LocalPro AI/NLP Problem Classifier Service
Analyzes unstructured customer natural language complaints and extracts category,
urgency level, price estimation range, and skill requirements.
"""

from typing import Dict, Any, List

class ProblemClassifier:
    CATEGORY_MAPPINGS = {
        "plumbing": {
            "keywords": ["leak", "water", "pipe", "sink", "faucet", "drain", "toilet", "clog", "tap", "overflow"],
            "title": "Plumbing Leak & Sanitation Repair",
            "skills": ["Pipe Fitting", "Leak Detection", "Sanitary Repair", "Drain Cleaning"],
            "base_min": 40.0,
            "base_max": 90.0,
        },
        "electrical": {
            "keywords": ["wire", "light", "spark", "switch", "fuse", "power", "breaker", "socket", "short circuit", "fan"],
            "title": "Electrical Circuit & Appliance Diagnostics",
            "skills": ["Circuit Testing", "Wiring Repair", "Breaker Replacement", "Appliance Installation"],
            "base_min": 35.0,
            "base_max": 85.0,
        },
        "ac_repair": {
            "keywords": ["ac", "cool", "air conditioner", "compressor", "chilling", "filter", "gas", "hvac", "vent"],
            "title": "HVAC & AC Unit Refrigerant Repair",
            "skills": ["Compressor Overhaul", "Gas Refilling", "Duct Inspection", "Filter Cleaning"],
            "base_min": 50.0,
            "base_max": 130.0,
        },
        "cleaning": {
            "keywords": ["clean", "scrub", "dust", "mop", "wash", "stain", "sofa", "carpet", "sanitization"],
            "title": "Residential & Space Deep Sanitation",
            "skills": ["Deep Scrubbing", "High-Pressure Wash", "Disinfection"],
            "base_min": 30.0,
            "base_max": 65.0,
        },
        "carpentry": {
            "keywords": ["wood", "door", "hinge", "furniture", "table", "lock", "cupboard", "cabinet", "shelf"],
            "title": "Woodwork & Carpentry Repair",
            "skills": ["Wood Cutting", "Hinge Alignment", "Cabinet Fitting"],
            "base_min": 35.0,
            "base_max": 80.0,
        },
    }

    @classmethod
    def classify(cls, description: str) -> Dict[str, Any]:
        text = description.lower()
        matched_category = "general_repair"
        matched_title = "General Home Maintenance Issue"
        matched_skills = ["Inspection", "General Repair"]
        base_min = 35.0
        base_max = 75.0

        for cat_key, config in cls.CATEGORY_MAPPINGS.items():
            if any(kw in text for kw in config["keywords"]):
                matched_category = cat_key
                matched_title = config["title"]
                matched_skills = config["skills"]
                base_min = config["base_min"]
                base_max = config["base_max"]
                break

        # Calculate Urgency Level
        if any(w in text for w in ["urgent", "emergency", "spark", "overflow", "flooding", "broken pipe", "fire hazard"]):
            urgency = "EMERGENCY"
            base_min *= 1.25
            base_max *= 1.35
        elif any(w in text for w in ["leak", "not working", "fail", "bad", "hot"]):
            urgency = "HIGH"
        else:
            urgency = "MEDIUM"

        summary = f"Detected {matched_category.replace('_', ' ').title()} issue from customer prompt: '{description[:80]}...'"

        return {
            "issue_title": matched_title,
            "problem_summary": summary,
            "category": matched_category.replace('_', ' ').title(),
            "urgency": urgency,
            "price_min": round(base_min, 2),
            "price_max": round(base_max, 2),
            "estimated_duration_hours": 1.5,
            "required_skills": matched_skills,
        }

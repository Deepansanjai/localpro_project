"""
LocalPro Matching Engine
Calculates weighted Match Score % for local registered workers based on skills, location, rating, trust, and availability.
"""

from typing import List, Dict, Any, Optional
import math

class MatchingEngine:
    # Dynamic in-memory registry of registered verified professionals
    REGISTERED_WORKERS_REGISTRY: List[Dict[str, Any]] = []

    @classmethod
    def register_worker(cls, worker_data: Dict[str, Any]) -> Dict[str, Any]:
        """Registers a real professional worker into the matching engine."""
        worker_id = worker_data.get("id") or worker_data.get("uid") or f"w_{len(cls.REGISTERED_WORKERS_REGISTRY) + 1}"
        
        category = worker_data.get("category", "General")
        primary_category_id = worker_data.get("primary_category_id") or worker_data.get("primaryCategoryId") or category.lower()
        
        category_ids = worker_data.get("category_ids") or worker_data.get("categoryIds") or []
        if not category_ids:
            category_ids = [primary_category_id]
        
        photo_url = worker_data.get("profile_photo_url") or worker_data.get("profilePhotoUrl") or worker_data.get("photoUrl") or worker_data.get("avatar_url") or ""
        if "unsplash.com" in photo_url or "placeholder" in photo_url:
            photo_url = ""

        worker_entry = {
            "id": worker_id,
            "uid": worker_id,
            "name": worker_data.get("name") or worker_data.get("fullName") or "Professional",
            "title": worker_data.get("title", f"{category} Specialist"),
            "category": category,
            "primary_category_id": primary_category_id,
            "category_ids": category_ids,
            "avatar_url": photo_url,
            "profile_photo_url": photo_url,
            "profile_photo_path": worker_data.get("profile_photo_path") or worker_data.get("profilePhotoPath") or "",
            "rating": float(worker_data.get("rating", 5.0)),
            "trust_score": int(worker_data.get("trust_score", 100)),
            "hourly_rate": float(worker_data.get("hourly_rate", 250.0)),
            "is_verified": bool(worker_data.get("is_verified", True)),
            "verification_status": worker_data.get("verification_status", "verified"),
            "skills": worker_data.get("skills", category_ids),
            "bio": worker_data.get("bio", ""),
            "completed_jobs": int(worker_data.get("completed_jobs", 0)),
            "lat": float(worker_data.get("lat", 12.9352)),
            "lng": float(worker_data.get("lng", 77.6245)),
            "response_rate": float(worker_data.get("response_rate", 1.0)),
        }
        for idx, existing in enumerate(cls.REGISTERED_WORKERS_REGISTRY):
            if existing.get("id") == worker_id:
                cls.REGISTERED_WORKERS_REGISTRY[idx] = worker_entry
                return worker_entry
        cls.REGISTERED_WORKERS_REGISTRY.append(worker_entry)
        return worker_entry

    @classmethod
    def get_all_workers(cls) -> List[Dict[str, Any]]:
        return list(cls.REGISTERED_WORKERS_REGISTRY)

    @classmethod
    def clear_workers(cls) -> None:
        cls.REGISTERED_WORKERS_REGISTRY.clear()

    @staticmethod
    def calculate_distance_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
        # Haversine formula for distance calculation
        r = 6371.0
        d_lat = math.radians(lat2 - lat1)
        d_lon = math.radians(lon2 - lon1)
        a = (math.sin(d_lat / 2) ** 2 +
             math.cos(math.radians(lat1)) * math.cos(math.radians(lat2)) * math.sin(d_lon / 2) ** 2)
        c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))
        return round(r * c, 2)

    @classmethod
    def find_best_matches(
        cls,
        category: str,
        category_id: Optional[str] = None,
        cust_lat: float = 12.9352,
        cust_lng: float = 77.6245,
        required_skills: Optional[List[str]] = None,
        worker_pool: Optional[List[Dict[str, Any]]] = None,
    ) -> List[Dict[str, Any]]:
        matches = []
        required_skills = required_skills or []
        pool = worker_pool if worker_pool is not None else cls.REGISTERED_WORKERS_REGISTRY

        target_cat = category.strip().lower()
        target_cat_id = (category_id or target_cat).strip().lower()

        # Deduplication tracking by worker ID
        seen_worker_ids = set()

        for worker in pool:
            w_id = worker.get("id") or worker.get("uid")
            if not w_id or w_id in seen_worker_ids:
                continue

            w_cat = worker.get("category", "").lower()
            w_title = worker.get("title", "").lower()
            w_cat_ids = [str(c).lower() for c in worker.get("category_ids", [])]
            w_primary_id = str(worker.get("primary_category_id", "")).lower()

            # Category filter (check canonical category_ids, primary_category_id, and category name)
            if target_cat and target_cat not in ["all", "general"]:
                matches_cat = (
                    target_cat_id in w_cat_ids or
                    target_cat_id == w_primary_id or
                    target_cat in w_cat or
                    w_cat in target_cat or
                    target_cat in w_title
                )
                if not matches_cat:
                    continue

            seen_worker_ids.add(w_id)

            w_lat = float(worker.get("lat", cust_lat))
            w_lng = float(worker.get("lng", cust_lng))
            dist = cls.calculate_distance_km(cust_lat, cust_lng, w_lat, w_lng)

            # 1. Skill Score (35%)
            w_skills = worker.get("skills", [])
            if not required_skills:
                skill_score = 0.90
            else:
                matched_count = sum(1 for s in required_skills if any(ws.lower() in s.lower() for ws in w_skills))
                skill_score = max(0.5, matched_count / max(len(required_skills), 1))

            # 2. Distance Score (25%) - Decay over 10km radius
            distance_score = max(0.2, 1.0 - (dist / 10.0))

            # 3. Rating Score (20%) - Scaled to 0.0 - 1.0
            rating_score = float(worker.get("rating", 5.0)) / 5.0

            # 4. Trust Score (10%)
            trust_score = float(worker.get("trust_score", 100)) / 100.0

            # 5. Response Score (10%)
            response_score = float(worker.get("response_rate", 1.0))

            # Weighted Formula
            total_match_score = (
                (skill_score * 0.35) +
                (distance_score * 0.25) +
                (rating_score * 0.20) +
                (trust_score * 0.10) +
                (response_score * 0.10)
            )

            match_pct = int(min(99, max(60, total_match_score * 100)))

            match_item = dict(worker)
            match_item["match_score_percent"] = match_pct
            match_item["distance_km"] = dist
            matches.append(match_item)

        # Sort descending by match_score_percent
        matches.sort(key=lambda x: x["match_score_percent"], reverse=True)
        return matches

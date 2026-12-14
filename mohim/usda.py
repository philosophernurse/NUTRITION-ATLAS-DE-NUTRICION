"""Server-side USDA client: secrets never exposed to browser; raw payload kept intact."""
import hashlib
import json
import logging
from decimal import Decimal, InvalidOperation
import httpx

logging.getLogger("httpx").setLevel(logging.WARNING)
logging.getLogger("httpcore").setLevel(logging.WARNING)
USDA_URL = "https://api.nal.usda.gov/fdc/v1"
ALLOWED_DATA_TYPES = {"Foundation", "SR Legacy", "Survey (FNDDS)", "Branded", "Experimental"}


class UpstreamError(Exception):
    def __init__(self, code: int, message: str):
        self.code = code
        super().__init__(message)


class USDAClient:
    def __init__(self, key: str, transport=None):
        clean_key = key.strip() if isinstance(key, str) else ""
        if not clean_key:
            raise UpstreamError(503, "USDA API key is not configured")
        self.key = clean_key
        self.client = httpx.Client(base_url=USDA_URL, timeout=12.0, follow_redirects=False, transport=transport)
        self.last_remaining = None

    def _request(self, method, endpoint, **kwargs):
        kwargs.setdefault("params", {})["api_key"] = self.key
        try:
            r = self.client.request(method, endpoint, **kwargs)
        except (httpx.TimeoutException, httpx.TransportError):
            raise UpstreamError(503, "USDA FoodData Central is temporarily unavailable")
        try:
            self.last_remaining = int(r.headers.get("X-RateLimit-Remaining", ""))
        except ValueError:
            self.last_remaining = None
        if r.status_code in (401, 403):
            raise UpstreamError(503, "USDA rejected its configured API key. Replace it in Vercel Production and redeploy.")
        if r.status_code == 429:
            raise UpstreamError(429, "USDA request limit reached; retry later")
        if r.status_code >= 400:
            raise UpstreamError(502 if r.status_code >= 500 else 404 if r.status_code == 404 else 502, "USDA lookup failed")
        try:
            return r.json()
        except ValueError:
            raise UpstreamError(502, "Invalid USDA response")

    def search(self, query: str, page_size: int = 15):
        return self._request("POST", "/foods/search", json={"query": query, "pageSize": page_size, "pageNumber": 1})

    def details(self, fdc_id: int):
        return self._request("GET", f"/food/{fdc_id}")


def stable_digest(record: dict) -> str:
    return hashlib.sha256(json.dumps(record, sort_keys=True, ensure_ascii=False, separators=(",", ":")).encode()).hexdigest()


def normalize_detail(raw: dict, expected_id: int):
    """Only numeric nutrient amounts with explicit nutrient ID/unit; missing stays missing."""
    if not isinstance(raw, dict) or raw.get("fdcId") != expected_id:
        raise ValueError("USDA FDC ID mismatch")
    if raw.get("dataType") not in ALLOWED_DATA_TYPES:
        raise ValueError("Unrecognized USDA data type; review required before import")
    description = raw.get("description", "")
    if not isinstance(description, str) or not description or len(description) > 2000:
        raise ValueError("Invalid food description")
    items = {}
    for record in raw.get("foodNutrients", []):
        nutrient = record.get("nutrient") or {}
        nutrient_id = nutrient.get("id")
        amount = record.get("amount")
        name, unit = nutrient.get("name"), nutrient.get("unitName")
        if not isinstance(nutrient_id, int) or not isinstance(name, str) or not isinstance(unit, str):
            continue
        if amount is None:
            continue
        try:
            value = Decimal(str(amount))
        except (InvalidOperation, ValueError):
            continue
        if not value.is_finite() or value < 0 or value > 100000000:
            continue
        # Duplicates can occur in source payload: ambiguous values are discarded, not silently overwritten.
        if nutrient_id in items and items[nutrient_id] != (name, unit, value):
            items[nutrient_id] = None
        elif nutrient_id not in items:
            items[nutrient_id] = (name[:240], unit[:32], value)
    values = [(k, *v) for k, v in sorted(items.items()) if v is not None]
    return {"fdc_id": expected_id, "description": description, "data_type": raw["dataType"],
            "publication_date": str(raw.get("publicationDate") or "")[:32] or None,
            "payload_sha256": stable_digest(raw), "nutrients": values}
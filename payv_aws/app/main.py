import os       # read the API key from the environment
import secrets  # to compare keys safely
from fastapi import Depends, FastAPI, Header, HTTPException 
from pydantic import BaseModel, Field

app = FastAPI(title="PayV transaction-risk API", version="2.0.0")

# key is given to the container at start; without it, the app won't start
API_KEY = os.environ["API_KEY"]



class Transaction(BaseModel):
    amount: float = Field(gt=0, description="Payment amount in rupees")
    avg_amount_90d: float = Field(gt=0, description="Customer's average payment over the last 90 days")
    is_new_device: bool
    distance_km: float = Field(ge=0, description="Distance between customer and merchant")
    hour_of_day: int = Field(ge=0, le=23)
    failed_attempts: int = Field(ge=0, description="Failed payments in the last 24 hours")
    account_age_days: int = Field(default=365, ge=0, description="Days since the account was opened")

# (code, weight, condition) — thresholds match pipeline/reason_codes.py
RULES = [
    ("R01_NEW_DEVICE",       0.25, lambda t: t.is_new_device),
    ("R02_GEO_MISMATCH",     0.20, lambda t: t.distance_km > 500),
    ("R03_ODD_HOUR",         0.10, lambda t: t.hour_of_day < 5),
    ("R04_FAILED_ATTEMPTS",  0.20, lambda t: t.failed_attempts >= 3),
    ("R05_AMOUNT_SPIKE",     0.30, lambda t: t.amount / t.avg_amount_90d >= 5),
    ("R06_NEW_ACCOUNT",      0.15, lambda t: t.account_age_days < 30),
]

# thresholds from data/rules_config.json
def risk_level(score: float) -> str:
    if score >= 0.85:
        return "block"
    if score >= 0.6:
        return "review"
    if score >= 0.3:
        return "medium"
    return "low"
 
# The two endpoints
@app.get("/health")
def health():
    return {"status": "ok", "version": "2.0.0"}

# runs before /score: no key or a wrong key gives 401
def require_api_key(x_api_key: str | None = Header(default=None)):
    if x_api_key is None or not secrets.compare_digest(x_api_key.encode(), API_KEY.encode()):
        raise HTTPException(status_code=401, detail="Missing or invalid API key")

@app.post("/score", dependencies=[Depends(require_api_key)])
def score(txn: Transaction):
    fired = [(code, weight) for code, weight, rule in RULES if rule(txn)]
    total = min(round(float(sum(w for _, w in fired)), 2), 1.0)   # add the weights, cap at 1.0
    return {
        "risk_score": total,
        "risk_level": risk_level(total),
        "reason_codes": [code for code, _ in fired],
    }
# Score working: a new device (0.25), at 3 am(0.10), for 8x the usual amount (0.30) gives 0.65, which is review

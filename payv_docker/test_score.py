# It's testing not part of the image or the rebuild trigger
import requests

BASE_URL = "http://localhost:8080"        # same as the api_url output from Terraform

# Three test transactions: one clean, two risky
TRANSACTIONS = {
    "clean": {
        "amount": 1200, "avg_amount_90d": 1000, "is_new_device": False,
        "distance_km": 5, "hour_of_day": 14, "failed_attempts": 0, "account_age_days": 400,
    },
    "risky_1 (new device, night, big amount)": {
        "amount": 8000, "avg_amount_90d": 1000, "is_new_device": True,
        "distance_km": 5, "hour_of_day": 3, "failed_attempts": 0, "account_age_days": 400,
    },
    "risky_2 (far away, failures, new account)": {
        "amount": 1500, "avg_amount_90d": 1000, "is_new_device": False,
        "distance_km": 1200, "hour_of_day": 15, "failed_attempts": 4, "account_age_days": 10,
    },

}

print("health:", requests.get(f"{BASE_URL}/health").json())
print()

for name, txn in TRANSACTIONS.items():
    result = requests.post(f"{BASE_URL}/score", json=txn).json()
    codes = ", ".join(result["reason_codes"]) or "none"
    print(f"{name}")
    print(f"   risk_score   : {result['risk_score']}")
    print(f"   risk_level   : {result['risk_level']}")
    print(f"   reason_codes : {codes}")
    print()
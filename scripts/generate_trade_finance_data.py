"""
Trade Finance Data Generator for POC
Generates realistic data: Letters of Credit, Guarantees, Counterparties, Transactions
"""
import json
import random
import csv
import os
from datetime import datetime, timedelta
from pathlib import Path

random.seed(42)

# --- Reference Data ---
JURISDICTIONS = [
    {"code": "FR", "label": "France", "region": "EU_WEST", "regulatory": "ACPR / MiFID II"},
    {"code": "BE", "label": "Belgique", "region": "EU_WEST", "regulatory": "NBB / MiFID II"},
    {"code": "LU", "label": "Luxembourg", "region": "EU_WEST", "regulatory": "CSSF / MiFID II"},
    {"code": "DE", "label": "Allemagne", "region": "EU_CENTRAL", "regulatory": "BaFin / MiFID II"},
    {"code": "GB", "label": "Royaume-Uni", "region": "UK", "regulatory": "FCA"},
    {"code": "US", "label": "États-Unis", "region": "AMERICAS", "regulatory": "OCC / FinCEN"},
    {"code": "SG", "label": "Singapour", "region": "APAC", "regulatory": "MAS"},
    {"code": "HK", "label": "Hong Kong", "region": "APAC", "regulatory": "HKMA"},
]

CURRENCIES = ["EUR", "USD", "GBP", "CHF", "SGD", "HKD", "JPY"]
PRODUCT_TYPES = ["LETTER_OF_CREDIT", "STANDBY_LC", "BANK_GUARANTEE", "DOCUMENTARY_COLLECTION"]
LC_STATUSES = ["ISSUED", "ADVISED", "CONFIRMED", "AMENDED", "EXPIRED", "SETTLED", "CANCELLED"]
RISK_CATEGORIES = ["LOW", "MEDIUM", "HIGH", "SANCTIONED"]
INCOTERMS = ["FOB", "CIF", "EXW", "DDP", "FCA", "CFR", "DAP"]
COMMODITY_TYPES = ["CRUDE_OIL", "REFINED_METALS", "AGRICULTURAL", "ELECTRONICS", "MACHINERY", "TEXTILES", "CHEMICALS"]

BANK_NAMES = [
    "BNP Paribas", "Société Générale", "Deutsche Bank", "HSBC", "Barclays",
    "Citibank", "JPMorgan Chase", "Standard Chartered", "DBS Bank", "UBS"
]

COMPANY_NAMES = [
    "Airbus SE", "TotalEnergies", "Siemens AG", "Shell PLC", "Unilever NV",
    "Samsung Electronics", "Toyota Motor Corp", "Nestlé SA", "Rio Tinto",
    "Glencore International", "Cargill Inc", "Trafigura Group", "Vitol Group",
    "ArcelorMittal", "BASF SE", "Maersk", "CMA CGM", "Vale SA",
    "Anglo American", "BHP Group", "Schneider Electric", "Saint-Gobain",
    "Lafarge Holcim", "Danone", "Pernod Ricard"
]

def gen_id(prefix, n):
    return f"{prefix}-{str(n).zfill(8)}"

def random_date(start, end):
    delta = end - start
    rand_days = random.randint(0, delta.days)
    rand_seconds = random.randint(0, 86400)
    return start + timedelta(days=rand_days, seconds=rand_seconds)

def gen_counterparties(n=200):
    """Generate counterparty records (clients, banks, corporates)."""
    records = []
    for i in range(1, n + 1):
        jurisdiction = random.choice(JURISDICTIONS)
        is_bank = random.random() < 0.3
        records.append({
            "counterparty_id": gen_id("CPT", i),
            "counterparty_name": random.choice(BANK_NAMES) if is_bank else random.choice(COMPANY_NAMES),
            "counterparty_type": "BANK" if is_bank else "CORPORATE",
            "jurisdiction_code": jurisdiction["code"],
            "risk_category": random.choices(RISK_CATEGORIES, weights=[50, 30, 15, 5])[0],
            "lei_code": f"{''.join(random.choices('0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ', k=20))}",
            "is_active": random.random() < 0.92,
            "onboarding_date": random_date(datetime(2018, 1, 1), datetime(2025, 12, 31)).strftime("%Y-%m-%d"),
            "last_kyc_review": random_date(datetime(2024, 1, 1), datetime(2026, 3, 1)).strftime("%Y-%m-%d"),
            "_ingested_at": datetime.now().strftime("%Y-%m-%dT%H:%M:%S"),
        })
    return records

def gen_letters_of_credit(counterparties, n=500):
    """Generate Letter of Credit / Guarantee records."""
    records = []
    start = datetime(2024, 1, 1)
    end = datetime(2026, 3, 15)

    for i in range(1, n + 1):
        applicant = random.choice([c for c in counterparties if c["counterparty_type"] == "CORPORATE"])
        beneficiary = random.choice([c for c in counterparties if c["counterparty_id"] != applicant["counterparty_id"]])
        issuing_bank = random.choice([c for c in counterparties if c["counterparty_type"] == "BANK"])

        issue_date = random_date(start, end)
        expiry_date = issue_date + timedelta(days=random.randint(30, 365))
        currency = random.choice(CURRENCIES)
        amount = round(random.uniform(50000, 25000000), 2)

        records.append({
            "lc_id": gen_id("LC", i),
            "product_type": random.choice(PRODUCT_TYPES),
            "applicant_id": applicant["counterparty_id"],
            "beneficiary_id": beneficiary["counterparty_id"],
            "issuing_bank_id": issuing_bank["counterparty_id"],
            "currency": currency,
            "amount": amount,
            "status": random.choice(LC_STATUSES),
            "issue_date": issue_date.strftime("%Y-%m-%d"),
            "expiry_date": expiry_date.strftime("%Y-%m-%d"),
            "incoterm": random.choice(INCOTERMS),
            "commodity_type": random.choice(COMMODITY_TYPES),
            "jurisdiction_code": applicant["jurisdiction_code"],
            "is_transferable": random.random() < 0.15,
            "is_revolving": random.random() < 0.08,
            "amendment_count": random.choices([0, 1, 2, 3], weights=[60, 25, 10, 5])[0],
            "_ingested_at": datetime.now().strftime("%Y-%m-%dT%H:%M:%S"),
        })
    return records

def gen_transactions(letters_of_credit, n=2000):
    """Generate transactions linked to LCs (drawings, payments, fees)."""
    records = []
    tx_types = ["DRAWING", "PAYMENT", "FEE", "AMENDMENT_FEE", "COMMISSION", "REIMBURSEMENT"]

    for i in range(1, n + 1):
        lc = random.choice(letters_of_credit)
        issue_dt = datetime.strptime(lc["issue_date"], "%Y-%m-%d")
        tx_date = random_date(issue_dt, min(issue_dt + timedelta(days=300), datetime(2026, 3, 15)))
        tx_type = random.choice(tx_types)

        if tx_type in ("FEE", "AMENDMENT_FEE", "COMMISSION"):
            amount = round(lc["amount"] * random.uniform(0.001, 0.02), 2)
        elif tx_type == "DRAWING":
            amount = round(lc["amount"] * random.uniform(0.1, 1.0), 2)
        else:
            amount = round(lc["amount"] * random.uniform(0.05, 0.5), 2)

        records.append({
            "transaction_id": gen_id("TX", i),
            "lc_id": lc["lc_id"],
            "transaction_type": tx_type,
            "currency": lc["currency"],
            "amount": amount,
            "transaction_date": tx_date.strftime("%Y-%m-%d"),
            "value_date": (tx_date + timedelta(days=random.randint(0, 3))).strftime("%Y-%m-%d"),
            "jurisdiction_code": lc["jurisdiction_code"],
            "status": random.choices(["COMPLETED", "PENDING", "REJECTED", "CANCELLED"], weights=[70, 15, 10, 5])[0],
            "booking_entity": random.choice(["BNPP_PAR", "BNPP_LON", "BNPP_SGP", "BNPP_HKG", "BNPP_NYC"]),
            "_ingested_at": datetime.now().strftime("%Y-%m-%dT%H:%M:%S"),
        })
    return records

def gen_compliance_alerts(transactions, counterparties, n=150):
    """Generate AML/compliance screening alerts."""
    alert_types = ["SANCTIONS_HIT", "PEP_MATCH", "ADVERSE_MEDIA", "UNUSUAL_PATTERN", "HIGH_RISK_JURISDICTION", "THRESHOLD_BREACH"]
    alert_statuses = ["OPEN", "UNDER_REVIEW", "ESCALATED", "CLOSED_TRUE_POSITIVE", "CLOSED_FALSE_POSITIVE"]

    records = []
    for i in range(1, n + 1):
        tx = random.choice(transactions)
        cpt = random.choice(counterparties)
        alert_date = datetime.strptime(tx["transaction_date"], "%Y-%m-%d") + timedelta(hours=random.randint(1, 48))

        records.append({
            "alert_id": gen_id("ALT", i),
            "transaction_id": tx["transaction_id"],
            "counterparty_id": cpt["counterparty_id"],
            "alert_type": random.choice(alert_types),
            "alert_status": random.choices(alert_statuses, weights=[15, 20, 10, 25, 30])[0],
            "severity": random.choices(["LOW", "MEDIUM", "HIGH", "CRITICAL"], weights=[30, 35, 25, 10])[0],
            "alert_date": alert_date.strftime("%Y-%m-%dT%H:%M:%S"),
            "assigned_to": f"analyst_{random.randint(1, 15):03d}",
            "jurisdiction_code": tx["jurisdiction_code"],
            "resolution_date": (alert_date + timedelta(days=random.randint(1, 30))).strftime("%Y-%m-%d") if random.random() < 0.6 else None,
            "_ingested_at": datetime.now().strftime("%Y-%m-%dT%H:%M:%S"),
        })
    return records

def write_csv(records, filepath):
    """Write records to CSV."""
    if not records:
        return
    Path(filepath).parent.mkdir(parents=True, exist_ok=True)
    with open(filepath, "w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=records[0].keys())
        writer.writeheader()
        writer.writerows(records)
    print(f"  Written {len(records)} records to {filepath}")

def main():
    output_dir = os.environ.get("OUTPUT_DIR", "/tmp/trade-finance-data")
    print(f"Generating Trade Finance data in {output_dir}...")

    counterparties = gen_counterparties(200)
    write_csv(counterparties, f"{output_dir}/counterparties.csv")

    lcs = gen_letters_of_credit(counterparties, 500)
    write_csv(lcs, f"{output_dir}/letters_of_credit.csv")

    transactions = gen_transactions(lcs, 2000)
    write_csv(transactions, f"{output_dir}/transactions.csv")

    alerts = gen_compliance_alerts(transactions, counterparties, 150)
    write_csv(alerts, f"{output_dir}/compliance_alerts.csv")

    # Jurisdiction reference (for dbt seed)
    write_csv(JURISDICTIONS, f"{output_dir}/jurisdictions.csv")

    print(f"\nDone! Generated:")
    print(f"  - {len(counterparties)} counterparties")
    print(f"  - {len(lcs)} letters of credit / guarantees")
    print(f"  - {len(transactions)} transactions")
    print(f"  - {len(alerts)} compliance alerts")
    print(f"  - {len(JURISDICTIONS)} jurisdiction references")

if __name__ == "__main__":
    main()

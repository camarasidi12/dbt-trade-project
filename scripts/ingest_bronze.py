"""
Bronze Ingestion Script
Loads Trade Finance CSV data into Iceberg bronze tables via Trino.
Run after Trino is up and data has been generated.
"""
import csv
import os
import sys
from datetime import datetime

try:
    from trino.dbapi import connect
    from trino.auth import BasicAuthentication
except ImportError:
    print("Installing trino client...")
    os.system("pip install trino --quiet")
    from trino.dbapi import connect

TRINO_HOST = os.environ.get("TRINO_HOST", "localhost")
TRINO_PORT = int(os.environ.get("TRINO_PORT", "8080"))
TRINO_USER = os.environ.get("TRINO_USER", "dbt_runner")
DATA_DIR = os.environ.get("DATA_DIR", "/tmp/trade-finance-data")

def get_connection():
    return connect(
        host=TRINO_HOST,
        port=TRINO_PORT,
        user=TRINO_USER,
        catalog="iceberg",
        schema="bronze",
    )

def execute(conn, sql, desc=""):
    if desc:
        print(f"  {desc}...")
    cur = conn.cursor()
    cur.execute(sql)
    try:
        return cur.fetchall()
    except:
        return []

def create_schemas(conn):
    print("\n[1/5] Creating schemas...")
    for schema, location in [("bronze", "bronze"), ("silver", "silver"), ("gold", "gold")]:
        execute(conn,
            f"CREATE SCHEMA IF NOT EXISTS iceberg.{schema} WITH (location = 's3://warehouse/{location}/')",
            f"Schema iceberg.{schema}")

def create_bronze_tables(conn):
    print("\n[2/5] Creating bronze tables...")

    execute(conn, """
        CREATE TABLE IF NOT EXISTS iceberg.bronze.counterparties (
            counterparty_id VARCHAR,
            counterparty_name VARCHAR,
            counterparty_type VARCHAR,
            jurisdiction_code VARCHAR,
            risk_category VARCHAR,
            lei_code VARCHAR,
            is_active BOOLEAN,
            onboarding_date DATE,
            last_kyc_review DATE,
            _ingested_at TIMESTAMP(6)
        ) WITH (
            format = 'PARQUET',
            partitioning = ARRAY['jurisdiction_code']
        )
    """, "Table bronze.counterparties")

    execute(conn, """
        CREATE TABLE IF NOT EXISTS iceberg.bronze.letters_of_credit (
            lc_id VARCHAR,
            product_type VARCHAR,
            applicant_id VARCHAR,
            beneficiary_id VARCHAR,
            issuing_bank_id VARCHAR,
            currency VARCHAR,
            amount DOUBLE,
            status VARCHAR,
            issue_date DATE,
            expiry_date DATE,
            incoterm VARCHAR,
            commodity_type VARCHAR,
            jurisdiction_code VARCHAR,
            is_transferable BOOLEAN,
            is_revolving BOOLEAN,
            amendment_count INTEGER,
            _ingested_at TIMESTAMP(6)
        ) WITH (
            format = 'PARQUET',
            partitioning = ARRAY['jurisdiction_code', 'month(issue_date)']
        )
    """, "Table bronze.letters_of_credit")

    execute(conn, """
        CREATE TABLE IF NOT EXISTS iceberg.bronze.transactions (
            transaction_id VARCHAR,
            lc_id VARCHAR,
            transaction_type VARCHAR,
            currency VARCHAR,
            amount DOUBLE,
            transaction_date DATE,
            value_date DATE,
            jurisdiction_code VARCHAR,
            status VARCHAR,
            booking_entity VARCHAR,
            _ingested_at TIMESTAMP(6)
        ) WITH (
            format = 'PARQUET',
            partitioning = ARRAY['jurisdiction_code', 'month(transaction_date)']
        )
    """, "Table bronze.transactions")

    execute(conn, """
        CREATE TABLE IF NOT EXISTS iceberg.bronze.compliance_alerts (
            alert_id VARCHAR,
            transaction_id VARCHAR,
            counterparty_id VARCHAR,
            alert_type VARCHAR,
            alert_status VARCHAR,
            severity VARCHAR,
            alert_date TIMESTAMP(6),
            assigned_to VARCHAR,
            jurisdiction_code VARCHAR,
            resolution_date DATE,
            _ingested_at TIMESTAMP(6)
        ) WITH (
            format = 'PARQUET',
            partitioning = ARRAY['jurisdiction_code']
        )
    """, "Table bronze.compliance_alerts")

def load_csv_to_bronze(conn, table_name, csv_file, type_map):
    """Load a CSV file into a bronze table via INSERT statements."""
    filepath = os.path.join(DATA_DIR, csv_file)
    if not os.path.exists(filepath):
        print(f"  SKIP {csv_file} (file not found)")
        return 0

    with open(filepath, "r", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        rows = list(reader)

    if not rows:
        return 0

    # Batch insert (chunks of 50)
    columns = list(rows[0].keys())
    col_list = ", ".join(columns)
    inserted = 0

    for chunk_start in range(0, len(rows), 50):
        chunk = rows[chunk_start:chunk_start + 50]
        values_list = []

        for row in chunk:
            vals = []
            for col in columns:
                v = row[col]
                t = type_map.get(col, "VARCHAR")

                if v is None or v == "" or v == "None":
                    vals.append("NULL")
                elif t == "BOOLEAN":
                    vals.append("TRUE" if v.lower() in ("true", "1") else "FALSE")
                elif t in ("DOUBLE", "INTEGER"):
                    vals.append(str(v))
                elif t == "DATE":
                    vals.append(f"DATE '{v}'")
                elif t == "TIMESTAMP":
                    # Trino TIMESTAMP literals use a space between date and time, not ISO 'T'
                    ts = str(v).replace("T", " ", 1)
                    vals.append(f"TIMESTAMP '{ts}'")
                else:
                    vals.append(f"'{v.replace(chr(39), chr(39)+chr(39))}'")
            values_list.append(f"({', '.join(vals)})")

        sql = f"INSERT INTO iceberg.bronze.{table_name} ({col_list}) VALUES {', '.join(values_list)}"
        execute(conn, sql)
        inserted += len(chunk)

    return inserted

def ingest_data(conn):
    print("\n[3/5] Ingesting data into bronze tables...")

    count = load_csv_to_bronze(conn, "counterparties", "counterparties.csv", {
        "is_active": "BOOLEAN",
        "onboarding_date": "DATE",
        "last_kyc_review": "DATE",
        "_ingested_at": "TIMESTAMP",
    })
    print(f"  counterparties: {count} rows")

    count = load_csv_to_bronze(conn, "letters_of_credit", "letters_of_credit.csv", {
        "amount": "DOUBLE",
        "issue_date": "DATE",
        "expiry_date": "DATE",
        "is_transferable": "BOOLEAN",
        "is_revolving": "BOOLEAN",
        "amendment_count": "INTEGER",
        "_ingested_at": "TIMESTAMP",
    })
    print(f"  letters_of_credit: {count} rows")

    count = load_csv_to_bronze(conn, "transactions", "transactions.csv", {
        "amount": "DOUBLE",
        "transaction_date": "DATE",
        "value_date": "DATE",
        "_ingested_at": "TIMESTAMP",
    })
    print(f"  transactions: {count} rows")

    count = load_csv_to_bronze(conn, "compliance_alerts", "compliance_alerts.csv", {
        "alert_date": "TIMESTAMP",
        "resolution_date": "DATE",
        "_ingested_at": "TIMESTAMP",
    })
    print(f"  compliance_alerts: {count} rows")

def verify_data(conn):
    print("\n[4/5] Verifying bronze data...")
    for table in ["counterparties", "letters_of_credit", "transactions", "compliance_alerts"]:
        result = execute(conn, f"SELECT COUNT(*) FROM iceberg.bronze.{table}")
        print(f"  iceberg.bronze.{table}: {result[0][0]} rows")

def show_sample(conn):
    print("\n[5/5] Sample queries...")
    result = execute(conn, """
        SELECT jurisdiction_code, COUNT(*) as cnt, ROUND(SUM(amount), 2) as total
        FROM iceberg.bronze.transactions
        GROUP BY jurisdiction_code
        ORDER BY total DESC
        LIMIT 5
    """)
    print("  Top jurisdictions by transaction volume:")
    for row in result:
        print(f"    {row[0]}: {row[1]} transactions, {row[2]:,.2f} total")

def main():
    print("=" * 60)
    print("  Trade Finance Bronze Ingestion")
    print(f"  Trino: {TRINO_HOST}:{TRINO_PORT}")
    print(f"  Data:  {DATA_DIR}")
    print("=" * 60)

    conn = get_connection()

    create_schemas(conn)
    create_bronze_tables(conn)
    ingest_data(conn)
    verify_data(conn)
    show_sample(conn)

    print("\nBronze ingestion complete!")

if __name__ == "__main__":
    main()

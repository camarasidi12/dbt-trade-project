# Modern Data Stack POC — Trade Finance Platform

## Overview

POC end-to-end d'une plateforme data open-source sur Kubernetes, simulant un cas Trade Finance bancaire (type BNP Paribas CIB). Migration d'un stack legacy Oracle + Power BI vers un lakehouse cloud-native.

## Architecture

```
Sources (CSV/CDC)
    ↓
MinIO (S3-compatible object storage)
    ↓
Apache Iceberg (table format + REST Catalog)
    ↓
Trino (SQL engine, coordinator + 2 workers)
    ↓
dbt (transformation bronze → silver → gold + MetricFlow)
    ↓
├── Metabase (self-service BI dashboards)
├── Grafana + Prometheus (observabilité)
└── dbt docs (catalogue + lineage)
```

## Stack technique

| Composant | Technologie | Rôle |
|-----------|------------|------|
| Storage | MinIO | Object store S3-compatible |
| Table format | Apache Iceberg | ACID, time-travel, schema evolution |
| Catalog | Iceberg REST Catalog + PostgreSQL | Registre centralisé des tables |
| SQL Engine | Trino 435 | Requêtes fédérées, self-service |
| Transformation | dbt-trino + MetricFlow | Pipelines ELT, tests, lineage |
| BI | Metabase | Dashboards self-service |
| Monitoring | Prometheus + Grafana | Métriques Trino, alerting |

## Données Trade Finance

| Table | Volume | Description |
|-------|--------|-------------|
| counterparties | 200 | Banques et corporates avec KYC |
| letters_of_credit | 500 | LC, garanties, standby LC |
| transactions | 2,000 | Drawings, payments, fees |
| compliance_alerts | 150 | Alertes AML/sanctions |
| jurisdiction_mapping | 8 | Référentiel juridictions (seed) |

## Architecture Medallion

### Bronze (raw)
- Données brutes ingérées depuis les sources
- Partitionnées par `jurisdiction_code` et `month(date)`
- Format Parquet sur Iceberg

### Silver (cleaned + enriched)
- Dédupliquées, nettoyées, typées
- Enrichies avec jurisdiction tags (row-level security)
- Jointures cross-tables (transactions ↔ LC ↔ counterparties)
- Tests de qualité dbt (unique, not_null, relationships, custom)

### Gold (business-ready)
- `fct_daily_transactions` — métriques quotidiennes par juridiction (incremental)
- `dim_counterparties` — dimension avec exposition et statut KYC
- `fct_compliance_summary` — alertes avec taux de faux positifs

## Prérequis

- Cluster Kubernetes (1 control-plane + 3 workers minimum)
- `kubectl` configuré
- Python 3.9+
- `pip install dbt-trino trino`

## Déploiement

```bash
# Rendre le script exécutable
chmod +x deploy.sh

# Déployer tout
./deploy.sh
```

Le script déploie dans l'ordre :
1. Namespace `data-platform`
2. MinIO + buckets
3. PostgreSQL + Iceberg REST Catalog
4. Trino coordinator + 2 workers
5. Génération des données Trade Finance
6. Ingestion bronze
7. dbt seed + run + test + docs
8. Metabase
9. Prometheus + Grafana

## Accès aux services

| Service | URL | Credentials |
|---------|-----|-------------|
| MinIO Console | `kubectl port-forward svc/minio 9001:9001 -n data-platform` | minioadmin / minioadmin123 |
| Trino UI | `kubectl port-forward svc/trino-coordinator 8080:8080 -n data-platform` | — |
| Metabase | `http://<node-ip>:30300` | Setup on first access |
| Grafana | `http://<node-ip>:30301` | admin / admin123 |
| dbt docs | `cd dbt/trade_finance && dbt docs serve` | — |

## Requêtes de test

```sql
-- Connecter au CLI Trino
kubectl exec -it deploy/trino-coordinator -n data-platform -- trino

-- Bronze: vérifier l'ingestion
SELECT COUNT(*) FROM iceberg.bronze.transactions;

-- Silver: transactions enrichies avec jurisdiction tags
SELECT jurisdiction_code, jurisdiction_group, COUNT(*)
FROM iceberg.silver.int_transactions_enriched
GROUP BY 1, 2 ORDER BY 3 DESC;

-- Gold: métriques quotidiennes
SELECT transaction_date, jurisdiction_code, transaction_count, total_amount
FROM iceberg.gold.fct_daily_transactions
ORDER BY transaction_date DESC LIMIT 10;

-- Gold: counterparties à haut risque
SELECT counterparty_name, risk_category, total_exposure, kyc_status
FROM iceberg.gold.dim_counterparties
WHERE risk_category IN ('HIGH', 'SANCTIONED')
ORDER BY total_exposure DESC;

-- Gold: taux de faux positifs par juridiction
SELECT jurisdiction_code, alert_type, alert_count, false_positive_rate_pct
FROM iceberg.gold.fct_compliance_summary
ORDER BY alert_count DESC;

-- Time-travel: état de la table il y a 1 heure
SELECT COUNT(*) FROM iceberg.bronze.transactions
FOR SYSTEM_TIME AS OF TIMESTAMP '2026-03-29T08:00:00';

-- Iceberg metadata: voir les snapshots
SELECT * FROM iceberg.bronze."transactions$snapshots" ORDER BY committed_at DESC;
```

## Configuration Metabase

Après le premier accès à Metabase :
1. Ajouter une base de données de type "Starburst (Trino)"
2. Host: `trino-coordinator`, Port: `8080`
3. Database: `iceberg`, User: `metabase_user`
4. Créer des dashboards sur les tables `gold.*`

## Structure du projet

```
poc-modern-data-stack/
├── deploy.sh                          # Script de déploiement master
├── k8s/
│   ├── namespace.yaml
│   ├── minio/minio.yaml               # MinIO + init job
│   ├── iceberg-rest-catalog/catalog.yaml  # REST Catalog + PostgreSQL
│   ├── trino/trino.yaml               # Coordinator + Workers + Resource Groups
│   ├── metabase/metabase.yaml         # BI self-service
│   └── monitoring/monitoring.yaml     # Prometheus + Grafana
├── dbt/trade_finance/
│   ├── dbt_project.yml
│   ├── profiles.yml
│   ├── models/
│   │   ├── staging/                   # Bronze → Silver (views)
│   │   ├── intermediate/             # Silver enriched (tables)
│   │   └── marts/                    # Gold business (tables)
│   ├── tests/                        # Custom SQL tests
│   ├── seeds/                        # Reference data (CSV)
│   ├── snapshots/                    # SCD type 2 (CDC)
│   └── macros/                       # Reusable SQL (jurisdiction tags)
└── scripts/
    ├── generate_trade_finance_data.py  # Data generator
    └── ingest_bronze.py               # Bronze ingestion via Trino
```

## Features MVP couvertes

- [x] Catalogue & Lineage (dbt docs generate)
- [x] Ingestion Bronze (batch CSV → Iceberg)
- [x] Transformation Silver (dbt models + jurisdiction tags)
- [x] Self-service Query (Trino + Metabase, resource groups)
- [x] Change-Impact Detection (Iceberg schema evolution)
- [x] Versioning & Time-Travel (Iceberg snapshots, 30 days)
- [x] Observabilité (Prometheus + Grafana, query metrics)
- [x] Test-case preparation (dbt tests: unique, not_null, custom SQL)

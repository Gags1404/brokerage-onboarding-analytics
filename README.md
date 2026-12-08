[![dbt CI](https://github.com/Gags1404/brokerage-onboarding-analytics/actions/workflows/dbt_ci.yml/badge.svg?branch=main)](https://github.com/Gags1404/brokerage-onboarding-analytics/actions/workflows/dbt_ci.yml)

# Brokerage Client Onboarding Funnel & Cohort Retention Analytics

End-to-end product and onboarding analytics project modeling a multi-country European retail brokerage (`10,000` signups across `NL`, `DE`, `BE`, and `CZ`). Built with **dbt Core (DuckDB)**, **SQL (SQLite)**, **Power BI (DAX)**, and **Python** to diagnose onboarding drop-offs, KYC failure root causes, acquisition channel efficiency, and multi-month trader retention.

> **Disclaimer:** This portfolio project uses a simulated 10,000-user brokerage dataset generated via `scripts/generate_data.py` to model realistic FinTech onboarding, KYC verification, funding turnaround, and retention workflows.

---

## Dashboard Preview

### Page 1: Onboarding & Acquisition Funnel
![Onboarding & Acquisition Funnel](screenshots/page1_onboarding_funnel.png)

### Page 2: Cohort Retention & Client Value
![Cohort Retention & Client Value](screenshots/page2_cohort_retention.png)

---

## Executive Summary & Key Findings

Across **10,000 signups**, **3,221 users** funded their accounts (**32.2%** Signup-to-Fund rate, **€5.61M** total deposits, **€1,740.27** average first deposit), with **27.5%** completing a first trade, an overall **75.7%** KYC pass rate, and an average **7.1 days** from signup to funding.

### 1. Mobile Web KYC Capture Is the #1 Technical Bottleneck
* Out of **1,715 total KYC failures**, **Mobile Web** accounts for **735 failures (42.9%)**, despite representing only a quarter of signups.
* The drop-off is concentrated in hardware-dependent capture errors: **`document_blur` (353 failures — 50.8% of all blur rejections)** and **`camera_timeout` (270 failures — 67.0% of all camera timeouts)**.
* **Recommendation:** Prompt Mobile Web users to hand off identity verification to the native Mobile App via QR/deep-link, or upgrade the browser capture widget with pre-submission blur detection.

### 2. Paid Social Converts at Less Than Half the Rate of Referral & Organic
* **Paid Social** converts at **19.3%** (`588` funded users), compared to **41.4%** for **Referral** (`616`), **39.1%** for **Organic Search** (`1,167`), and **34.2%** for **Paid Search** (`850`).
* Although Paid Social's average first deposit (**€1,775**) is comparable to other channels (**€1,705–€1,765**), the steep pre-funding drop-off inflates customer acquisition cost per funded account.
* **Recommendation:** Reallocate incremental acquisition spend from broad Paid Social campaigns toward Referral incentives and high-intent Search while tightening Paid Social audience targeting.

### 3. Germany (DE) Has a ~2-Day Funding Turnaround Penalty
* **Germany** (`3,026` signups) leads all markets in Signup-to-Fund conversion (**33.5%**), yet averages **8.5 days to fund** versus **6.2–6.8 days** in **CZ (`6.2`)**, **NL (`6.5`)**, and **BE (`6.8`)** due to slower KYC approval turnaround.
* **Recommendation:** Audit the German KYC verification queue (e.g., VideoIdent / local document review SLAs) to reduce activation friction in the second-largest market.

### 4. Post-Funding Trader Retention Stabilizes Around 34%–37% by Month 5
* Across the January–June cohorts, active trader retention moves from **69.7%–77.9%** in Month 1 to **44.3%–48.4%** in Month 3 and **34.2%–36.5%** by Month 5 (January–April completed cohorts).
* *Analytical note:* Month 0 activity for January–June cohorts (`49.9%–61.1%`) reads lower than Month 1 due to a calendar-month boundary effect—clients who fund their account in the final days of a month often place their first trade early in the following month (Month 1). The partial July row (`78.5%` in Month 0) reflects late-June signups whose first deposit cleared in early July.

---

## Analytics Engineering Layer (dbt Core + DuckDB)

The SQL transformation layer is engineered as a modular **dbt Core** project (`brokerage_dbt/`) reading directly from the raw SQLite database via DuckDB's read-only `sqlite` extension, validated automatically on every push via **GitHub Actions CI**.

![dbt Lineage Graph](screenshots/dbt_lineage_dag.png)

### Modeling Architecture & Materialization Choices
* **Staging (`view`):** 1:1 raw ingestion (`stg_users`, `stg_onboarding_events`, `stg_transactions`) enforcing explicit data types, `snake_case` naming, and string normalization with zero joins or aggregations.
* **Intermediate (`view`):** `int_user_onboarding_funnel` isolates complex event pivoting, first-failure attribution (`ROW_NUMBER()`), and stage-duration math.
* **Marts (`table` & `incremental`):**
  * `dim_users` & `fct_onboarding_funnel`: BI-ready star-schema tables backing conversion, KYC recovery, and funding-delay reporting.
  * `fct_transactions`: **Incremental model** (`delete+insert` on `transaction_id`) with a **3-day lookback window** to handle late-arriving settlements without full table rebuilds and `on_schema_change='fail'` for contract safety.
  * `mart_cohort_retention` & `mart_channel_device_kpi`: Pre-aggregated summary tables for Power BI.

### Automated Data Quality (24 Passing Tests · 33 Total Build Nodes)
* **20 Schema & Package Tests:** Primary-key uniqueness, non-null guarantees, foreign-key `relationships`, `accepted_values`, and composite grain uniqueness via `dbt_utils`.
* **3 Singular Business-Rule Assertions:** Enforces strictly positive EUR amounts, zero deposits without prior KYC approval, and retention rates bounded in `[0, 1]`.
* **1 dbt Unit Test:** Mocked multi-attempt KYC failure and recovery edge case verifying `first_kyc_failure_reason`, failure counts, and duration calculations deterministically.

---

## Performance Snapshot by Country

| Country | Total Signups | KYC Pass Rate | Signup-to-Fund % | Avg Days to Fund |
| :--- | :---: | :---: | :---: | :---: |
| **NL** | 3,996 | 76.9% | 32.4% | 6.5 |
| **DE** | 3,026 | 75.7% | 33.5% | 8.5 |
| **BE** | 1,808 | 74.2% | 30.6% | 6.8 |
| **CZ** | 1,170 | 74.1% | 30.5% | 6.2 |

---

## Tech Stack & Methodology

* **SQL (`sql/analysis_queries.sql`):**
  * Funnel stage conversion using CTEs and window functions (`LAG`, `FIRST_VALUE`).
  * User milestone pivoting and funding-lag computation (`julianday`) grouped by device and country.
  * Monthly funded-trader cohort retention indexing across Months 0–5.
* **Power BI (`powerbi/brokerage_dashboard.pbix`):**
  * Star-schema data model linking `users` (`1:*`) to `onboarding_events` and `transactions`, paired with the SQL-derived `cohort_retention` table.
  * Dedicated `_Measures` table with custom DAX calculations (`KYC Pass Rate`, `Signup-to-Fund %`, `Total Deposits EUR`, `Avg First Deposit EUR`, `Retention %`) and a calculated `Days to Fund` column.
  * Interactive cross-filtering slicers (`Country`, `Acquisition Channel`, `Device Type`) and conditional-formatting retention heatmap.
* **Python (`scripts/`):**
  * `generate_data.py` — Reproducible synthetic dataset generator (`numpy`, `pandas`, `sqlite3`).
  * `run_queries.py` — Automated query runner that executes `sql/analysis_queries.sql` and exports `cohort_retention.csv` for Power BI.

---

## Repository Structure

```text
brokerage-onboarding-analytics/
├── .github/
│   └── workflows/
│       └── dbt_ci.yml
├── brokerage_dbt/
│   ├── models/
│   │   ├── staging/
│   │   │   ├── _sources.yml
│   │   │   ├── stg_users.sql
│   │   │   ├── stg_onboarding_events.sql
│   │   │   └── stg_transactions.sql
│   │   ├── intermediate/
│   │   │   ├── _intermediate.yml
│   │   │   └── int_user_onboarding_funnel.sql
│   │   └── marts/
│   │       ├── _marts.yml
│   │       ├── dim_users.sql
│   │       ├── fct_onboarding_funnel.sql
│   │       ├── fct_transactions.sql
│   │       ├── mart_cohort_retention.sql
│   │       └── mart_channel_device_kpi.sql
│   ├── tests/
│   │   ├── assert_deposited_users_passed_kyc.sql
│   │   ├── assert_positive_transaction_amounts.sql
│   │   └── assert_retention_rate_bounds.sql
│   ├── dbt_project.yml
│   ├── packages.yml
│   └── profiles.yml
├── data/
│   ├── users.csv
│   ├── onboarding_events.csv
│   ├── transactions.csv
│   └── cohort_retention.csv
├── powerbi/
│   └── brokerage_dashboard.pbix
├── screenshots/
│   ├── page1_onboarding_funnel.png
│   ├── page2_cohort_retention.png
│   └── dbt_lineage_dag.png
├── scripts/
│   ├── generate_data.py
│   └── run_queries.py
├── sql/
│   └── analysis_queries.sql
├── .gitignore
└── README.md
```

---

## How to Reproduce

1. **Generate the dataset and SQLite database:**
   ```bash
   python scripts/generate_data.py
   ```
2. **Run the SQL analysis queries and export the cohort table:**
   ```bash
   python scripts/run_queries.py
   ```
3. **Explore the interactive dashboard:**
   Open `powerbi/brokerage_dashboard.pbix` in Power BI Desktop and update the CSV folder path in Power Query if prompted.
4. **Run the dbt Core transformation and test suite:**
   ```bash
   cd brokerage_dbt
   dbt deps --profiles-dir .
   dbt build --profiles-dir .
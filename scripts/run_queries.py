from pathlib import Path
import sqlite3
import pandas as pd

# Resolves to "C:\Users\ASUS\Downloads\LYNX project" automatically
BASE_DIR = Path(__file__).resolve().parent.parent
SQL_PATH = BASE_DIR / "sql" / "analysis_queries.sql"
DB_PATH = BASE_DIR / "data" / "brokerage_analytics.db"
OUT_CSV = BASE_DIR / "data" / "cohort_retention.csv"

raw_sql = SQL_PATH.read_text(encoding="utf-8")
queries = [q.strip() for q in raw_sql.split(";") if q.strip()]

with sqlite3.connect(DB_PATH) as conn:
    for i, query in enumerate(queries, start=1):
        df = pd.read_sql_query(query, conn)
        print(f"\n--- Query {i} Results ---")
        print(df.to_string(index=False))
        if i == 3:
            df.to_csv(OUT_CSV, index=False)
            print(f"\nSaved {OUT_CSV}")
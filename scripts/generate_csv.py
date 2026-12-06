import sqlite3
import numpy as np
import pandas as pd

rng = np.random.default_rng(42)
N_USERS = 10000
START_DATE = pd.Timestamp("2026-01-01")
END_DATE = pd.Timestamp("2026-06-30")

countries = ["NL", "DE", "BE", "CZ"]
country_probs = [0.40, 0.30, 0.18, 0.12]

channels = ["Organic Search", "Paid Search", "Paid Social", "Referral"]
channel_probs = [0.30, 0.25, 0.30, 0.15]

devices = ["Desktop", "Mobile App", "Mobile Web"]
device_probs = [0.42, 0.33, 0.25]

signup_offsets = rng.integers(0, (END_DATE - START_DATE).days + 1, size=N_USERS)
users_df = pd.DataFrame({
    "user_id": [f"U{str(i).zfill(5)}" for i in range(1, N_USERS + 1)],
    "signup_date": [START_DATE + pd.Timedelta(days=int(d)) for d in signup_offsets],
    "country": rng.choice(countries, size=N_USERS, p=country_probs),
    "acquisition_channel": rng.choice(channels, size=N_USERS, p=channel_probs),
    "device_type": rng.choice(devices, size=N_USERS, p=device_probs),
})

events = []
transactions = []
event_id = 1
tx_id = 1

for row in users_df.itertuples(index=False):
    t = row.signup_date + pd.Timedelta(minutes=int(rng.integers(0, 1440)))
    events.append((event_id, row.user_id, "signup", t, None))
    event_id += 1

    # Stage 1: Email Verification
    p_email = 0.78 if row.acquisition_channel == "Paid Social" else 0.90
    if rng.random() > p_email:
        continue
    t += pd.Timedelta(minutes=int(rng.integers(5, 180)))
    events.append((event_id, row.user_id, "email_verified", t, None))
    event_id += 1

    # Stage 2: KYC Started
    p_kyc_start = 0.72 if row.device_type == "Mobile Web" else 0.85
    if rng.random() > p_kyc_start:
        continue
    t += pd.Timedelta(hours=int(rng.integers(1, 36)))
    events.append((event_id, row.user_id, "kyc_started", t, None))
    event_id += 1

    # Stage 3: KYC Approved (Mobile Web suffers document upload drop-offs; DE slower)
    p_kyc_pass = 0.52 if row.device_type == "Mobile Web" else 0.82
    if rng.random() > p_kyc_pass:
        reason = rng.choice(
            ["document_blur", "camera_timeout", "address_mismatch"],
            p=[0.50, 0.35, 0.15] if row.device_type == "Mobile Web" else [0.35, 0.15, 0.50],
        )
        t += pd.Timedelta(hours=int(rng.integers(1, 24)))
        events.append((event_id, row.user_id, "kyc_failed", t, reason))
        event_id += 1
        continue

    kyc_hours = int(rng.integers(24, 96)) if row.country == "DE" else int(rng.integers(2, 30))
    t += pd.Timedelta(hours=kyc_hours)
    events.append((event_id, row.user_id, "kyc_approved", t, None))
    event_id += 1

    # Stage 4: First Deposit
    p_deposit = {"Referral": 0.74, "Organic Search": 0.68, "Paid Search": 0.60, "Paid Social": 0.38}[row.acquisition_channel]
    if rng.random() > p_deposit:
        continue
    t += pd.Timedelta(days=int(rng.integers(1, 10)))
    if t > pd.Timestamp("2026-09-30"):
        continue
    events.append((event_id, row.user_id, "first_deposit", t, None))
    event_id += 1

    dep_amt = round(float(rng.lognormal(mean=7.2, sigma=0.7)), 2)
    transactions.append((tx_id, row.user_id, t.date(), "deposit", dep_amt))
    tx_id += 1

    # Stage 5: First Trade & Monthly Retention (Months 0-5)
    if rng.random() <= 0.86:
        t_trade = t + pd.Timedelta(days=int(rng.integers(0, 7)))
        events.append((event_id, row.user_id, "first_trade", t_trade, None))
        event_id += 1

        base_ret = {"Referral": 0.72, "Organic Search": 0.66, "Paid Search": 0.58, "Paid Social": 0.36}[row.acquisition_channel]
        for m in range(0, 6):
            trade_date = t_trade + pd.DateOffset(months=m)
            if trade_date > pd.Timestamp("2026-09-30"):
                break
            # Decay probability each month
            if m == 0 or rng.random() < (base_ret * (0.85 ** (m - 1))):
                n_trades = int(rng.integers(1, 6))
                for _ in range(n_trades):
                    d_offset = int(rng.integers(0, 25))
                    td = (trade_date + pd.Timedelta(days=d_offset)).date()
                    if td <= pd.Timestamp("2026-09-30").date():
                        trade_amt = round(float(rng.lognormal(mean=6.5, sigma=0.8)), 2)
                        transactions.append((tx_id, row.user_id, td, "trade", trade_amt))
                        tx_id += 1

events_df = pd.DataFrame(events, columns=["event_id", "user_id", "event_name", "event_timestamp", "failure_reason"])
tx_df = pd.DataFrame(transactions, columns=["tx_id", "user_id", "tx_date", "tx_type", "amount_eur"])

users_df.to_csv("users.csv", index=False)
events_df.to_csv("onboarding_events.csv", index=False)
tx_df.to_csv("transactions.csv", index=False)

with sqlite3.connect("brokerage_analytics.db") as conn:
    users_df.to_sql("users", conn, if_exists="replace", index=False)
    events_df.to_sql("onboarding_events", conn, if_exists="replace", index=False)
    tx_df.to_sql("transactions", conn, if_exists="replace", index=False)

print(f"Generated {len(users_df)} users, {len(events_df)} events, {len(tx_df)} transactions.")
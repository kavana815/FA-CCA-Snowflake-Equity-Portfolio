# Analysing an Equity Portfolio in Snowflake

**Course:** Financial Analytics (BCB701), Continuous Comprehensive Assessment (CCA)
**Institution:** BMS Institute of Technology and Management, Bengaluru, Dept. of CSBS, Semester VII, AY 2026-27
**Name:** Kavana H B
**USN:** 1BY23CB027
**Roll number (R):** 27 (individual submission)

---

## Overview

This repository contains the code for my Financial Analytics CCA. It analyses a five-stock equity portfolio, benchmarked against the NIFTY 50 and compared with one crypto-asset. The data is stored and analysed in **Snowflake** (SQL), and **Python (Google Colab)** is used for downloading the data, loading it into Snowflake, charts and portfolio simulation.

Data: daily adjusted prices from Yahoo Finance, **1 Nov 2022 to 31 Oct 2025**.

## Assignment parameters (derived from R = 27)

| Item | Value |
|---|---|
| Stocks | JSWSTEEL, HEROMOTOCO, DABUR, MARICO, BAJFINANCE |
| Benchmark | NIFTY 50 (^NSEI) |
| Crypto-asset | XRP-USD (27 mod 4 = 3) |
| Risk-free rate (Rf) | 6.7% |
| VaR confidence / horizon | 95% / 8 days |
| Max single-stock weight | 40% |
| VaR notional | Rs 10,00,000 |
| Credit scenario | PD 3%, LGD 30% (recovery 70%), EAD Rs 8,00,000 |

## Repository contents

| File | Description |
|---|---|
| `fa_cca.py` | Python code exported from Google Colab. Downloads prices with `yfinance`, builds `all_prices.csv`, loads it into Snowflake with `write_pandas`, draws the charts (normalised prices, correlation heatmap, candlestick), runs 50,000 random long-only portfolios (efficient frontier), and cross-checks the key results (statistics, correlations, betas, VaR, expected loss, 3-sigma days, XRP volatility). |
| `FA CCA ANALYSIS 2.sql` | Snowflake SQL worksheet: data checks, cleaning (`PRICES_CLEAN`), the `RETURNS` view, descriptive statistics, correlations, normalised prices, betas, rolling volatility, VaR, 3-sigma outliers, XRP-USD comparison, expected loss, annualised returns and covariance, the portfolio weights table (`PF_WEIGHTS`) and the SQL cross-check of portfolio return and risk. |

## Methodology

1. **Data and platform:** Snowflake warehouse `FA_WH` (X-Small, auto-suspend), database `FA_DB`, schema `FA_DB.MARKET`. Prices for the 5 stocks, NIFTY 50 and XRP-USD (5,548 rows) are loaded into `ALL_PRICES` from Python.
2. **Cleaning (SQL):** remove duplicates, forward-fill missing closing prices, and keep only the dates on which the NIFTY 50 traded. This removes 354 weekend and holiday XRP rows and gives `PRICES_CLEAN` (5,194 rows). The `RETURNS` view holds daily log returns.
3. **Descriptive and distribution analysis:** mean, median, standard deviation, skewness, excess kurtosis and annualised volatility for each stock.
4. **Exploratory analysis:** correlation matrix and heatmap, normalised (base 100) price performance, candlestick chart.
5. **Risk analytics:** 95% historical and parametric Value-at-Risk (1-day and 8-day, square-root-of-time rule) and the credit-risk expected-loss scenario (EL = PD x LGD x EAD), base and stressed.
6. **Portfolio analytics:** betas against NIFTY 50, annualised covariance matrix, 50,000 random long-only portfolios with a 40% weight cap, and the minimum-variance and maximum-Sharpe portfolios. The resulting weights are stored in `PF_WEIGHTS` in Snowflake and their return and risk are re-computed in SQL as a cross-check.
7. **Anomalies and crypto comparison:** 3-sigma outlier days per stock and XRP-USD volatility (annualised with the square root of 365).

## How to run

1. **Snowflake setup:** create a Snowflake trial account and run the assignment's setup block to create the warehouse `FA_WH`, the database `FA_DB` and the schema `FA_DB.MARKET`.
2. **Python (Google Colab):** upload `fa_cca.py` to Colab (or copy it into a notebook) and run it section by section:
   - download the prices and create `all_prices.csv`
   - load the file into `FA_DB.MARKET.ALL_PRICES` (enter your own Snowflake account, username and password in the connection cell; the password is requested at run time)
   - run the charts and the portfolio simulation
3. **Snowflake SQL:** in a Snowflake worksheet, run `FA CCA ANALYSIS 2.sql` from top to bottom. Each query is separate, so run them one at a time to see each result.

## Requirements

- Python 3 with `pandas`, `numpy`, `matplotlib`, `plotly`, `yfinance` and `snowflake-connector-python[pandas]`
- A Snowflake account (the free trial is enough)

## Notes

- The random-portfolio simulation uses a fixed seed (27), so the results are reproducible.
- The weights in `PF_WEIGHTS` are the values from the Python simulation, rounded to three decimals.
- Data source: Yahoo Finance, auto-adjusted prices.
- No credentials are stored in this repository.

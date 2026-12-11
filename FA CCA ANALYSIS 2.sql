USE WAREHOUSE fa_wh;
USE DATABASE fa_db;
USE SCHEMA market;




SELECT ticker, COUNT(*) AS n_rows
FROM fa_db.market.all_prices
GROUP BY ticker
ORDER BY ticker;




SELECT MIN(trade_date) AS first_date, MAX(trade_date) AS last_date
FROM fa_db.market.all_prices;




SHOW TABLES IN SCHEMA fa_db.market;


SELECT ticker,
       COUNT(*) AS total_rows,
       COUNT_IF(close IS NULL) AS null_close,
       COUNT_IF(open IS NULL OR high IS NULL OR low IS NULL) AS null_ohl
FROM fa_db.market.all_prices
GROUP BY ticker ORDER BY ticker;



SELECT ticker, trade_date, COUNT(*) AS n
FROM fa_db.market.all_prices
GROUP BY ticker, trade_date
HAVING COUNT(*) > 1;



SELECT COUNT(*) AS common_dates FROM (
  SELECT trade_date FROM fa_db.market.all_prices
  WHERE ticker <> 'XRP_USD'
  GROUP BY trade_date
  HAVING COUNT(DISTINCT ticker) = 6);



  CREATE OR REPLACE TABLE fa_db.market.prices_clean AS
WITH base AS (
  SELECT DISTINCT ticker, trade_date, open, high, low, close, volume
  FROM fa_db.market.all_prices
),
filled AS (
  SELECT ticker, trade_date, open, high, low, volume,
         LAST_VALUE(close) IGNORE NULLS OVER (
           PARTITION BY ticker ORDER BY trade_date
           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS close
  FROM base
)
SELECT f.*
FROM filled f
WHERE f.trade_date IN (SELECT trade_date FROM base WHERE ticker = 'NSEI');


SELECT ticker, COUNT(*) AS n_rows
FROM fa_db.market.prices_clean
GROUP BY ticker ORDER BY ticker;



CREATE OR REPLACE VIEW fa_db.market.returns AS
SELECT ticker, trade_date, close,
       LN(close / LAG(close) OVER (PARTITION BY ticker ORDER BY trade_date)) AS log_ret
FROM fa_db.market.prices_clean;





SELECT ticker, COUNT(*) AS n, COUNT(log_ret) AS n_returns
FROM fa_db.market.returns GROUP BY ticker ORDER BY ticker;








SELECT ticker,
       ROUND(AVG(log_ret)*100, 4)    AS mean_pct,
       ROUND(MEDIAN(log_ret)*100, 4) AS median_pct,
       ROUND(STDDEV(log_ret)*100, 4) AS vol_pct,
       ROUND(SKEW(log_ret), 3)       AS skewness,
       ROUND(KURTOSIS(log_ret), 3)   AS excess_kurtosis
FROM fa_db.market.returns
WHERE log_ret IS NOT NULL
  AND ticker NOT IN ('NSEI', 'XRP_USD')
GROUP BY ticker
ORDER BY excess_kurtosis DESC;





SELECT a.ticker AS stock_1, b.ticker AS stock_2,
       ROUND(CORR(a.log_ret, b.log_ret), 3) AS correlation
FROM fa_db.market.returns a
JOIN fa_db.market.returns b
  ON a.trade_date = b.trade_date AND a.ticker < b.ticker
WHERE a.ticker NOT IN ('NSEI','XRP_USD') AND b.ticker NOT IN ('NSEI','XRP_USD')
  AND a.log_ret IS NOT NULL AND b.log_ret IS NOT NULL
GROUP BY a.ticker, b.ticker
ORDER BY correlation DESC;







SELECT a.ticker AS stock_1, b.ticker AS stock_2,
       ROUND(CORR(a.log_ret, b.log_ret), 3) AS correlation
FROM fa_db.market.returns a
JOIN fa_db.market.returns b ON a.trade_date = b.trade_date
WHERE a.ticker NOT IN ('NSEI','XRP_USD') AND b.ticker NOT IN ('NSEI','XRP_USD')
  AND a.log_ret IS NOT NULL AND b.log_ret IS NOT NULL
GROUP BY a.ticker, b.ticker
ORDER BY stock_1, stock_2;








CREATE OR REPLACE VIEW fa_db.market.v_norm100 AS
SELECT ticker, trade_date,
       100 * close / FIRST_VALUE(close) OVER (PARTITION BY ticker ORDER BY trade_date) AS idx100
FROM fa_db.market.prices_clean
WHERE ticker NOT IN ('NSEI','XRP_USD');











SELECT s.ticker, ROUND(REGR_SLOPE(s.log_ret, m.log_ret), 3) AS beta
FROM fa_db.market.returns s
JOIN fa_db.market.returns m
  ON s.trade_date = m.trade_date AND m.ticker = 'NSEI'
WHERE s.ticker NOT IN ('NSEI', 'XRP_USD')
  AND s.log_ret IS NOT NULL AND m.log_ret IS NOT NULL
GROUP BY s.ticker
ORDER BY beta DESC;







SELECT trade_date,
       ROUND(STDDEV(log_ret) OVER (ORDER BY trade_date
             ROWS BETWEEN 29 PRECEDING AND CURRENT ROW) * 100, 3) AS roll_vol_30_pct
FROM fa_db.market.returns
WHERE ticker = 'BAJFINANCE' AND log_ret IS NOT NULL
ORDER BY trade_date;










SELECT ticker,
       -- 1-day, as % of position
       ROUND(-PERCENTILE_CONT(0.05) WITHIN GROUP (ORDER BY log_ret) * 100, 3) AS hist_var_1d_pct,
       ROUND(1.645 * STDDEV(log_ret) * 100, 3)                                AS param_var_1d_pct,
       -- 1-day, in rupees
       ROUND(-PERCENTILE_CONT(0.05) WITHIN GROUP (ORDER BY log_ret) * 1000000, 0) AS hist_var_1d_inr,
       ROUND(1.645 * STDDEV(log_ret) * 1000000, 0)                                AS param_var_1d_inr,
       -- 8-day, square-root-of-time rule
       ROUND(-PERCENTILE_CONT(0.05) WITHIN GROUP (ORDER BY log_ret) * 1000000 * SQRT(8), 0) AS hist_var_8d_inr,
       ROUND(1.645 * STDDEV(log_ret) * 1000000 * SQRT(8), 0)                                AS param_var_8d_inr
FROM fa_db.market.returns
WHERE ticker = 'BAJFINANCE' AND log_ret IS NOT NULL
GROUP BY ticker;








WITH st AS (
  SELECT ticker, AVG(log_ret) AS m, STDDEV(log_ret) AS s
  FROM fa_db.market.returns
  WHERE log_ret IS NOT NULL AND ticker NOT IN ('NSEI','XRP_USD')
  GROUP BY ticker)
SELECT r.ticker, COUNT(*) AS outlier_days
FROM fa_db.market.returns r JOIN st x ON r.ticker = x.ticker
WHERE ABS(r.log_ret - x.m) > 3 * x.s
GROUP BY r.ticker
ORDER BY outlier_days DESC;









WITH st AS (
  SELECT ticker, AVG(log_ret) AS m, STDDEV(log_ret) AS s
  FROM fa_db.market.returns
  WHERE log_ret IS NOT NULL AND ticker NOT IN ('NSEI','XRP_USD')
  GROUP BY ticker)
SELECT r.ticker, r.trade_date,
       ROUND(r.log_ret * 100, 2) AS ret_pct,
       ROUND((r.log_ret - x.m) / x.s, 2) AS z_score
FROM fa_db.market.returns r JOIN st x ON r.ticker = x.ticker
WHERE ABS(r.log_ret - x.m) > 3 * x.s
ORDER BY ABS(z_score) DESC;











WITH r AS (
  SELECT ticker, trade_date,
         LN(close / LAG(close) OVER (PARTITION BY ticker ORDER BY trade_date)) AS log_ret
  FROM fa_db.market.all_prices
  WHERE ticker <> 'NSEI')
SELECT ticker,
       ROUND(STDDEV(log_ret) * 100, 3) AS daily_vol_pct,
       ROUND(STDDEV(log_ret) * SQRT(IFF(ticker = 'XRP_USD', 365, 252)) * 100, 2) AS annual_vol_pct,
       ROUND(KURTOSIS(log_ret), 3) AS excess_kurtosis
FROM r
WHERE log_ret IS NOT NULL
GROUP BY ticker
ORDER BY annual_vol_pct DESC;















USE WAREHOUSE fa_wh;
USE DATABASE fa_db;
USE SCHEMA market;



SHOW TABLES IN SCHEMA fa_db.market;




SELECT ticker, COUNT(*) AS n_rows
FROM fa_db.market.all_prices
GROUP BY ticker
ORDER BY ticker;











SELECT ticker,
       ROUND(AVG(log_ret) * 100, 4)    AS mean_pct,
       ROUND(MEDIAN(log_ret) * 100, 4) AS median_pct,
       ROUND(STDDEV(log_ret) * 100, 4) AS vol_pct,
       ROUND(SKEW(log_ret), 3)         AS skewness,
       ROUND(KURTOSIS(log_ret), 3)     AS excess_kurtosis
FROM fa_db.market.returns
WHERE log_ret IS NOT NULL
  AND ticker NOT IN ('NSEI', 'XRP_USD')
GROUP BY ticker
ORDER BY excess_kurtosis DESC;






SELECT ticker,
  ROUND(-PERCENTILE_CONT(0.05) WITHIN GROUP (ORDER BY log_ret) * 100, 3) AS hist_var_1d_pct,
  ROUND(1.645 * STDDEV(log_ret) * 100, 3) AS param_var_1d_pct,
  ROUND(-PERCENTILE_CONT(0.05) WITHIN GROUP (ORDER BY log_ret) * 1000000, 0) AS hist_var_1d_inr,
  ROUND(1.645 * STDDEV(log_ret) * 1000000, 0) AS param_var_1d_inr,
  ROUND(-PERCENTILE_CONT(0.05) WITHIN GROUP (ORDER BY log_ret) * 1000000 * SQRT(8), 0) AS hist_var_8d_inr,
  ROUND(1.645 * STDDEV(log_ret) * 1000000 * SQRT(8), 0) AS param_var_8d_inr
FROM fa_db.market.returns
WHERE ticker = 'HEROMOTOCO'
  AND log_ret IS NOT NULL
GROUP BY ticker;


SELECT 0.03 * 0.30 * 800000 AS el_base_inr,
       0.09 * 0.30 * 800000 AS el_stressed_inr;










       SELECT ticker,
       ROUND(AVG(log_ret) * 252 * 100, 2) AS ann_return_pct,
       ROUND(STDDEV(log_ret) * SQRT(252) * 100, 2) AS ann_vol_pct
FROM fa_db.market.returns
WHERE log_ret IS NOT NULL
  AND ticker NOT IN ('NSEI', 'XRP_USD')
GROUP BY ticker
ORDER BY ticker;









SELECT a.ticker AS stock_1,
       b.ticker AS stock_2,
       ROUND(COVAR_SAMP(a.log_ret, b.log_ret) * 252, 4) AS ann_cov
FROM fa_db.market.returns a
JOIN fa_db.market.returns b
  ON a.trade_date = b.trade_date
WHERE a.ticker NOT IN ('NSEI', 'XRP_USD')
  AND b.ticker NOT IN ('NSEI', 'XRP_USD')
  AND a.log_ret IS NOT NULL
  AND b.log_ret IS NOT NULL
GROUP BY a.ticker, b.ticker
ORDER BY stock_1, stock_2;








SELECT s.ticker,
       ROUND(REGR_SLOPE(s.log_ret, m.log_ret), 3) AS beta
FROM fa_db.market.returns s
JOIN fa_db.market.returns m
  ON s.trade_date = m.trade_date
 AND m.ticker = 'NSEI'
WHERE s.ticker NOT IN ('NSEI', 'XRP_USD')
  AND s.log_ret IS NOT NULL
  AND m.log_ret IS NOT NULL
GROUP BY s.ticker
ORDER BY beta DESC;







CREATE OR REPLACE TABLE fa_db.market.pf_weights (
  ticker STRING,
  w_min FLOAT,
  w_max FLOAT
);

INSERT INTO fa_db.market.pf_weights VALUES
  ('JSWSTEEL', 0.174, 0.360),
  ('HEROMOTOCO', 0.168, 0.397),
  ('DABUR', 0.270, 0.004),
  ('MARICO', 0.187, 0.143),
  ('BAJFINANCE', 0.201, 0.096);







  SELECT ROUND(SUM(w.w_min * m.mu) * 100, 2) AS min_ret_pct,
       ROUND(SUM(w.w_max * m.mu) * 100, 2) AS max_ret_pct
FROM fa_db.market.pf_weights w
JOIN (SELECT ticker, AVG(log_ret) * 252 AS mu
      FROM fa_db.market.returns
      WHERE log_ret IS NOT NULL
      GROUP BY ticker) m
  ON w.ticker = m.ticker;





  SELECT ROUND(SQRT(SUM(w1.w_min * w2.w_min * c.cov_ann)) * 100, 2) AS min_risk_pct,
       ROUND(SQRT(SUM(w1.w_max * w2.w_max * c.cov_ann)) * 100, 2) AS max_risk_pct
FROM (SELECT a.ticker AS t1,
             b.ticker AS t2,
             COVAR_SAMP(a.log_ret, b.log_ret) * 252 AS cov_ann
      FROM fa_db.market.returns a
      JOIN fa_db.market.returns b
        ON a.trade_date = b.trade_date
      WHERE a.log_ret IS NOT NULL
        AND b.log_ret IS NOT NULL
      GROUP BY a.ticker, b.ticker) c
JOIN fa_db.market.pf_weights w1 ON c.t1 = w1.ticker
JOIN fa_db.market.pf_weights w2 ON c.t2 = w2.ticker;






-- 95% VaR on Rs 10,00,000 in HEROMOTOCO, 8-day horizon
SELECT 'HEROMOTOCO' AS stock,
  ROUND(-PERCENTILE_CONT(0.05) WITHIN GROUP (ORDER BY log_ret)*100, 2)                   AS hist_var_1d_pct,
  ROUND(-PERCENTILE_CONT(0.05) WITHIN GROUP (ORDER BY log_ret)*1000000, 0)               AS hist_var_1d_inr,
  ROUND(-PERCENTILE_CONT(0.05) WITHIN GROUP (ORDER BY log_ret)*1000000*SQRT(8), 0)       AS hist_var_8d_inr,
  ROUND(1.645*STDDEV(log_ret)*100, 2)                                                    AS param_var_1d_pct,
  ROUND(1.645*STDDEV(log_ret)*1000000, 0)                                                AS param_var_1d_inr,
  ROUND(1.645*STDDEV(log_ret)*1000000*SQRT(8), 0)                                        AS param_var_8d_inr
FROM fa_db.market.returns
WHERE ticker = 'HEROMOTOCO' AND log_ret IS NOT NULL;





SELECT ticker,
  ROUND(-PERCENTILE_CONT(0.05) WITHIN GROUP (ORDER BY log_ret)*1000000, 0)          AS hist_1d_inr,
  ROUND(-PERCENTILE_CONT(0.05) WITHIN GROUP (ORDER BY log_ret)*1000000*SQRT(8), 0)  AS hist_8d_inr,
  ROUND(1.645*STDDEV(log_ret)*1000000, 0)                                           AS param_1d_inr,
  ROUND(1.645*STDDEV(log_ret)*1000000*SQRT(8), 0)                                   AS param_8d_inr,
  ROUND(SKEW(log_ret), 2) AS skew, ROUND(KURTOSIS(log_ret), 2) AS excess_kurt
FROM fa_db.market.returns
WHERE log_ret IS NOT NULL AND ticker NOT IN ('NSEI','XRP_USD')
GROUP BY ticker ORDER BY hist_1d_inr DESC;
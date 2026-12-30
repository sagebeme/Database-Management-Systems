-- Revenue for each county in each month of 2025: county, month (the first day of the month, as a date), revenue.
-- By county, then month.
SELECT county, toStartOfMonth(sold_at) AS month, sum(revenue) AS revenue
FROM sales
WHERE sold_at >= '2025-01-01 00:00:00' AND sold_at < '2026-01-01 00:00:00'
GROUP BY county, month
ORDER BY county, month;

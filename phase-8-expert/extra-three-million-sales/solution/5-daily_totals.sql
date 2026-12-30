-- Keep each shop's daily totals up to date by themselves:
--   daily_totals: day Date, shop LowCardinality(String), sales UInt64, revenue UInt64; a SummingMergeTree sorted by
--                 shop, then day.
--   daily_totals_mv: a materialized view that adds every new batch of sales to daily_totals.
-- Then add the sales that are already in the table, once.
CREATE TABLE daily_totals (
    day     Date,
    shop    LowCardinality(String),
    sales   UInt64,
    revenue UInt64
) ENGINE = SummingMergeTree ORDER BY (shop, day);

CREATE MATERIALIZED VIEW daily_totals_mv TO daily_totals AS
SELECT toDate(sold_at) AS day, shop, count() AS sales, sum(revenue) AS revenue
FROM sales
GROUP BY shop, day;

INSERT INTO daily_totals
SELECT toDate(sold_at) AS day, shop, count() AS sales, sum(revenue) AS revenue
FROM sales
GROUP BY shop, day;

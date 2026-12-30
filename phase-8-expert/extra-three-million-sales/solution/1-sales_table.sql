-- A table called sales with the same eight columns as till_log, in the same order, that is quick to ask about one
-- shop: a MergeTree sorted by shop, then sold_at. shop, county, product and category repeat a few values millions of
-- times, so make each a LowCardinality(String); the other four keep their types. Then copy every row in from till_log.
CREATE TABLE sales (
    sale_id  UInt32,
    shop     LowCardinality(String),
    county   LowCardinality(String),
    product  LowCardinality(String),
    category LowCardinality(String),
    qty      UInt8,
    revenue  UInt32,
    sold_at  DateTime('Africa/Nairobi')
) ENGINE = MergeTree ORDER BY (shop, sold_at);

INSERT INTO sales SELECT * FROM till_log;

-- Three years of tills for a chain of 40 dukas in 8 counties: 3,000,000 sales, 2023 to 2025. The counties are real
-- places; the shops and sales are made up, by formula, so they're the same every time.
--   tools/clickhouse.sh < phase-8-expert/extra-three-million-sales/setup.sql
DROP TABLE IF EXISTS till_log;
CREATE TABLE till_log (
    sale_id  UInt32,
    shop     String,
    county   String,
    product  String,
    category String,
    qty      UInt8,
    revenue  UInt32,
    sold_at  DateTime('Africa/Nairobi')
) ENGINE = MergeTree ORDER BY tuple();   -- tuple() means no order: rows stay as they arrived

INSERT INTO till_log
WITH
    ['Nairobi', 'Mombasa', 'Kisumu', 'Nakuru', 'Kiambu', 'Machakos', 'Uasin Gishu', 'Kakamega'] AS counties,
    ['Unga 2kg', 'Sukari 1kg', 'Maziwa 500ml', 'Mkate', 'Chai Leaves 250g', 'Cooking Oil 1L', 'Mandazi',
     'Yoghurt 250ml'] AS products,
    ['Flour', 'Sugar', 'Dairy', 'Bakery', 'Beverages', 'Oils', 'Bakery', 'Dairy'] AS categories,
    [210, 180, 65, 70, 150, 390, 20, 90] AS prices,
    cityHash64(number) AS h,                                  -- a big, scattered number made from the row number
    1 + h % 40 AS shop_no,
    1 + (shop_no - 1) % 8 AS county_no,
    1 + intDiv(h, 1000) % 8 AS product_no,
    intDiv(number * 1096, 3000000) AS day_no,                 -- 0 to 1,095: 2024 is a leap year
    1 + intDiv(h, 100000) % 5
        + if(county_no = product_no, 6, 0)                    -- each county has a favourite
        + if(categories[product_no] = 'Bakery' AND day_no % 7 IN (0, 6), 3, 0) AS units   -- weekend baking
SELECT
    number + 1,
    concat(counties[county_no], ' Duka ', toString(1 + intDiv(shop_no - 1, 8))),
    counties[county_no],
    products[product_no],
    categories[product_no],
    units,
    units * prices[product_no],
    toDateTime('2023-01-01 07:00:00', 'Africa/Nairobi')
        + INTERVAL day_no DAY
        + INTERVAL intDiv(h, 10000000) % 50400 SECOND         -- some time between 07:00 and 21:00
FROM numbers(3000000);

-- For the kata: receipts from the tills' M-Pesa machines. A machine that loses its signal sends a receipt again, and
-- a corrected receipt keeps its number with a higher version.
DROP TABLE IF EXISTS receipts;
CREATE TABLE receipts (
    receipt_no UInt32,
    shop       String,
    amount     UInt32,
    version    UInt8
) ENGINE = ReplacingMergeTree(version) ORDER BY receipt_no;
INSERT INTO receipts VALUES
    (1, 'Nairobi Duka 1', 500, 1), (2, 'Nairobi Duka 1', 250, 1), (3, 'Kisumu Duka 1', 900, 1),
    (4, 'Kisumu Duka 1', 120, 1), (5, 'Mombasa Duka 2', 700, 1);
INSERT INTO receipts VALUES (2, 'Nairobi Duka 1', 250, 1), (3, 'Kisumu Duka 1', 90, 2);

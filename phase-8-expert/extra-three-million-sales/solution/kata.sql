-- Kata: what each shop really took, from receipts: shop, total. A receipt sent twice counts once, and a corrected
-- receipt counts only at its highest version. By shop.
SELECT shop, sum(amount) AS total
FROM receipts FINAL
GROUP BY shop
ORDER BY shop;

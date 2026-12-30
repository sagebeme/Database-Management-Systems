-- The product that earned the most in each county: county, product, revenue. One row per county, by county. If two
-- products tie, keep the one that comes first in the alphabet.
SELECT county, product, sum(revenue) AS revenue
FROM sales
GROUP BY county, product
ORDER BY county, revenue DESC, product
LIMIT 1 BY county;

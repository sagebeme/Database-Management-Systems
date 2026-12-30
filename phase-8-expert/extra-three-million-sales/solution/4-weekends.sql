-- For each category: category and weekend_share, the percentage of its revenue earned on Saturdays and Sundays,
-- rounded to 1 decimal place. Highest share first, ties by category. (Day 95's question, on 1,000 times the rows.)
SELECT category,
       round(100 * sumIf(revenue, toDayOfWeek(sold_at) >= 6) / sum(revenue), 1) AS weekend_share
FROM sales
GROUP BY category
ORDER BY weekend_share DESC, category;

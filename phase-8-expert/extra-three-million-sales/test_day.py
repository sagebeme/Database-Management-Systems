"""Extra: Three Million Sales. Each query runs on the chain's sales, then again after new sales arrive."""

import pytest

COLUMNS = [("sale_id", "UInt32"), ("shop", "LowCardinality(String)"), ("county", "LowCardinality(String)"),
           ("product", "LowCardinality(String)"), ("category", "LowCardinality(String)"), ("qty", "UInt8"),
           ("revenue", "UInt32"), ("sold_at", "DateTime('Africa/Nairobi')")]

# New sales for the second run: sales one second before 2025 and just after it, a busy Saturday for the Oils, and four
# new counties where three products tie.
NEW_SALES = """
INSERT INTO sales VALUES
    (3000003, 'Turkana Duka 1', 'Turkana', 'Mkate', 'Bakery', 1, 70, '2024-12-31 23:59:59'),
    (3000004, 'Turkana Duka 1', 'Turkana', 'Mkate', 'Bakery', 1, 70, '2026-01-01 00:00:00'),
    (3000005, 'Nairobi Duka 1', 'Nairobi', 'Cooking Oil 1L', 'Oils', 250, 90000000, '2025-06-07 12:00:00');
INSERT INTO sales
SELECT 3000010 + number, concat(['Turkana', 'Wajir', 'Garissa', 'Lamu'][1 + number % 4] AS place, ' Duka 1'), place,
       ['Unga 2kg', 'Sukari 1kg', 'Mandazi'][1 + number % 3], ['Flour', 'Sugar', 'Bakery'][1 + number % 3],
       10, 2100, '2025-06-02 10:00:00'
FROM numbers(12);
"""


@pytest.fixture
def tills(clickhouse, day):
    clickhouse.load(day / "setup.sql")
    return clickhouse


@pytest.fixture
def sales(tills, target):
    """The learner's own sales table, filled."""
    tills.run_file(target / "1-sales_table.sql").check()
    return tills


def test_sales_table(sales):
    assert sales.run("SELECT name, type FROM system.columns WHERE database = currentDatabase() AND table = 'sales' "
                     "ORDER BY position;").check().rows == COLUMNS
    assert sales.run("SELECT engine, sorting_key FROM system.tables WHERE database = currentDatabase() "
                     "AND name = 'sales';").check().rows == [("MergeTree", "shop, sold_at")]
    check = "SELECT count(), sum(revenue), sum(cityHash64(*)) FROM {};"
    copied = "(SELECT sale_id, toString(shop), toString(county), toString(product), toString(category), qty, revenue, sold_at FROM {})"
    assert sales.run(check.format(copied.format("sales"))).check().rows == \
        sales.run(check.format(copied.format("till_log"))).check().rows, "sales should hold every row of till_log, once"


@pytest.mark.parametrize("name", ["2-county_months.sql", "3-top_products.sql", "4-weekends.sql"])
def test_query(sales, target, day, name):
    for new_sales in (None, NEW_SALES):
        if new_sales:
            sales.run(new_sales).check()
        got = sales.run_file(target / name).check()
        want = sales.run_file(day / "solution" / name).check()
        assert got.columns == want.columns
        assert got.rows == want.rows


def test_daily_totals(sales, target):
    sales.run_file(target / "5-daily_totals.sql").check()
    assert sales.run("SELECT name, type FROM system.columns WHERE database = currentDatabase() "
                     "AND table = 'daily_totals' ORDER BY position;").check().rows == [
        ("day", "Date"), ("shop", "LowCardinality(String)"), ("sales", "UInt64"), ("revenue", "UInt64")]
    assert sales.run("SELECT name, engine FROM system.tables WHERE database = currentDatabase() "
                     "AND name LIKE 'daily_totals%' ORDER BY name;").check().rows == [
        ("daily_totals", "SummingMergeTree"), ("daily_totals_mv", "MaterializedView")]
    summary = "SELECT shop, day, sum(sales), sum(revenue) FROM daily_totals GROUP BY shop, day ORDER BY shop, day;"
    truth = "SELECT shop, toDate(sold_at) AS day, count(), sum(revenue) FROM sales GROUP BY shop, day ORDER BY shop, day;"
    assert sales.run(summary).check().rows == sales.run(truth).check().rows, "the old sales should be added once"
    sales.run(NEW_SALES).check()
    assert sales.run(summary).check().rows == sales.run(truth).check().rows, "new sales should arrive by themselves"
    assert sales.run("SELECT sorting_key FROM system.tables WHERE database = currentDatabase() "
                     "AND name = 'daily_totals';").check().rows == [("shop, day",)]


def test_kata_receipts(tills, target):
    query = (target / "kata.sql").read_text(encoding="utf-8")
    # Merging is what removes the extra copies, at a time nobody chooses. Stop it, so the query has to do the work.
    rows = tills.run("SYSTEM STOP MERGES receipts;"
                     "INSERT INTO receipts VALUES (5, 'Mombasa Duka 2', 1000, 3), (6, 'Kisumu Duka 1', 40, 1);"
                     "INSERT INTO receipts VALUES (5, 'Mombasa Duka 2', 70, 2), (6, 'Kisumu Duka 1', 40, 1);"
                     + query).check()
    assert rows.columns == ["shop", "total"]
    assert rows.rows == [("Kisumu Duka 1", "250"), ("Mombasa Duka 2", "1000"), ("Nairobi Duka 1", "750")]

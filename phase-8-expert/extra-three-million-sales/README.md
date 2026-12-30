# Extra: Three Million Sales

This sits after Day 95, outside the hundred days. It asks the same kind of questions as Day 95, on 1,000 times the rows, in a database built for nothing else: **ClickHouse**. Nothing later depends on it.

## The brief

The duka chain from Day 95 has grown to 40 shops in 8 counties, and the owner now has three years of tills: 3,000,000 sales. She wants her reports while she drinks her tea, not after.

PostgreSQL can answer, and for most businesses it's enough. But it stores each row whole, so adding up one column means reading all eight. ClickHouse stores each **column** apart. Today you'll load the same sales into it, see what that buys you, and see what it costs, because a database this good at reports is a poor place to run a till.

## Before you start

ClickHouse is free and open source. You need one program, with no server to start and no password. The download is about 200 MB, and it unpacks to about 800 MB the first time you run it. On Linux, WSL or macOS:

```bash
mkdir -p ~/.local/bin && cd ~/.local/bin
curl -fsSL https://clickhouse.com/ | CLICKHOUSE_ONLY=1 CLICKHOUSE_BRANCH=26.8 sh
cd - && clickhouse local --version
```

That runs ClickHouse's own install script. `26.8` is the version the course is tested with. To remove it later, delete `~/.local/bin/clickhouse`.

`tools/clickhouse.sh` opens it, the way `tools/psql.sh` opens PostgreSQL. Your tables are kept in a folder, so they're still there next time.

## What you'll use

**A column store.** Picture the exercise book cut into strips, one strip per column. To add up `revenue`, you pick up one strip and leave seven on the shelf. Each strip also holds one kind of value, so it squeezes small.

**A table has an engine and an order.** The usual engine is `MergeTree`:

```sql
CREATE TABLE visits (
    patient LowCardinality(String),
    fee     UInt32,
    seen_at DateTime('Africa/Nairobi')
) ENGINE = MergeTree ORDER BY (patient, seen_at);
```

- **`ORDER BY` in the table** is the big decision. Rows are kept sorted that way on disk, in blocks of 8,192 called **granules**, and ClickHouse notes only where each block starts. Ask about one patient and it skips every block that can't hold them. Put the column you filter by most first.
- **It isn't a promise of uniqueness.** This order is also the table's primary key, and ClickHouse accepts two rows with the same key. No error, no warning.
- **`LowCardinality(String)`** stores each different value once and a small number in each row. Use it for columns that repeat a few values, up to about 10,000 of them.
- `UInt8`, `UInt32` and `UInt64` are whole numbers from 0 up, in 1, 4 and 8 bytes.

**Mostly the SQL you know, with some shortcuts:**

| You want | In PostgreSQL | In ClickHouse |
|---|---|---|
| the first day of the month | `date_trunc('month', t)::date` | `toStartOfMonth(t)` |
| the day of the week, Monday 1 to Sunday 7 | `extract(isodow FROM t)` | `toDayOfWeek(t)` |
| a sum of some rows | `sum(x) FILTER (WHERE c)` | `sumIf(x, c)` |
| the first row of each group | `DISTINCT ON (g)`, or `row_number()` | `ORDER BY g, ... LIMIT 1 BY g` |

Dividing with `/` gives a decimal even for whole numbers, so Day 95's `100.0` trick isn't needed.

**A summary that keeps itself up to date.** A **materialized view** here is like an insert trigger (Day 58): each time a batch of rows goes into one table, it runs a query on *that batch* and writes the result to another. It never looks at rows that were there before it.

The table it writes to is often a `SummingMergeTree`, which adds together rows with the same key. It does so in the background, when it gets round to it. So always read it with `sum(...)` and `GROUP BY`, in case some rows aren't added up yet.

**`ReplacingMergeTree`** works the same way for copies: of the rows with the same key, it keeps the one with the highest version, *eventually*. Writing `FINAL` after the table's name gives you the finished answer now, for some extra work.

## Steps

```bash
tools/clickhouse.sh < phase-8-expert/extra-three-million-sales/setup.sql
```

That makes three million rows in a few seconds, in a table called `till_log` that has no order.

1. `starter/1-sales_table.sql`: a better table, `sales`, with every row copied in.
2. See what the order bought you. Run this for `sales`, then for `till_log`, and compare `rows_read` at the end of each:

   ```bash
   tools/clickhouse.sh -q "SELECT sum(revenue) FROM sales WHERE shop = 'Kisumu Duka 1' AND sold_at >= '2025-03-01 00:00:00' AND sold_at < '2025-03-08 00:00:00' FORMAT JSON"
   ```

   We got 8,192 or 16,384 rows (one or two granules) from `sales`, and about 1.1 million from `till_log`. Then compare their sizes:

   ```bash
   tools/clickhouse.sh -q "SELECT table, formatReadableSize(sum(bytes_on_disk)) FROM system.parts WHERE active GROUP BY table"
   ```

3. `starter/2-county_months.sql`, `starter/3-top_products.sql` and `starter/4-weekends.sql`: the owner's questions. To see a file's answer as a table:

   ```bash
   tools/clickhouse.sh -f PrettyCompact < phase-8-expert/extra-three-million-sales/starter/2-county_months.sql
   ```

4. `starter/5-daily_totals.sql`: the summary that keeps itself up to date.
5. `pytest phase-8-expert/extra-three-million-sales` (under a minute on our laptop)

The tests use their own temporary tables, so they don't touch yours.

## Race it against PostgreSQL

Not tested, but worth ten minutes. Start PostgreSQL with `tools/devdb.sh up postgres`, then copy the same sales in:

```bash
tools/psql.sh postgres -c "CREATE DATABASE race;"
tools/psql.sh race -c "CREATE TABLE sales (sale_id int, shop text, county text, product text, category text, qty int, revenue int, sold_at timestamp);"
tools/clickhouse.sh -q "SELECT * FROM sales FORMAT CSV" | tools/psql.sh race -c "\copy sales FROM STDIN CSV"
tools/psql.sh race -c "ALTER TABLE sales ADD PRIMARY KEY (sale_id);"
```

Time a report in each, then time finding one sale. Run each a few times, as the first run is often slower:

```bash
tools/psql.sh race -c '\timing on' -c "SELECT county, product, sum(revenue) FROM sales GROUP BY county, product;"
tools/clickhouse.sh --time -q "SELECT county, product, sum(revenue) FROM sales GROUP BY county, product"
tools/psql.sh race -c '\timing on' -c "SELECT * FROM sales WHERE sale_id = 2000000;"
tools/clickhouse.sh --time -q "SELECT * FROM sales WHERE sale_id = 2000000"
```

On one busy four-core laptop we got:

| | PostgreSQL 17 | ClickHouse 26.8 |
|---|---|---|
| the report, over every sale | about 0.8 s | about 0.16 s |
| finding one sale by its id | about 0.002 s | 0.02 to 0.04 s |
| space on disk | 269 MB (before the primary key) | 38 MB |

Yours will differ. What should stay the same is who wins each row. (`psql` prints milliseconds, ClickHouse prints seconds.)

Finished? `tools/psql.sh postgres -c "DROP DATABASE race;"` gives the space back.

## Why not use it for everything?

Because a till needs what ClickHouse gives up:

- **Nothing stops duplicates.** The primary key isn't unique, and there are no foreign keys to catch a sale for a shop that doesn't exist.
- **Changing a row is expensive.** The classic `ALTER TABLE ... UPDATE` rewrites whole pieces of the table in the background, even for one row.
- **It wants big batches.** Its makers recommend at least 1,000 rows in each `INSERT`. A till sends one sale at a time.

So the sales live in PostgreSQL or MySQL, where they must be right, and a copy goes to ClickHouse for the reports. That's Day 95's OLTP and OLAP again, with a different program on each side. Add the second one only when the reports are really too slow: [the database landscape](../../phase-7-beyond-mysql/the-database-landscape.md) has that rule.

## The kata: The Receipt Sent Twice

A till that loses its signal sends its receipt again, and a corrected receipt keeps its number with a higher `version`. In `starter/kata.sql`, work out what each shop really took from `receipts`: `shop, total`, by shop. The copies might be gone when you look and back after the next batch, so your query can't trust luck.

## When you're stuck

- **`'clickhouse' isn't installed`, or `clickhouse: command not found`**: your terminal isn't looking in `~/.local/bin`. Open a new terminal. If that doesn't help, run `export PATH="$HOME/.local/bin:$PATH"`.
- **`Cannot lock file ... Another server instance in same directory is already running`**: a prompt is still open somewhere. Type `exit` there first.
- **`Table default.sales already exists`**: `DROP TABLE sales;` and run your file again. For task 5, drop `daily_totals_mv` before `daily_totals`.
- **1 says the types are wrong**: the time zone is part of the type. Copy `DateTime('Africa/Nairobi')` from `setup.sql`.
- **2 has a month from the wrong year**: 2025 ends just before `'2026-01-01 00:00:00'`. Use `<`, not `<=`.
- **3 gives several rows for a county**: `LIMIT 1` keeps one row in all. `LIMIT 1 BY county` keeps one for each county.
- **3 passes and then fails**: two products tied. Put the product's name last in `ORDER BY`, to settle it.
- **5's totals are zero or far too low**: the view only sees *new* rows. The old ones need one `INSERT INTO daily_totals SELECT ...` of their own.
- **5's totals are double**: you added the old rows twice. Drop both and start again.
- **The kata is right by hand and wrong in the test**: the copies had already been merged when you looked. `FROM receipts FINAL`.

## Sources

Opened on 30 December 2026, in ClickHouse's documentation:

- [Quick install](https://clickhouse.com/docs/get-started/setup/self-managed/quick-install) and [clickhouse local](https://clickhouse.com/docs/operations/utilities/clickhouse-local)
- [MergeTree](https://clickhouse.com/docs/engines/table-engines/mergetree-family/mergetree): granules, and why the primary key isn't unique
- [SummingMergeTree](https://clickhouse.com/docs/reference/engines/table-engines/mergetree-family/summingmergetree) and [ReplacingMergeTree](https://clickhouse.com/docs/reference/engines/table-engines/mergetree-family/replacingmergetree)
- [LowCardinality](https://clickhouse.com/docs/reference/data-types/lowcardinality), [LIMIT BY](https://clickhouse.com/docs/reference/statements/select/limit-by) and [materialized views](https://clickhouse.com/docs/reference/statements/create/view)
- [Avoid mutations](https://clickhouse.com/docs/concepts/best-practices/avoid-mutations) and [choosing an insert strategy](https://clickhouse.com/docs/concepts/best-practices/selecting-an-insert-strategy)

We tested the exercises and the timings on Linux. We haven't tried the install on macOS.

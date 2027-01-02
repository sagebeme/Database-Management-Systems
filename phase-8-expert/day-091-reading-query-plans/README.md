# Day 91: Reading Query Plans

## The brief

An online duka's county sales report takes four seconds and the owner wants it instant. Guessing ("add an index?") is how juniors fix slow queries. Seniors ask the database what it's actually doing. Every SQL database turns your query into a **plan**, a tree of steps: scan this table, use that index, join these two with this algorithm, sort, aggregate. `EXPLAIN` shows the plan; `EXPLAIN ANALYZE` runs the query and shows what really happened.

Today you'll read Postgres plans, change one with an index, and write the three join algorithms that appear in every plan (and every exam) yourself.

## What you'll use

```sql
EXPLAIN SELECT ...;                     -- the plan, with the planner's cost estimates; doesn't run the query
EXPLAIN ANALYZE SELECT ...;             -- runs it, and adds actual rows and times
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF) SELECT ...;   -- just the shape and the real row counts
```

Read a plan from the **innermost, most indented** lines outwards: those run first and feed the lines above them.

```
 Sort (actual rows=8 loops=1)
   ->  HashAggregate (actual rows=8 loops=1)
         ->  Hash Join (actual rows=60000 loops=1)
               Hash Cond: (o.customer_id = c.id)
               ->  Seq Scan on orders o (actual rows=60000 loops=1)
               ->  Hash (actual rows=5000 loops=1)
                     ->  Seq Scan on customers c (actual rows=5000 loops=1)
```

| Node | Means |
|---|---|
| `Seq Scan` | read the whole table |
| `Index Scan` / `Index Only Scan` | walk an index (Days 75 to 77), then fetch rows, or not |
| `Bitmap Index Scan` + `Bitmap Heap Scan` | collect matching row locations from the index, then read those pages in order |
| `Nested Loop` | for each outer row, look up matching inner rows; great when the outer side is small and the inner side has an index |
| `Hash Join` | build a hash table from the smaller input (the `Hash` node), then probe it with each row of the bigger; equality joins only |
| `Merge Join` | both inputs sorted on the join key, walked together like a zip; good when they come sorted already, from an index |
| `Sort`, `HashAggregate`, `GroupAggregate`, `Limit` | what they say |

A big gap between the planner's estimated rows and the actual rows means its statistics are off: `ANALYZE table;` refreshes them.

**The algorithms**, for joining r and s on a key:

- **Nested loop**: compare every pair, `|r| × |s|` comparisons. On disk, the **block nested loop** reads r in chunks that fill memory, and reads s once per chunk: `b_r + ⌈b_r / (M − 2)⌉ × b_s` block reads with `M` buffer pages (one page for s, one for output).
- **Hash join**: one pass to build, one to probe: about `|r| + |s|`.
- **Sort-merge join**: sort both (unless they're sorted already), then one pass over each.

## Steps

```bash
tools/psql.sh postgres -c "CREATE DATABASE plans;"
tools/psql.sh plans -f phase-8-expert/day-091-reading-query-plans/setup.sql
```

1. Run `EXPLAIN (COSTS OFF) SELECT * FROM orders WHERE customer_id = 42;`. Then `starter/0-orders_index.sql`: the index that changes that plan. Run it again.
2. `starter/1-explain.sql`: the county report under `EXPLAIN (ANALYZE, ...)`.
3. `starter/answers.py`: read the join nodes off real plans. The tests run the same plans and check your reading.
4. `starter/joins.py`: `nested_loop_join`, `hash_join`, `block_nested_loop_cost`.
5. `pytest phase-8-expert/day-091-reading-query-plans`

## Is that index still worth it?

An index is a copy of part of your table, kept in order. It makes some reads fast, and you pay for it: disk space, and extra work on every `INSERT` and on many `UPDATE`s. That's a fair trade only while somebody uses it.

Copies that nobody checks can grow very large. In 2025 the game Helldivers 2 took up about 154 GB on a PC, because [files were stored several times](https://steamcommunity.com/games/553850/announcements/detail/543369627969783287) to help old hard disks. The makers expected loading to be up to 10 times slower without the copies, going by figures from the industry. When they [measured their own game](https://steamcommunity.com/games/553850/announcements/detail/491583942944621372), it was a few seconds, and the game shrank to about 23 GB.

Postgres counts how often each index is used. Try it. Somebody once thought an index on `total` would help:

```sql
CREATE INDEX orders_total_idx ON orders (total);
SELECT * FROM orders WHERE customer_id = 42;   -- run this one a few times

SELECT relname AS table_name, indexrelname AS index_name, idx_scan AS times_used,
       pg_size_pretty(pg_relation_size(indexrelid)) AS size
FROM pg_stat_user_indexes
ORDER BY idx_scan, indexrelname;
```

With your index from step 1 in place, `orders_total_idx` says 0. (The counts arrive a moment late, so run the last query again if they look old.) Before you drop anything, answer these:

1. `orders_pkey` may say 0 too. Why must it stay?
2. `customers_pkey` can show 60,000 uses, though you never looked up a customer by id. Who did?
3. On a real server, `orders_total_idx` says 0 after one quiet week. Is that enough to drop it?

<details>
<summary>Answers</summary>

1. It's the primary key. It also stops two orders from getting the same id, and that job isn't counted as a scan. The same goes for every `UNIQUE` index.
2. The foreign key. When `setup.sql` put in 60,000 orders, Postgres checked for each one that its customer exists.
3. No. A report that runs once a month or once a year may need it. Find out how long the counts have been running (`stats_reset` in `pg_stat_database`), ask who added the index and why, and check the other servers too: each one keeps its own counts.

</details>

Then tidy up: `DROP INDEX orders_total_idx;`. When you add an index at work, write down which query it's for. That note is what lets somebody remove it one day.

## The kata: Sort-Merge Join

In `starter/joins.py`, write `sort_merge_join`. The hard part is a key that repeats on both sides: every r row with that key joins every s row with it, and then both sides move past it.

## When you're stuck

- **The plan still says `Seq Scan on orders`**: check the index is on `orders (customer_id)`, and that you ran `0-orders_index.sql` in the same database.
- **"turn off COSTS and TIMING"**: the options go in brackets right after `EXPLAIN`: `EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF) SELECT ...`.
- **Your `ONE_CUSTOMER_JOIN` answer is wrong**: run that `EXPLAIN` *after* creating the index. The plan changes.
- **`hash_join` matches `None` keys**: in SQL, `NULL = NULL` isn't true, so rows with no key never join. Skip them when building and probing.
- **The kata misses pairs when a key repeats**: find the whole run of equal keys on *both* sides, join every pair in the two runs, then move both past them.
- **`work` is too big in the kata**: count each step forward in r or s once; don't go back.

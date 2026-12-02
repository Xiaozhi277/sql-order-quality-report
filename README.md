# Order Quality Check Report (SQL)

SQL business analysis and data-quality checks on a fictional fresh-produce wholesale database: 200 orders and 189 shipment records, September–October 2026.

## What I did
- Answered 5 business questions: order status mix, monthly volume, top customers by revenue, driver performance, and order-to-ship time.
- Wrote 7 data-quality checks. Each check returns only problem rows, so an empty result means the check passed.

## Data quality issues found

| Check | Finding | Impact |
|---|---|---|
| Customer not found | Order 2173 uses customer ID 99 | High: 135 cases delivered to an unknown customer; a plain JOIN silently drops it |
| Delivered but no shipment record | Orders 2037, 2118 | High |
| Quantity ≤ 0 | Order 2090 (0), order 2151 (−12) | Medium: understates volume and revenue |
| Duplicate shipment | Order 2045 has 2 shipment records | Medium: one driver's trip count is inflated |
| Shipped before ordered | Order 2064 (−2 days) | Medium |
| Inconsistent status | Order 2102 is 'delivered' (lowercase) | Low: missed by queries on 'Delivered' |
| Missing return time | Shipment 123 | Low |

## How I found the gap
During warm-up I noticed 200 orders but only 189 shipment records. After excluding 10 pending orders the numbers still did not match. A LEFT JOIN found 2 delivered orders with no shipment, and GROUP BY + HAVING found 1 duplicate shipment: 200 − 10 − 2 + 1 = 189.

## Key business findings
- 78% of orders were delivered normally; 16.5% had problems, and damage (11%) was twice as common as shortages (5.5%).
- Driver Daniel had the highest late-return rate (41.7%). Comparing rates, not counts, matters when workloads differ.
- Average order-to-ship time was 1.07 days, but about 11% of orders waited 3–4 days.

## Skills used
SQLite · JOIN / LEFT JOIN · GROUP BY / HAVING · CASE WHEN · date functions · data validation · Git

## How to run
    sqlite3 -header -column fresh_wholesale_v2.db
    .read order_quality_report.sql
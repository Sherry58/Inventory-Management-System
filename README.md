# Inventory Management System — Corrected Rebuild (Real Dataset)

Rebuild of [Sherry58/Inventory-Management-System](https://github.com/Sherry58/Inventory-Management-System),
run against your actual `inventory_forecasting.csv` (109,500 rows, 5 stores,
30 products, 4 regions, 4 weather conditions, 4 seasons, 730 days:
2022-01-01 → 2023-12-31).

## The one design bug that mattered most

Every earlier bug in the original project (syntax errors, typos, wrong
statement forms) is cosmetic in the sense that fixing it is mechanical.
This one isn't — it's a genuine data-modeling mistake, confirmed by
actually checking the real data:

```sql
-- checked: does every store map to exactly one region?
SELECT store_id, COUNT(DISTINCT region) FROM raw_inventory GROUP BY store_id;
--  S001 | 4
--  S002 | 4
--  S003 | 4
--  S004 | 4
--  S005 | 4
```

**Every store appears in all 4 regions.** The original project's
`dim_region(store_id PRIMARY KEY, region)` — and `Sample_Tables.sql`'s
`Stores(Store_ID, Region)` — both assume one region per store. That
assumption is false for this dataset. Region behaves as an independent
per-row attribute, just like weather or seasonality, not as a property of
store or product (also verified — no product maps to a single region
either).

**Fix used throughout this rebuild:** `dim_region(region_id, region)` is
its own standalone dimension. `fact_inventory` carries `region_id`
directly as its own foreign key, resolved per row during ETL — not
looked up through store or product.

## What else was fixed (see `annotated/` for the full line-by-line list)

| File | Fatal bugs fixed |
|---|---|
| `Import.sql` | Illegal `Holiday/Promotion` column name; `Competitor_Pricing` typed as `integer` (truncates real fractional prices) |
| `ETL_ Dataset.sql` | `CREATE TABLE ... AS (...)` syntax misuse; dimension tables referenced before creation; `inventrory` typo; missing comma + double PRIMARY KEY in `dim_discount`; `dim_seasonality` actually holding weather columns while a real `dim_weather` table is never created; `dim_discont` INSERT typo; column-count mismatch in that same INSERT; INT-typed id columns that can't hold real values like `"S001"`/`"P0096"` |
| `Insights _According_To_Data.sql` | `Required_Stocklevel` formula algebraically collapses to `SUM(demand_forecast)` (the `+ inventory_level` cancels the `- inventory_level`); fast/slow-moving queries select from `dim_product`, which has no sales columns; their `RANK()` ordered by product_id text, not by the sales metric being ranked |
| `Deliverables.sql` | 3 of its 4 stated KPIs (Low Inventory Detection, Inventory Turnover, and all 3 named KPIs) were listed in a comment but never written as SQL; the one implemented query joins to a store-keyed region dimension (the bug above) |

Full line-by-line annotated versions of your **exact original files**,
with `-- BUG:` / `-- NOTE:` comments marking every issue in place, are in
`annotated/`. Read those first if you want to practice spotting the bugs
yourself before looking at the fixed version.

## Project structure

```
inventory_management_rebuild/
├── README.md
├── annotated/                      -- your original 6 files, bugs marked inline
│   ├── 01_Import_ANNOTATED.sql
│   ├── 02_Sample_Dataset_ANNOTATED.sql
│   ├── 03_Sample_Tables_ANNOTATED.sql
│   ├── 04_ETL_Dataset_ANNOTATED.sql
│   ├── 05_Insights_ANNOTATED.sql
│   └── 06_Deliverables_ANNOTATED.sql
├── data/
│   └── inventory_forecasting.csv   -- your real 109,500-row dataset
└── sql/
    ├── 01_schema.sql               -- corrected star schema
    ├── 02_load_staging.sql         -- \copy load instructions + sanity checks
    ├── 03_etl.sql                  -- corrected, idempotent ETL
    ├── 04_insights.sql             -- every original insight query, fixed
    └── 05_deliverables_kpis.sql    -- all 4 promised deliverables, fully built
```

## Data model

```
                 dim_date
                     |
dim_store ---- fact_inventory ---- dim_product
                 |        |
           dim_region   dim_weather, dim_seasonality
```

`fact_inventory`: `inventory_date, store_id, product_id, region_id,
weather_id, seasonality_id, inventory_level, units_sold, units_ordered,
demand_forecast, price, discount, competitor_pricing, holiday_promotion`
— PK `(inventory_date, store_id, product_id)`, verified duplicate-free
against the real CSV.

## How to run it

```
createdb inventory_practice
psql -d inventory_practice
\i sql/01_schema.sql
\cd data
\copy raw_inventory (date, store_id, product_id, category, region, inventory_level, units_sold, units_ordered, demand_forecast, price, discount, weather_condition, holiday_promotion, competitor_pricing, seasonality) FROM 'inventory_forecasting.csv' WITH (FORMAT csv, HEADER true)
\cd ..
\i sql/02_load_staging.sql
\i sql/03_etl.sql
\i sql/04_insights.sql
\i sql/05_deliverables_kpis.sql
```

Everything is idempotent — safe to re-run any file from scratch.

## Verifying your own output artifacts against this rebuild

Your `Net_Revenue_by_Category.txt`, `OutsellingProducts_*.txt`, and the
category bar chart were generated against the **full** `inventory` table
(109,500 rows), not the 250-row sample the project's own execution order
suggests. Once you run `04_insights.sql` Q2 here, your `net_revenue`
numbers should match `Net_Revenue_by_Category.txt` if your original
(unshared) fixed version used the same understocked-rows filter. If they
don't match exactly, that's a good debugging exercise: compare the two
queries' `WHERE` clauses and aggregation logic line by line.

## Practice ideas

- Run `EXPLAIN ANALYZE` on Q3/Q4 in `04_insights.sql` before and after
  dropping `idx_fact_inventory_stock_vs_demand`.
- Add a proper reorder-point formula to `vw_low_inventory` using rolling
  demand variability instead of the flat 20% heuristic.
- Turn `vw_inventory_turnover` into a monthly (not all-time) metric using
  `DATE_TRUNC('month', inventory_date)`.
- Add a week-over-week stockout-rate trend using `LAG()` over
  `vw_stockout_rate_by_store`, bucketed by week.

-- ============================================================================
-- ANNOTATED ORIGINAL: ETL_ Dataset.sql
-- This is the most bug-dense file in the project. Every issue is marked.
-- ============================================================================

---#Creating the base Inventory table and importing data from csv file.
create table inventrory as (
-- BUG (fatal, typo): "inventrory" — not "inventory". Every later query in
-- this file and the next two files selects FROM `inventory`, which this
-- typo never creates. Even after fixing the typo, see the next bug.
  date                DATE      NOT NULL  REFERENCES dim_date(date),
  store_id            INT       NOT NULL  REFERENCES dim_store(store_id),
  product_id          INT       NOT NULL  REFERENCES dim_product(product_id),
  weather_id          INT       REFERENCES dim_weather(weather_id),
-- BUG (fatal, wrong statement form + forward references): two separate
-- problems stacked here.
--   1. `CREATE TABLE x AS (...)` is the syntax for CREATE TABLE AS SELECT
--      (materializing a query's result). This block is trying to define
--      COLUMNS, which requires plain `CREATE TABLE inventory (...)` with
--      no AS. As written, PostgreSQL expects a SELECT statement inside
--      the parentheses and will throw a syntax error.
--   2. Even if you fixed #1, every REFERENCES clause points at a
--      dimension table (dim_date, dim_store, dim_product, dim_weather)
--      that doesn't exist yet — they're only created FURTHER DOWN in this
--      same file. PostgreSQL requires a referenced table to already exist
--      when a FOREIGN KEY constraint is defined.
--   3. Also note: store_id/product_id are typed INT here, matching the
--      REFERENCES targets below — but the real CSV's Store_ID/Product_ID
--      values are "S001", "P0096" (text, not integers). If you tried to
--      load real CSV rows into an INT column here, every load would fail
--      on a type-conversion error. This column should be VARCHAR(10) or
--      similar, matching the source data's actual type.
-- FIX: create dim_date, dim_store, dim_product, dim_weather FIRST (with
-- correct VARCHAR types for the natural-key columns), THEN create the
-- fact table referencing them, using plain CREATE TABLE (no AS).
  inventory_level     INT,
  units_sold          INT,
  units_ordered       INT,
  demand_forecast     INT,
-- NOTE (data-fidelity): demand_forecast is fractional in the source data
-- (e.g. 152.36) — INT truncates it. Should be NUMERIC(10,2).
  price               NUMERIC(10,2),
  discount            NUMERIC(5,2),
  competitor_pricing  NUMERIC(10,2))
----# Import Values using import function or manually by script. After importing testing out values 
select * from inventory;
-- BUG: selects from `inventory`, but the table created above (even if the
-- syntax were fixed) is named `inventrory` (typo). Name mismatch means
-- this select always fails independent of the other bugs.

----# Creating reference tables based on 
---_# 1. Region 2. Product  3.Discount  4.Seasonaltiy
CREATE TABLE dim_discount (
  discount             INT   PRIMARY KEY
-- BUG (fatal, missing comma): no comma after this line, so PostgreSQL
-- parses "discount INT PRIMARY KEY date DATE PRIMARY KEY" as one broken
-- column definition — syntax error.
  date                 DATE       PRIMARY KEY,
-- BUG (fatal, two PRIMARY KEYs): even with the comma fixed, a table can
-- only have ONE primary key. Declaring both `discount` and `date` as
-- PRIMARY KEY individually is invalid — you'd need a single composite
-- PRIMARY KEY (discount, date) if both are meant to jointly identify a
-- row (and even that would be semantically odd — see next note).
  holiday_promotion    VARCHAR(50),
  seasonality          VARCHAR(20)
);
-- BUG (data-modeling issue): this table is named "dim_discount" but
-- actually stores date, holiday_promotion, and seasonality — a mix of
-- unrelated things, none of which is really "discount" as its own
-- dimension. Also: discount, holiday_promotion, and seasonality are all
-- per-ROW (per date+store+product) attributes in the real data, not
-- per-date attributes — bundling them into a single dimension keyed
-- oddly by (discount, date) doesn't reflect the actual grain of the data.
-- FIX: discount and holiday_promotion are FACT-level measures (they vary
-- per date+store+product row) and belong directly on the fact table, not
-- in a dimension. Seasonality genuinely is date-derived and could be its
-- own small lookup dim_seasonality(seasonality_id, seasonality) — see the
-- rebuild for the corrected split.

CREATE TABLE dim_region (
  store_id   INT   PRIMARY KEY,
  region     VARCHAR(50)
);
-- BUG (fatal data-modeling issue, confirmed against your real CSV):
-- store_id as PRIMARY KEY here assumes ONE region per store. Your real
-- data has every store (S001-S005) appearing in all 4 regions. If you
-- tried to INSERT distinct (store_id, region) pairs into this table, the
-- 2nd, 3rd, and 4th region for each store would hit a PRIMARY KEY
-- violation and the insert would fail outright (unlike Sample_Tables.sql's
-- unconstrained "Stores" table, which would just silently accumulate
-- duplicates instead of erroring).
-- FIX: region is an independent per-row dimension, not a store attribute.
-- Use dim_region(region_id, region) with NO store_id column, and put
-- region_id directly on the fact table as its own foreign key.
-- Also: store_id typed INT, but real values are "S001" etc. (VARCHAR).

CREATE TABLE dim_product (
  product_id INT   PRIMARY KEY,
  category   VARCHAR(50)
);
-- NOTE: same INT-vs-VARCHAR type mismatch as above — Product_ID values
-- are "P0096" etc. Otherwise this table's shape (product_id, category)
-- is actually correct — category genuinely is constant per product in
-- the real data.

CREATE TABLE dim_seasonality (
  weather_id         SERIAL    PRIMARY KEY,
  weather_condition  VARCHAR(50)
);
-- BUG (naming/reference mismatch): this table is named "dim_seasonality"
-- but its columns (weather_id, weather_condition) are clearly meant to be
-- the WEATHER dimension. A real "dim_weather" table is never created
-- anywhere in this file — yet the fact table definition up top has
-- `weather_id INT REFERENCES dim_weather(weather_id)`, and the INSERT
-- below targets `dim_weather` directly. Because the table is actually
-- named dim_seasonality, `dim_weather` genuinely does not exist as an
-- object in the database — that INSERT (and the fact table's REFERENCES
-- clause) would fail with "relation dim_weather does not exist".
-- Separately: there is NO seasonality dimension table anywhere in this
-- file at all, despite the file's own comment header promising one
-- ("4.Seasonaltiy"). It was planned and never actually built.
-- FIX: rename this table to dim_weather (it's already correctly shaped
-- for that), and add a genuinely separate dim_seasonality table.

----# Populating tables by importing from inventory table
INSERT INTO dim_discont(discount, date, holiday_promotion, seasonality)
-- BUG (fatal typo): "dim_discont" vs the table actually created above,
-- "dim_discount" — one letter short. This table does not exist under
-- this name; INSERT fails with "relation dim_discont does not exist"
-- even before you get to the next bug.
SELECT DISTINCT
  Date,
  Holiday_Promotion,
  Seasonality
FROM inventory;
-- BUG (column count mismatch): the INSERT's target list names 4 columns
-- (discount, date, holiday_promotion, seasonality) but the SELECT only
-- returns 3 values (Date, Holiday_Promotion, Seasonality) — no `discount`
-- is selected at all. Even with the typo fixed, this fails with
-- "INSERT has more target columns than expressions".

INSERT INTO dim_region(store_id, region)
SELECT DISTINCT
  Store_ID,
  Region
FROM inventory;
-- BUG: as noted above at CREATE TABLE dim_region, this will attempt to
-- insert 4 rows per store_id (one per region) into a table whose PRIMARY
-- KEY is store_id alone — fails on the first duplicate store_id with a
-- primary key violation.

INSERT INTO dim_product(product_id, category)
SELECT DISTINCT
  Product_ID,
  Category
FROM inventory;
-- Structurally fine (once type mismatches and upstream table-creation
-- bugs are fixed) — product_id + category genuinely is one row per
-- product in the real data, no duplicate-category-per-product issue.

INSERT INTO dim_weather(weather_condition)
SELECT DISTINCT
  Weather_Condition
FROM inventory;
-- BUG: dim_weather was never CREATE TABLE'd under that name (see note on
-- dim_seasonality above) — fails with "relation dim_weather does not
-- exist".
----# Extraction , Transform and Load for the given Data_Set Done

-- SUMMARY OF THIS FILE'S ISSUES:
--   3 fatal syntax errors (CREATE TABLE AS misuse, missing comma, double PK)
--   3 forward-reference / naming errors (dim_date/dim_store/dim_product/
--     dim_weather referenced before or never actually created under that name)
--   2 typos that break INSERTs (inventrory, dim_discont)
--   1 column-count mismatch in an INSERT
--   1 critical data-modeling bug (region incorrectly modeled as a store
--     attribute — confirmed false against the real dataset)
--   Several INT-vs-VARCHAR type mismatches against the real CSV's actual
--     id formats ("S001", "P0096")
--   Seasonality dimension planned in a comment, never actually built
-- See the rebuild's 01_schema.sql and 03_etl.sql for a corrected version
-- that fixes every one of these.

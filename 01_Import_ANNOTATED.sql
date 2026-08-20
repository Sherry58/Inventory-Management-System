-- ============================================================================
-- ANNOTATED ORIGINAL: Import.sql
-- Original structure and intent preserved. Every bug is marked inline with
-- -- BUG: so you can find, understand, and fix each one yourself.
-- ============================================================================

create table inventory( 
Date date , 
Store_ID VARCHAR(4) ,
Product_ID VARCHAR(5),
Category text , 
Region text , 
Inventory_Level integer, 
Units_Sold integer ,
Units_Ordered integer , 
Demand_Forecast decimal , 
Price decimal , 
Discount integer , 
Weather_Condition text , 
Holiday/Promotion integer ,
-- BUG (fatal, stops the whole file): "Holiday/Promotion" is not a legal
-- unquoted PostgreSQL identifier — "/" is not allowed in a plain
-- identifier. This throws a syntax error immediately, and because
-- CREATE TABLE inventory never succeeds, EVERY later script that
-- references `inventory` (Sample_Dataset.sql, ETL, Insights, Deliverables)
-- fails too — this single line blocks the entire pipeline.
-- FIX: rename to Holiday_Promotion, or quote it as "Holiday/Promotion"
-- (quoting is legal but a bad idea — you'd have to quote it everywhere,
-- forever, including every future query). Just rename it.
Competitor_Pricing integer ,
-- NOTE (data-fidelity issue, not a syntax bug): Price, Competitor_Pricing,
-- and Demand_Forecast are declared here as `decimal`/`integer` with no
-- scale. The real CSV data has values like 84.92, 42.39, 152.36 — decimal
-- currency and forecast values. `decimal` with no (p,s) still stores
-- fractional values correctly in PostgreSQL (unlike plain INTEGER, which
-- would truncate them), but `Competitor_Pricing integer` DOES truncate
-- every competitor price to a whole number, silently losing precision on
-- every row. FIX: use NUMERIC(10,2) for Price, Competitor_Pricing, and
-- Demand_Forecast, consistent with how the original ETL_ Dataset.sql
-- later declares them.
Seasonality text
)
-- BUG (minor): missing trailing semicolon. Harmless if this is the last
-- statement executed alone in a client, but will break if concatenated
-- with the next statement in a single script run.
;

-- MISSING FROM THIS FILE (per the README's stated purpose: "Handles data
-- import operations along with constraints and foreign key mappings"):
-- there is no actual \copy or COPY command loading inventory_forecasting.csv
-- into this table anywhere in the original file. The table is created but
-- never populated here — loading is assumed to happen manually/externally.
-- See 02_load_staging.sql in the rebuild for the actual load step.

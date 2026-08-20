-- ============================================================================
-- ANNOTATED ORIGINAL: Deliverables.sql
-- ============================================================================

----# Advance Data Analysis and Prediciton Using Sql Queries
--Key tasks
--1. Stock Level Calculations
--2. Low Inventory Detection
--3. Inventory Turnover Analysis
--4. KPI's
----i.   Stockout Rates
----ii.  Inventory Age
----iii. Average Stock Levels
-- NOTE: this header lists 4 planned deliverables. Only the first
-- ("Stock Level Calculations") is actually implemented below as SQL.
-- "Low Inventory Detection", "Inventory Turnover Analysis", and all 3
-- KPIs (Stockout Rate, Inventory Age, Average Stock Levels) are named
-- here as a to-do list but never written as queries anywhere in this
-- file, or anywhere else in the project. This file is roughly 20% built
-- relative to what its own header promises.

---STOCK LEVEL CALCULATIONS
SELECT 
    i.Date,
    i.Store_ID,
    s.Region,
    i.Product_ID,
    p.Category,
    i.Inventory_Level,
    i.Units_Sold,
    i.Units_Ordered
FROM 
    Inventory as i
    JOIN dim_product as p ON i.Product_ID = p.Product_ID
    JOIN dim_region as s ON i.Store_ID = s.Store_ID
	;
-- BUG (inherits the region-modeling bug): this joins `Inventory` to
-- `dim_region` ON i.Store_ID = s.Store_ID, i.e. it's pulling "the" region
-- for a store as if each store has exactly one. Per the ETL file's
-- dim_region design (store_id PRIMARY KEY, region), and confirmed against
-- your real data (every store appears in all 4 regions), this join would
-- either fail to build (dim_region can't even be populated — see ETL
-- annotations) or, if it somehow were populated with one row per store,
-- would silently show the WRONG region for every row where the store's
-- actual region that day differs from whatever region got stored for
-- that store_id. This is the same root-cause bug from Sample_Tables.sql
-- and the ETL file, surfacing again here in the one query that got built.
-- FIX: region should come directly from the fact table's own region_id
-- column (or straight from the flat `inventory` row before normalization)
-- — not looked up via a store-keyed dimension. See the rebuild's
-- fact_inventory table, which carries region_id as its own fact-level
-- foreign key.

-- WHAT'S MISSING (see the rebuild's 05_deliverables_kpis.sql for all of
-- these, actually implemented):
--   - Low Inventory Detection: a query flagging rows below some
--     reorder-point threshold, not just "below forecast"
--   - Inventory Turnover: units_sold relative to average inventory held,
--     per product — the classic retail formula
--   - Stockout Rate: % of (date,store,product) rows where inventory was
--     insufficient to meet forecasted demand
--   - Inventory Age: how long since a given store/product combination
--     was last restocked
--   - Average Stock Levels: per product and per store

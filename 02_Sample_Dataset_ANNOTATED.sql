-- ============================================================================
-- ANNOTATED ORIGINAL: Sample_Dataset.sql
-- ============================================================================

select * 
from inventory ; 
-- NOTE: this only works if Import.sql's CREATE TABLE actually succeeded.
-- Since it doesn't (see Import.sql annotations), this SELECT fails with
-- "relation inventory does not exist".

CREATE TABLE Inventory_Sample (
    Date DATE,
    Store_ID VARCHAR,
    Product_ID VARCHAR,
    Category VARCHAR,
    Region VARCHAR,
    Inventory_Level INT,
    Units_Sold INT,
    Units_Ordered INT,
    Demand_Forecast INT,
    -- NOTE (data-fidelity issue): Demand_Forecast is INT here but the real
    -- data has fractional values (e.g. 152.36). INT truncates these.
    -- FIX: NUMERIC(10,2), matching Price/Competitor_Pricing below.
    Price DECIMAL(10,2),
    Discount DECIMAL(5,2),
    Weather_Condition VARCHAR,
    Holiday_Promotion VARCHAR,
    -- NOTE: unlike Import.sql, this column name is legal here (underscore,
    -- not slash) — this file actually gets this one right. It's Import.sql
    -- specifically that has the illegal "/" character.
    Competitor_Pricing DECIMAL(10,2),
    Seasonality VARCHAR,
    PRIMARY KEY (Date, Store_ID, Product_ID)
    -- NOTE (verified against your real 109,500-row CSV): this PK choice
    -- is actually CORRECT — (Date, Store_ID, Product_ID) uniquely
    -- identifies every row with zero duplicates in the real dataset.
    -- Good instinct here, even though the table never gets created due
    -- to the upstream failure.
);


INSERT INTO Inventory_Sample
SELECT *
FROM Inventory
TABLESAMPLE SYSTEM (0.23) 
LIMIT 250;
-- NOTE: TABLESAMPLE SYSTEM is a real, efficient PostgreSQL sampling
-- technique — reads whole disk pages at random rather than scanning every
-- row, so it's fast even on large tables. Good technique choice. The
-- LIMIT 250 as a backstop is reasonable too. The only reason this fails
-- is that `inventory` was never successfully created/populated upstream.
-- Also worth knowing: TABLESAMPLE SYSTEM is a genuinely random sample
-- each run (no seed set) — if you need reproducible sampling for
-- practice/demos, use `TABLESAMPLE SYSTEM (0.23) REPEATABLE (42)`.

select * from 
inventory_sample ;

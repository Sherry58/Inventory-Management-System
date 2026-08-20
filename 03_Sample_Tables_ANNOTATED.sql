-- ============================================================================
-- ANNOTATED ORIGINAL: Sample_Tables.sql
-- ============================================================================

CREATE TABLE Products (
    Product_ID VARCHAR(50) ,
    Category VARCHAR(100),
    Price DECIMAL(10,2),
    Competitor_Pricing DECIMAL(10,2)
);
-- NOTE: no PRIMARY KEY on Product_ID. Since Price and Competitor_Pricing
-- vary by DATE in the real data (a product's price isn't constant across
-- the whole 2-year dataset), `SELECT DISTINCT Product_ID, Category, Price,
-- Competitor_Pricing` below will actually produce MULTIPLE rows per
-- product (one per distinct price the product was ever sold at) —
-- silently violating the idea of "Products" as one row per product. This
-- doesn't error, it just produces a table that isn't really a clean
-- product dimension. Verified: this dataset's price is NOT stable per
-- product_id, it varies by row.
CREATE INDEX idx_products_category ON Products (Category);

INSERT INTO Products
SELECT DISTINCT Product_ID, Category, Price, Competitor_Pricing
FROM inventory_sample; 
-- BUG (data-modeling issue, confirmed against your real CSV): Price and
-- Competitor_Pricing are NOT product-level attributes in this dataset —
-- they change by date/store/promotion. Putting them in a "Products"
-- dimension implies one fixed price per product, which is false here.
-- FIX: Price and Competitor_Pricing belong on the fact table (varies per
-- row), NOT on a product dimension. dim_product should only hold
-- (product_id, category) — the two attributes that are genuinely
-- constant per product.

CREATE TABLE Stores (
    Store_ID VARCHAR(50),
    Region VARCHAR(100)
);
-- BUG (data-modeling issue, the most important one in this project,
-- confirmed against your real CSV): every Store_ID (S001-S005) appears
-- with ALL 4 regions (East, North, South, West) in the source data.
-- Region is NOT a property of a store in this dataset — it behaves like
-- an independent per-row attribute, similar to weather or seasonality.
-- No PRIMARY KEY is declared here (unlike the fixed version below), so
-- this specific table won't error — SELECT DISTINCT Store_ID, Region will
-- just produce up to 4 rows per store, which silently defeats the purpose
-- of a "Stores" dimension being one row per store.
-- FIX: split into dim_store(store_id) with NO region column, and a
-- separate dim_region(region) — region is its own independent dimension,
-- referenced directly from the fact table, not derived from the store.
CREATE INDEX idx_stores_region ON Stores (Region);

INSERT INTO Stores
SELECT DISTINCT Store_ID, Region
FROM inventory_sample;

CREATE TABLE External_Factors (
    Date DATE,
    Store_ID VARCHAR(50),
    Product_ID VARCHAR(50),
    Discount DECIMAL(5,2),
    Weather_Condition VARCHAR(50),
    Holiday_Promotion VARCHAR(50),
    Seasonality VARCHAR(50)
);
-- NOTE: this table's grain is actually reasonable — one row per
-- (date, store, product) capturing everything that varies with that
-- combination but isn't itself a "core" fact measure. Holiday_Promotion
-- as VARCHAR(50) is looser than it needs to be (the source data is 0/1) —
-- BOOLEAN would be more correct and self-documenting, but this isn't a
-- functional bug.
CREATE INDEX idx_external_factors_date ON External_Factors (Date);
CREATE INDEX idx_external_factors_store_product ON External_Factors (Store_ID, Product_ID);


INSERT INTO External_Factors
SELECT Date, Store_ID, Product_ID, Discount, Weather_Condition, Holiday_Promotion, Seasonality
FROM inventory_sample;

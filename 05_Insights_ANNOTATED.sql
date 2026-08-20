-- ============================================================================
-- ANNOTATED ORIGINAL: Insights _According_To_Data.sql
-- The query LOGIC in this file is mostly good and worth learning from.
-- The bugs here are more subtle than the earlier files: one real logic
-- bug, and several queries that reference tables/columns that don't
-- actually have what they need.
-- ============================================================================

----# Finding Products, Stores and Region which experience frequent stockouts. Or Where Demands are High
select * from inventory;
-- Depends on `inventory` existing and being populated — blocked by every
-- upstream file's bugs, but structurally fine on its own.

----# Analyzing most demanded products and Category
select *
from inventory 
where inventory_level < demand_forecast 
;
-- Good, correct stockout-detection predicate: rows where on-hand stock
-- is less than forecasted demand.

----# Category Wise Divisions
--Insights Obtained
--1. Clothing brings the Most Overordered category,
--2. Store must Overstock clothing Products to Meet Customer Demand.
select category , sum(units_sold) as TotalUnits_sold , sum(units_ordered) as TotalUnits_Ordered , round(Sum(units_sold * price)) as Net_Revenue
from inventory 
where inventory_level < demand_forecast
group by category
order by net_revenue Asc
;
-- Correct SQL. Worth noting for your own understanding: this net_revenue
-- number is revenue ONLY from the subset of rows that were understocked
-- that day — not total category revenue. That's a legitimate business
-- question ("how much are we still making despite running short"), just
-- make sure you can explain that scoping if asked about this number.

--# Store Wise Analysis
--Insights
--1. Most Frequent Stockout Experienced in S005 stores with total highest Stock_level.
--2. Most Stocked Out Store is S005 North with Highest Demand and Required_StockLevel.
select store_id,region , sum(units_sold) as TotalUnits_sold , sum(units_ordered) as TotalUnits_Ordered, sum(inventory_level) as stock_level, round(sum((demand_forecast-inventory_level)+inventory_level)) as Required_Stocklevel
from inventory
where inventory_level < demand_forecast
group by store_id,region
order by required_stocklevel desc
;
-- BUG (logic bug, not syntax): `(demand_forecast - inventory_level) +
-- inventory_level` algebraically simplifies to just `demand_forecast` —
-- the inventory_level terms cancel out. This column is labeled
-- "Required_Stocklevel" but it's mathematically identical to
-- SUM(demand_forecast). It LOOKS like it's computing a shortfall
-- (demand minus what you have) and then adding back current stock to get
-- a "target stock level" — but the math cancels that intent out
-- completely. This is exactly the kind of bug that's easy to miss because
-- the query runs fine and returns plausible-looking numbers.
-- FIX: if the intent is "how much MORE stock is needed" (the shortfall),
-- use SUM(demand_forecast - inventory_level). If the intent is "what
-- total stock level should we target to fully meet forecasted demand",
-- SUM(demand_forecast) alone already IS that number — the extra
-- "+ inventory_level" term shouldn't be there either way.
-- Also note: `region` here is Store's own column from the flat
-- `inventory` staging table, which is fine at this stage (before any
-- dimensional split) — the store/region 1:1 modeling bug only bites once
-- you move to a normalized dim_store/dim_region design (see ETL file).

--# Store , Region and Product Wise Analysis
--Insights
--1. Most Stocked Out Products by region and category listed
with cte as 
(select store_id,region ,product_id , Category, sum(units_sold) as TotalUnits_sold , sum(units_ordered) as TotalUnits_Ordered, sum(inventory_level) as stock_level, (round(sum((demand_forecast-inventory_level)+inventory_level))) as Required_Stocklevel
from inventory
where inventory_level < demand_forecast 
group by store_id,region, product_id , Category
order by required_stocklevel desc)
select store_id,region ,product_id , Category , max(stock_level),max(Required_Stocklevel)
from cte
group by store_id,region ,product_id , Category
order by max(Required_Stocklevel) desc 
;
-- Same "Required_Stocklevel" logic bug as above, inherited into the CTE.
-- Structurally the CTE pattern itself (aggregate once, then re-aggregate
-- with MAX in the outer query) is redundant here: the outer GROUP BY uses
-- the exact same grouping columns as the CTE, so MAX(stock_level) over a
-- group that's already unique per (store_id,region,product_id,category)
-- just returns that single value — the outer aggregation isn't doing
-- anything a plain SELECT from the CTE wouldn't already do. Not wrong,
-- just unnecessary complexity.

----Least Performing yet overstocked products
select * from inventory;

select *
from inventory 
where inventory_level > demand_forecast 
;
-- Correct overstock-detection predicate (mirror image of the stockout one).

----# Most priced products with Least Demands (--#Pricing Issues)
select *
from inventory 
where inventory_level > demand_forecast and price > competitor_pricing
;
-- Correct — good compound condition: overstocked AND priced above the
-- competitor, a plausible reason for weak demand.

---# Products, stores , by Seasonality Demanded
select store_id,seasonality , sum(units_sold) as TotalUnits_sold , sum(units_ordered) as TotalUnits_Ordered, sum(inventory_level) as stock_level, (round(sum((demand_forecast-inventory_level)+inventory_level))) as Required_Stocklevel
from inventory
where inventory_level < demand_forecast 
group by store_id,seasonality
order by required_stocklevel desc
-- BUG (minor): missing trailing semicolon before the next statement.
-- Same Required_Stocklevel logic bug as above, inherited again.

----# High Cost Competitive and Demanded Products
select product_id, category,price, competitor_pricing
from inventory
where competitor_pricing < price and demand_forecast > inventory_level ;
-- Correct.

----# Low Cost Competitive and Demanded Products
select product_id, category,price, competitor_pricing
from inventory
where competitor_pricing > price and demand_forecast > inventory_level ;
-- Correct — clean mirror of the previous query.

----#Most Stockedout Products
select *
from dim_product ;
-- NOTE: comment says "Most Stockedout Products" but the query is just a
-- plain SELECT * from a dimension table with no stockout logic at all —
-- looks like a leftover/placeholder query, not a finished one.

----# Fast Moving Products Ranked 
select product_id, category, sum(units_sold) as total_StockSold , rank()Over(partition by category order by product_id desc)
from dim_product
where inventory_level < demand_forecast
group by product_id, category
;
-- BUG (fatal, wrong table): dim_product (per the ETL file) only has
-- (product_id, category) — it has NO units_sold, inventory_level, or
-- demand_forecast columns. This query references three columns that
-- don't exist on this table; PostgreSQL will fail with
-- "column dim_product.units_sold does not exist" (or similar) before it
-- even gets to execute the aggregation or window function.
-- Separately, even ignoring the wrong-table issue: RANK() OVER
-- (PARTITION BY category ORDER BY product_id DESC) ranks by product_id
-- text descending — that's alphabetical/lexical order on the ID string,
-- not by sales volume. A "Fast Moving Products Ranked" query should
-- order by the very metric it just computed:
-- RANK() OVER (PARTITION BY category ORDER BY total_StockSold DESC).
-- As written, this ranks products by which ID happens to sort last,
-- which has nothing to do with how fast they're moving.
-- FIX: aggregate FROM the fact table (inventory), joined to dim_product
-- only if you need attributes beyond what's already in the fact rows,
-- and order the RANK() by the sales total itself.

----# Slow Moving Products Ranked 
select product_id, category, sum(units_sold) as total_StockSold , rank()Over(partition by category order by product_id desc)
from dim_product
where inventory_level > demand_forecast
group by product_id, category
;
-- Same two bugs as the "Fast Moving" query above: wrong source table
-- (dim_product has no sales/stock columns), and the RANK() ordering
-- doesn't actually order by the sales metric, so "slow moving" isn't
-- really what gets computed even if the table reference were fixed.

----
select * from inventory;

-- SUMMARY OF THIS FILE'S ISSUES:
--   1 real logic bug repeated 3 times (Required_Stocklevel formula
--     algebraically collapses to just demand_forecast)
--   2 queries (fast/slow moving) selecting from the wrong table entirely
--     (dim_product has no sales data)
--   2 queries (fast/slow moving) whose RANK() ordering doesn't actually
--     rank by the metric the query claims to rank by
--   1 placeholder query with a misleading comment ("Most Stockedout
--     Products" that doesn't compute stockouts)
--   Otherwise: the stockout/overstock/pricing-gap queries in this file
--   are genuinely well-written and correct SQL — worth keeping as-is in
--   any rebuild.

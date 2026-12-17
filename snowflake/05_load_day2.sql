-- =====================================================================
-- 05_load_day2.sql  —  simulate the next day's files arriving
-- Before running: upload data/day2/orders_day2.csv and order_items_day2.csv to RAW_STAGE
-- =====================================================================
USE ROLE MEDALLION_ROLE;
USE WAREHOUSE MEDALLION_WH;
USE DATABASE MEDALLION_DB;

LIST @BRONZE.RAW_STAGE;                 -- now 6 files

CALL ORCHESTRATION.SP_LOAD_BRONZE();    -- only the 2 NEW files are loaded
-- Expected: customers: 51, products: 20, orders: 241, order_items: 616

-- Bronze keeps history: order 1015 now appears twice (pending on day 1, shipped on day 2)
SELECT order_id, status, updated_at, _source_file, _loaded_at
FROM BRONZE.ORDERS WHERE order_id = '1015' ORDER BY _loaded_at;

-- Next: run "dbt build" again. Silver keeps only the latest version of order 1015.

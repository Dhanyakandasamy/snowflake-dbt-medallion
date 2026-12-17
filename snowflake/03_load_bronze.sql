-- =====================================================================
-- 03_load_bronze.sql  —  Extract + Load: files in the stage -> BRONZE tables
-- Before running: upload the 4 files from data/day1 to MEDALLION_DB.BRONZE.RAW_STAGE
-- =====================================================================
USE ROLE MEDALLION_ROLE;
USE WAREHOUSE MEDALLION_WH;
USE DATABASE MEDALLION_DB;

-- 1. Are the files there?  (you should see 4 files)
LIST @BRONZE.RAW_STAGE;

-- 2. Peek inside a file BEFORE loading it ($1 = first column, $2 = second ...)
SELECT $1 AS customer_id, $2 AS first_name, $4 AS email, $7 AS signup_date
FROM @BRONZE.RAW_STAGE (FILE_FORMAT => 'BRONZE.CSV_FORMAT', PATTERN => '.*customers.*[.]csv')
LIMIT 10;

-- 3. A stored procedure that loads ALL bronze tables (one COPY INTO per table).
--    COPY INTO remembers which files it already loaded, so calling it twice is safe.
CREATE OR REPLACE PROCEDURE ORCHESTRATION.SP_LOAD_BRONZE()
RETURNS VARCHAR
LANGUAGE SQL
AS
$$
DECLARE
  n_customers INTEGER; n_products INTEGER; n_orders INTEGER; n_items INTEGER;
BEGIN
  COPY INTO MEDALLION_DB.BRONZE.CUSTOMERS
    FROM (SELECT $1, $2, $3, $4, $5, $6, $7,
                 METADATA$FILENAME, METADATA$FILE_ROW_NUMBER, CURRENT_TIMESTAMP()
          FROM @MEDALLION_DB.BRONZE.RAW_STAGE)
    PATTERN = '.*customers.*[.]csv'
    FILE_FORMAT = (FORMAT_NAME = 'MEDALLION_DB.BRONZE.CSV_FORMAT');

  COPY INTO MEDALLION_DB.BRONZE.PRODUCTS
    FROM (SELECT $1, $2, $3, $4, $5,
                 METADATA$FILENAME, METADATA$FILE_ROW_NUMBER, CURRENT_TIMESTAMP()
          FROM @MEDALLION_DB.BRONZE.RAW_STAGE)
    PATTERN = '.*products.*[.]csv'
    FILE_FORMAT = (FORMAT_NAME = 'MEDALLION_DB.BRONZE.CSV_FORMAT');

  COPY INTO MEDALLION_DB.BRONZE.ORDERS
    FROM (SELECT $1, $2, $3, $4, $5,
                 METADATA$FILENAME, METADATA$FILE_ROW_NUMBER, CURRENT_TIMESTAMP()
          FROM @MEDALLION_DB.BRONZE.RAW_STAGE)
    PATTERN = '.*orders.*[.]csv'          -- matches orders.csv and orders_day2.csv
    FILE_FORMAT = (FORMAT_NAME = 'MEDALLION_DB.BRONZE.CSV_FORMAT');

  COPY INTO MEDALLION_DB.BRONZE.ORDER_ITEMS
    FROM (SELECT $1, $2, $3, $4, $5,
                 METADATA$FILENAME, METADATA$FILE_ROW_NUMBER, CURRENT_TIMESTAMP()
          FROM @MEDALLION_DB.BRONZE.RAW_STAGE)
    PATTERN = '.*order_items.*[.]csv'
    FILE_FORMAT = (FORMAT_NAME = 'MEDALLION_DB.BRONZE.CSV_FORMAT');

  SELECT COUNT(*) INTO :n_customers FROM MEDALLION_DB.BRONZE.CUSTOMERS;
  SELECT COUNT(*) INTO :n_products  FROM MEDALLION_DB.BRONZE.PRODUCTS;
  SELECT COUNT(*) INTO :n_orders    FROM MEDALLION_DB.BRONZE.ORDERS;
  SELECT COUNT(*) INTO :n_items     FROM MEDALLION_DB.BRONZE.ORDER_ITEMS;

  RETURN 'Bronze rows -> customers: ' || n_customers || ', products: ' || n_products ||
         ', orders: ' || n_orders || ', order_items: ' || n_items;
END;
$$;

-- 4. Load!
CALL ORCHESTRATION.SP_LOAD_BRONZE();
-- Expected: customers: 51, products: 20, orders: 200, order_items: 515

-- 5. Look at the raw data. Notice the messy values Silver will fix.
SELECT * FROM BRONZE.CUSTOMERS WHERE customer_id IN ('6','7','8','9','10') ORDER BY customer_id;
SELECT DISTINCT status FROM BRONZE.ORDERS;          -- Completed / COMPLETED / 'Shipped ' ...

-- 6. Load history: which file, how many rows, any errors
SELECT file_name, table_name, row_count, status, last_load_time
FROM TABLE(INFORMATION_SCHEMA.COPY_HISTORY(
       TABLE_NAME => 'MEDALLION_DB.BRONZE.ORDERS',
       START_TIME => DATEADD(hour, -2, CURRENT_TIMESTAMP())));

-- 7. Run it again: nothing new is loaded (row counts stay the same)
CALL ORCHESTRATION.SP_LOAD_BRONZE();

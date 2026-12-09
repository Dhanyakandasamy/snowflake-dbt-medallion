-- =====================================================================
-- 02_bronze_stage_and_tables.sql  —  the landing zone for raw files
-- =====================================================================
USE ROLE MEDALLION_ROLE;
USE WAREHOUSE MEDALLION_WH;
USE SCHEMA MEDALLION_DB.BRONZE;

-- 1. File format: tells Snowflake HOW to read the CSV files
CREATE OR REPLACE FILE FORMAT CSV_FORMAT
  TYPE                         = CSV
  SKIP_HEADER                  = 1
  FIELD_OPTIONALLY_ENCLOSED_BY = '"'     -- values like "2,499.00" contain a comma
  EMPTY_FIELD_AS_NULL          = TRUE
  NULL_IF                      = ('', 'NULL', 'null')
  TRIM_SPACE                   = FALSE;  -- keep the mess! Silver will clean it.

-- 2. Internal stage: a folder inside Snowflake where you upload files
CREATE STAGE IF NOT EXISTS RAW_STAGE
  FILE_FORMAT = CSV_FORMAT
  DIRECTORY   = (ENABLE = TRUE)          -- lets you browse files in Snowsight
  COMMENT     = 'Upload the CSV files from data/day1 and data/day2 here';

-- 3. Bronze tables.
--    Every business column is VARCHAR, so a bad value can never break the load.
--    The 3 columns starting with "_" are audit columns, filled during COPY INTO.
CREATE TABLE IF NOT EXISTS CUSTOMERS (
  customer_id VARCHAR, first_name VARCHAR, last_name VARCHAR, email VARCHAR,
  city VARCHAR, country VARCHAR, signup_date VARCHAR,
  _source_file VARCHAR, _source_row_number NUMBER, _loaded_at TIMESTAMP_LTZ
);

CREATE TABLE IF NOT EXISTS PRODUCTS (
  product_id VARCHAR, product_name VARCHAR, category VARCHAR, unit_price VARCHAR, is_active VARCHAR,
  _source_file VARCHAR, _source_row_number NUMBER, _loaded_at TIMESTAMP_LTZ
);

CREATE TABLE IF NOT EXISTS ORDERS (
  order_id VARCHAR, customer_id VARCHAR, order_date VARCHAR, status VARCHAR, updated_at VARCHAR,
  _source_file VARCHAR, _source_row_number NUMBER, _loaded_at TIMESTAMP_LTZ
);

CREATE TABLE IF NOT EXISTS ORDER_ITEMS (
  order_item_id VARCHAR, order_id VARCHAR, product_id VARCHAR, quantity VARCHAR, unit_price VARCHAR,
  _source_file VARCHAR, _source_row_number NUMBER, _loaded_at TIMESTAMP_LTZ
);

SHOW TABLES IN SCHEMA MEDALLION_DB.BRONZE;

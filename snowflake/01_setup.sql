-- =====================================================================
-- 01_setup.sql  —  role, warehouse, database and the medallion schemas
-- Run as ACCOUNTADMIN, top to bottom ("Run All"). Safe to re-run.
-- =====================================================================
USE ROLE ACCOUNTADMIN;

-- 1. A dedicated role that will OWN everything in this project
CREATE ROLE IF NOT EXISTS MEDALLION_ROLE;
GRANT ROLE MEDALLION_ROLE TO ROLE SYSADMIN;          -- best practice: roll custom roles up to SYSADMIN

-- Give the role to YOU. (Quoted name, so it works even if your username has
-- lower-case letters, dots or @ in it.)
BEGIN
  LET stmt VARCHAR := 'GRANT ROLE MEDALLION_ROLE TO USER "' || CURRENT_USER() || '"';
  EXECUTE IMMEDIATE :stmt;
  RETURN 'Granted MEDALLION_ROLE to ' || CURRENT_USER();
END;

-- 2. Compute. XSMALL + auto-suspend after 60s keeps trial credits safe.
CREATE WAREHOUSE IF NOT EXISTS MEDALLION_WH
  WAREHOUSE_SIZE      = 'XSMALL'
  AUTO_SUSPEND        = 60
  AUTO_RESUME         = TRUE
  INITIALLY_SUSPENDED = TRUE
  COMMENT = 'Compute for the medallion ETL learning project';
GRANT USAGE, OPERATE ON WAREHOUSE MEDALLION_WH TO ROLE MEDALLION_ROLE;

-- 3. Account-level rights the role needs
GRANT CREATE DATABASE ON ACCOUNT TO ROLE MEDALLION_ROLE;   -- to create MEDALLION_DB below
GRANT EXECUTE TASK    ON ACCOUNT TO ROLE MEDALLION_ROLE;   -- to run scheduled tasks (step 10)

-- 4. Switch to the project role, so the role owns the database and everything in it
USE ROLE MEDALLION_ROLE;
USE WAREHOUSE MEDALLION_WH;

CREATE DATABASE IF NOT EXISTS MEDALLION_DB COMMENT = 'Medallion architecture: Bronze -> Silver -> Gold';

CREATE SCHEMA IF NOT EXISTS MEDALLION_DB.BRONZE        COMMENT = 'Raw data, loaded as-is from files (all VARCHAR)';
CREATE SCHEMA IF NOT EXISTS MEDALLION_DB.SILVER        COMMENT = 'Cleaned, typed, de-duplicated data (built by dbt, prod)';
CREATE SCHEMA IF NOT EXISTS MEDALLION_DB.GOLD          COMMENT = 'Business-ready star schema (built by dbt, prod)';
CREATE SCHEMA IF NOT EXISTS MEDALLION_DB.ORCHESTRATION COMMENT = 'Procedures, tasks and the deployed dbt project';
-- dbt creates DEV_SILVER and DEV_GOLD by itself when you run the dev target.

-- 5. Check
SHOW SCHEMAS IN DATABASE MEDALLION_DB;

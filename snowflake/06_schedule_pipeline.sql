-- =====================================================================
-- 06_schedule_pipeline.sql  —  run the whole pipeline every day
--   TASK_LOAD_BRONZE (06:00 IST)  ->  TASK_DBT_BUILD (dbt build --target prod)
-- Before running: deploy the dbt project as MEDALLION_DB.ORCHESTRATION.MEDALLION_DBT_PROJECT
-- =====================================================================
USE ROLE MEDALLION_ROLE;
USE WAREHOUSE MEDALLION_WH;
USE SCHEMA MEDALLION_DB.ORCHESTRATION;

SHOW DBT PROJECTS IN SCHEMA MEDALLION_DB.ORCHESTRATION;   -- should list MEDALLION_DBT_PROJECT

-- 1. Root task: load new files into Bronze every day at 6 AM India time
CREATE OR REPLACE TASK TASK_LOAD_BRONZE
  WAREHOUSE = MEDALLION_WH
  SCHEDULE  = 'USING CRON 0 6 * * * Asia/Kolkata'
AS
  CALL MEDALLION_DB.ORCHESTRATION.SP_LOAD_BRONZE();

-- 2. Child task: after the load, build Silver + Gold and run all tests (prod target)
--    (must live in the same schema as the dbt project object, and needs a warehouse)
CREATE OR REPLACE TASK TASK_DBT_BUILD
  WAREHOUSE = MEDALLION_WH
  AFTER TASK_LOAD_BRONZE
AS
  EXECUTE DBT PROJECT MEDALLION_DB.ORCHESTRATION.MEDALLION_DBT_PROJECT ARGS = 'build --target prod';

-- 3. Turn them on: children first, then the root
ALTER TASK TASK_DBT_BUILD   RESUME;
ALTER TASK TASK_LOAD_BRONZE RESUME;

-- 4. Don't wait until tomorrow: run the chain once now
EXECUTE TASK TASK_LOAD_BRONZE;

-- 5. Watch it (re-run after a minute or two). STATE goes SCHEDULED -> EXECUTING -> SUCCEEDED
SELECT name, state, error_message, scheduled_time, completed_time
FROM TABLE(MEDALLION_DB.INFORMATION_SCHEMA.TASK_HISTORY())
ORDER BY scheduled_time DESC
LIMIT 10;

-- 6. Prod results
SELECT COUNT(*) FROM MEDALLION_DB.GOLD.FCT_SALES;
SELECT * FROM MEDALLION_DB.GOLD.DIM_CUSTOMERS ORDER BY lifetime_revenue DESC LIMIT 10;

-- ---------------------------------------------------------------------
-- When you finish practising (saves trial credits): root first, then child
-- ALTER TASK TASK_LOAD_BRONZE SUSPEND;
-- ALTER TASK TASK_DBT_BUILD   SUSPEND;

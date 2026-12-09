-- =====================================================================
-- 99_cleanup.sql  —  remove everything this project created
-- =====================================================================
USE ROLE ACCOUNTADMIN;

ALTER TASK IF EXISTS MEDALLION_DB.ORCHESTRATION.TASK_LOAD_BRONZE SUSPEND;
ALTER TASK IF EXISTS MEDALLION_DB.ORCHESTRATION.TASK_DBT_BUILD   SUSPEND;

DROP DATABASE  IF EXISTS MEDALLION_DB;      -- all schemas, tables, stage, tasks, dbt project
DROP WAREHOUSE IF EXISTS MEDALLION_WH;
DROP ROLE      IF EXISTS MEDALLION_ROLE;

-- Only drop the integration if no other project uses it:
-- DROP API INTEGRATION IF EXISTS GITHUB_API_INTEGRATION;

-- Your Workspace lives in your personal space: delete it from Projects > Workspaces.

-- =====================================================================
-- 07_connect_claude.sql  —  let Claude query MEDALLION_DB (read-only)
-- Run AFTER 01_setup.sql. Run as ACCOUNTADMIN, top to bottom.
-- Then add the connector in Claude (see README, "Connect Snowflake to Claude").
-- =====================================================================
USE ROLE ACCOUNTADMIN;

-- 1. Let the project role use Cortex features (needed by the SQL tool)
GRANT DATABASE ROLE SNOWFLAKE.CORTEX_USER TO ROLE MEDALLION_ROLE;

-- 2. Claude's session runs as your DEFAULT role -> make it the project role, not ACCOUNTADMIN
--    (In Snowsight you can still switch to ACCOUNTADMIN from the role menu.)
BEGIN
  LET stmt VARCHAR := 'ALTER USER "' || CURRENT_USER() || '" SET DEFAULT_ROLE = MEDALLION_ROLE, DEFAULT_WAREHOUSE = MEDALLION_WH';
  EXECUTE IMMEDIATE :stmt;
  RETURN 'Default role is now MEDALLION_ROLE for ' || CURRENT_USER();
END;

-- 3. The MCP server: one tool that runs READ-ONLY SQL
USE ROLE MEDALLION_ROLE;
CREATE OR REPLACE MCP SERVER MEDALLION_DB.ORCHESTRATION.CLAUDE_MCP
  FROM SPECIFICATION $$
  tools:
    - title: "Run read-only SQL"
      name: "run_sql"
      type: "SYSTEM_EXECUTE_SQL"
      description: "Runs read-only SQL queries against MEDALLION_DB."
      config:
        read_only: true
        query_timeout: 120
        warehouse: "MEDALLION_WH"
  $$;

-- 4. OAuth integration so Claude can sign in as you
USE ROLE ACCOUNTADMIN;
CREATE OR REPLACE SECURITY INTEGRATION CLAUDE_MCP_OAUTH
  TYPE = OAUTH
  OAUTH_CLIENT = CUSTOM
  ENABLED = TRUE
  OAUTH_CLIENT_TYPE = 'CONFIDENTIAL'
  OAUTH_REDIRECT_URI = 'https://claude.ai/api/mcp/auth_callback'
  OAUTH_USE_SECONDARY_ROLES = NONE
  ALLOWED_ROLES_LIST = ('MEDALLION_ROLE');

-- 5. Copy OAUTH_CLIENT_ID and OAUTH_CLIENT_SECRET from the result. Keep the secret private.
SELECT SYSTEM$SHOW_OAUTH_CLIENT_SECRETS('CLAUDE_MCP_OAUTH');

-- 6. Your connector URL is:
--    https://<account_url>/api/v2/databases/MEDALLION_DB/schemas/ORCHESTRATION/mcp-servers/CLAUDE_MCP
--    <account_url> = Snowsight > your name (bottom left) > Account > View account details
--    e.g. abcdefg-xy12345.snowflakecomputing.com  (underscores -> hyphens)

-- To remove later:
-- DROP SECURITY INTEGRATION IF EXISTS CLAUDE_MCP_OAUTH;
-- DROP MCP SERVER IF EXISTS MEDALLION_DB.ORCHESTRATION.CLAUDE_MCP;

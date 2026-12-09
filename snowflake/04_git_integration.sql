-- =====================================================================
-- 04_git_integration.sql  —  let Snowflake read your GitHub repos
-- Needs ACCOUNTADMIN (integrations are account-level objects).
-- =====================================================================
USE ROLE ACCOUNTADMIN;

-- IF NOT EXISTS: if you already created this in an earlier project, it's reused.
CREATE API INTEGRATION IF NOT EXISTS GITHUB_API_INTEGRATION
  API_PROVIDER         = git_https_api
  API_ALLOWED_PREFIXES = ('https://github.com/Dhanyakandasamy')
  ENABLED              = TRUE
  COMMENT              = 'Read-only access to public repos of github.com/Dhanyakandasamy';

GRANT USAGE ON INTEGRATION GITHUB_API_INTEGRATION TO ROLE MEDALLION_ROLE;

SHOW API INTEGRATIONS LIKE 'GITHUB%';

-- =====================================================================================
-- Streamlit team roles, DEV account (BL35257-BI_GROUP_DEV). Run by an admin, once per team.
-- Teams: FINANCE, COMERCIAL. A new team = copy one block and replace the team name
-- (and add the team to config/teams.yml with a feature/platform-... PR).
--
--   AZ-SF-<TEAM>-STREAMLIT-DEPLOYER   CI/CD only: owns schema DB_STREAMLIT.<TEAM> (managed access) and its apps
--   AZ-SF-<TEAM>-STREAMLIT-DEVELOPER  engineers: Git workspace, Run in Snowsight, CoCo skill, open the team apps
--   Hierarchy: DEPLOYER -> DEVELOPER (-> the team analyst role, for the data)
--
-- AZ-SF-* roles normally come from Entra ID (SCIM). If so, skip the CREATE ROLE lines.
-- Role names have '-': always quote them.
-- =====================================================================================

-- ---------------------------------------------------------------------------- FINANCE
USE ROLE USERADMIN;
CREATE ROLE IF NOT EXISTS "AZ-SF-FINANCE-STREAMLIT-DEPLOYER"  COMMENT = 'CI/CD Streamlit FINANCE: owner of DB_STREAMLIT.FINANCE';
CREATE ROLE IF NOT EXISTS "AZ-SF-FINANCE-STREAMLIT-DEVELOPER" COMMENT = 'Streamlit FINANCE (DEV)';

USE ROLE SECURITYADMIN;
-- Hierarchy
GRANT ROLE "AZ-SF-FINANCE-STREAMLIT-DEVELOPER" TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEPLOYER";
-- GRANT ROLE "<FINANCE analyst role>" TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEVELOPER";   -- data the apps read
GRANT ROLE "AZ-SF-FINANCE-STREAMLIT-DEPLOYER" TO ROLE "AZ-SF-BIGROUP-DBA";

-- DEVELOPER
GRANT USAGE ON DATABASE DB_STREAMLIT                TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEVELOPER";
GRANT USAGE ON WAREHOUSE VWH_STREAMLIT              TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEVELOPER";
GRANT USAGE ON COMPUTE POOL SYSTEM_COMPUTE_POOL_CPU TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEVELOPER";   -- Run in Snowsight
GRANT USAGE ON INTEGRATION GIT_GITHUB               TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEVELOPER";   -- Git workspaces
GRANT ROLE STREAMLIT_APP_STANDARDS_SKILL_DEV        TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEVELOPER";   -- CoCo skill
-- Default role of each developer = their DEVELOPER role (otherwise Run in Snowsight uses PUBLIC):
-- ALTER USER "<user>" SET DEFAULT_ROLE = "AZ-SF-FINANCE-STREAMLIT-DEVELOPER";

-- DEPLOYER: creates its schema (managed access) on the first deploy and owns its apps
GRANT USAGE ON DATABASE DB_STREAMLIT                TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEPLOYER";
GRANT CREATE SCHEMA ON DATABASE DB_STREAMLIT        TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEPLOYER";
GRANT USAGE ON COMPUTE POOL SYSTEM_COMPUTE_POOL_CPU TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEPLOYER";
GRANT ROLE "AZ-SF-FINANCE-STREAMLIT-DEPLOYER"        TO USER SVC_STREAMLIT_CICD_DEV;

-- DEPLOYER caller grants (restricted caller's rights apps), given by the admin when the role is
-- created. Needs MANAGE CALLER GRANTS (ACCOUNTADMIN). A caller grant gives no access by itself:
-- it is the MAXIMUM the app can use of the VIEWER's own privileges. Scope agreed with the data owner.
USE ROLE ACCOUNTADMIN;
GRANT CALLER USAGE ON WAREHOUSE VWH_STREAMLIT TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEPLOYER";
-- DEV: demo data (schema created by the Demo data workflow: run this line after it). Add the team's data:
GRANT CALLER DATA READ ON SCHEMA DB_STREAMLIT.DEMO_DATA TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEPLOYER";
-- GRANT CALLER DATA READ ON DATABASE <FINANCE data database> TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEPLOYER";

-- ---------------------------------------------------------------------------- COMERCIAL
USE ROLE USERADMIN;
CREATE ROLE IF NOT EXISTS "AZ-SF-COMERCIAL-STREAMLIT-DEPLOYER"  COMMENT = 'CI/CD Streamlit COMERCIAL: owner of DB_STREAMLIT.COMERCIAL';
CREATE ROLE IF NOT EXISTS "AZ-SF-COMERCIAL-STREAMLIT-DEVELOPER" COMMENT = 'Streamlit COMERCIAL (DEV)';

USE ROLE SECURITYADMIN;
-- Hierarchy
GRANT ROLE "AZ-SF-COMERCIAL-STREAMLIT-DEVELOPER" TO ROLE "AZ-SF-COMERCIAL-STREAMLIT-DEPLOYER";
-- GRANT ROLE "<COMERCIAL analyst role>" TO ROLE "AZ-SF-COMERCIAL-STREAMLIT-DEVELOPER";   -- data the apps read
GRANT ROLE "AZ-SF-COMERCIAL-STREAMLIT-DEPLOYER" TO ROLE "AZ-SF-BIGROUP-DBA";

-- DEVELOPER
GRANT USAGE ON DATABASE DB_STREAMLIT                TO ROLE "AZ-SF-COMERCIAL-STREAMLIT-DEVELOPER";
GRANT USAGE ON WAREHOUSE VWH_STREAMLIT              TO ROLE "AZ-SF-COMERCIAL-STREAMLIT-DEVELOPER";
GRANT USAGE ON COMPUTE POOL SYSTEM_COMPUTE_POOL_CPU TO ROLE "AZ-SF-COMERCIAL-STREAMLIT-DEVELOPER";   -- Run in Snowsight
GRANT USAGE ON INTEGRATION GIT_GITHUB               TO ROLE "AZ-SF-COMERCIAL-STREAMLIT-DEVELOPER";   -- Git workspaces
GRANT ROLE STREAMLIT_APP_STANDARDS_SKILL_DEV        TO ROLE "AZ-SF-COMERCIAL-STREAMLIT-DEVELOPER";   -- CoCo skill
-- Default role of each developer = their DEVELOPER role (otherwise Run in Snowsight uses PUBLIC):
-- ALTER USER "<user>" SET DEFAULT_ROLE = "AZ-SF-COMERCIAL-STREAMLIT-DEVELOPER";

-- DEPLOYER: creates its schema (managed access) on the first deploy and owns its apps
GRANT USAGE ON DATABASE DB_STREAMLIT                TO ROLE "AZ-SF-COMERCIAL-STREAMLIT-DEPLOYER";
GRANT CREATE SCHEMA ON DATABASE DB_STREAMLIT        TO ROLE "AZ-SF-COMERCIAL-STREAMLIT-DEPLOYER";
GRANT USAGE ON COMPUTE POOL SYSTEM_COMPUTE_POOL_CPU TO ROLE "AZ-SF-COMERCIAL-STREAMLIT-DEPLOYER";
GRANT ROLE "AZ-SF-COMERCIAL-STREAMLIT-DEPLOYER"        TO USER SVC_STREAMLIT_CICD_DEV;

-- DEPLOYER caller grants (restricted caller's rights apps), given by the admin when the role is
-- created. Needs MANAGE CALLER GRANTS (ACCOUNTADMIN). A caller grant gives no access by itself:
-- it is the MAXIMUM the app can use of the VIEWER's own privileges. Scope agreed with the data owner.
USE ROLE ACCOUNTADMIN;
GRANT CALLER USAGE ON WAREHOUSE VWH_STREAMLIT TO ROLE "AZ-SF-COMERCIAL-STREAMLIT-DEPLOYER";
-- DEV: demo data (schema created by the Demo data workflow: run this line after it). Add the team's data:
GRANT CALLER DATA READ ON SCHEMA DB_STREAMLIT.DEMO_DATA TO ROLE "AZ-SF-COMERCIAL-STREAMLIT-DEPLOYER";
-- GRANT CALLER DATA READ ON DATABASE <COMERCIAL data database> TO ROLE "AZ-SF-COMERCIAL-STREAMLIT-DEPLOYER";

-- Check
SHOW SCHEMAS IN DATABASE DB_STREAMLIT;   -- team schemas: options MANAGED ACCESS, owner = the team DEPLOYER (after the first deploy)

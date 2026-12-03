-- Restricted caller's rights for FINANCE Streamlit apps (DEV). Run by the admin.
-- Needs the account privilege MANAGE CALLER GRANTS (ACCOUNTADMIN has it) and a privilege on each object.
--
-- A caller grant gives no access by itself: it is the MAXIMUM the app can use of the VIEWER's
-- own privileges. The viewer still needs their own USAGE/SELECT (e.g. through their analyst role).
-- Scope agreed with the data owner: only DB_STREAMLIT.DEMO_DATA (read only).
-- Granted to the role that OWNS the apps: the team DEPLOYER.

USE ROLE ACCOUNTADMIN;

GRANT CALLER USAGE ON WAREHOUSE VWH_STREAMLIT                 TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEPLOYER";
GRANT CALLER USAGE ON DATABASE DB_STREAMLIT                   TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEPLOYER";
GRANT CALLER USAGE ON SCHEMA DB_STREAMLIT.DEMO_DATA           TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEPLOYER";
GRANT INHERITED CALLER SELECT ON ALL TABLES IN SCHEMA DB_STREAMLIT.DEMO_DATA TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEPLOYER";
GRANT INHERITED CALLER SELECT ON ALL VIEWS  IN SCHEMA DB_STREAMLIT.DEMO_DATA TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEPLOYER";

-- Check (the CI/CD checks the warehouse one on every caller's rights deploy)
SHOW CALLER GRANTS TO ROLE "AZ-SF-FINANCE-STREAMLIT-DEPLOYER";

-- =====================================================================================
-- Streamlit CI/CD - platform setup, PRD account (BL35257-BI_GROUP). Run ONCE by an admin (ACCOUNTADMIN).
-- Before running: replace <GITHUB_OIDC_SUBJECT_PRD> (see docs/GUIA_DESPLIEGUE_ES.md, section 4.3).
-- Idempotent: it can be run again.
-- =====================================================================================
USE ROLE ACCOUNTADMIN;

-- 1. Warehouse and database for the apps (skip CREATE if they already exist)
CREATE WAREHOUSE IF NOT EXISTS VWH_STREAMLIT
  WAREHOUSE_SIZE = XSMALL AUTO_SUSPEND = 60 AUTO_RESUME = TRUE INITIALLY_SUSPENDED = TRUE
  COMMENT = 'Streamlit apps: queries';
CREATE DATABASE IF NOT EXISTS DB_STREAMLIT COMMENT = 'Streamlit apps deployed by the CI/CD (one schema per team)';

-- 2. Platform role of the CI/CD: owns DB_STREAMLIT
CREATE ROLE IF NOT EXISTS STREAMLIT_CICD_PRD COMMENT = 'CI/CD Streamlit (GitHub Actions) - platform role';
GRANT OWNERSHIP ON DATABASE DB_STREAMLIT TO ROLE STREAMLIT_CICD_PRD COPY CURRENT GRANTS;
GRANT USAGE ON WAREHOUSE VWH_STREAMLIT TO ROLE STREAMLIT_CICD_PRD;
GRANT USAGE ON COMPUTE POOL SYSTEM_COMPUTE_POOL_CPU TO ROLE STREAMLIT_CICD_PRD;
GRANT ROLE STREAMLIT_CICD_PRD TO ROLE "AZ-SF-BIGROUP-DBA";

-- 3. Service user for GitHub Actions: Workload Identity Federation (OIDC). No password, no key.
--    It only accepts tokens from the repo and GitHub environment in SUBJECT.
CREATE USER IF NOT EXISTS SVC_STREAMLIT_CICD_PRD
  TYPE = SERVICE
  DEFAULT_ROLE = STREAMLIT_CICD_PRD
  DEFAULT_WAREHOUSE = VWH_STREAMLIT
  WORKLOAD_IDENTITY = (
    TYPE = OIDC
    ISSUER = 'https://token.actions.githubusercontent.com'
    SUBJECT = '<GITHUB_OIDC_SUBJECT_PRD>')
  COMMENT = 'GitHub Actions - CI/CD Streamlit (PRD)';
GRANT ROLE STREAMLIT_CICD_PRD TO USER SVC_STREAMLIT_CICD_PRD;

-- 4. Network: only GitHub Actions runners can use this user (Snowflake-managed rule)
CREATE NETWORK POLICY IF NOT EXISTS NP_GITHUB_ACTIONS
  ALLOWED_NETWORK_RULE_LIST = ('SNOWFLAKE.NETWORK_SECURITY.GITHUBACTIONS_GLOBAL')
  COMMENT = 'GitHub Actions runners -> CI/CD service users';
ALTER USER SVC_STREAMLIT_CICD_PRD SET NETWORK_POLICY = NP_GITHUB_ACTIONS;

-- Check
DESC USER SVC_STREAMLIT_CICD_PRD;
SHOW GRANTS TO ROLE STREAMLIT_CICD_PRD;

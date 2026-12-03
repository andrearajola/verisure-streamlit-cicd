-- =====================================================================================
-- Streamlit CI/CD - platform setup, DEV account (BL35257-BI_GROUP_DEV). Run ONCE by an admin (ACCOUNTADMIN).
-- Before running: replace <GITHUB_OIDC_SUBJECT_DEV> (see docs/GUIA_DESPLIEGUE_ES.md, section 4.3).
-- Idempotent: it can be run again.
-- =====================================================================================
USE ROLE ACCOUNTADMIN;

-- 1. Warehouse and database for the apps (skip CREATE if they already exist)
CREATE WAREHOUSE IF NOT EXISTS VWH_STREAMLIT
  WAREHOUSE_SIZE = XSMALL AUTO_SUSPEND = 60 AUTO_RESUME = TRUE INITIALLY_SUSPENDED = TRUE
  COMMENT = 'Streamlit apps: queries';
CREATE DATABASE IF NOT EXISTS DB_STREAMLIT COMMENT = 'Streamlit apps deployed by the CI/CD (one schema per team)';

-- 2. Platform role of the CI/CD: owns DB_STREAMLIT and publishes the skills
CREATE ROLE IF NOT EXISTS STREAMLIT_CICD_DEV COMMENT = 'CI/CD Streamlit (GitHub Actions) - platform role';
GRANT OWNERSHIP ON DATABASE DB_STREAMLIT TO ROLE STREAMLIT_CICD_DEV COPY CURRENT GRANTS;
GRANT USAGE ON WAREHOUSE VWH_STREAMLIT TO ROLE STREAMLIT_CICD_DEV;
GRANT USAGE ON COMPUTE POOL SYSTEM_COMPUTE_POOL_CPU TO ROLE STREAMLIT_CICD_DEV;
GRANT ROLE STREAMLIT_CICD_DEV TO ROLE "AZ-SF-BIGROUP-DBA";

-- 3. Service user for GitHub Actions: Workload Identity Federation (OIDC). No password, no key.
--    It only accepts tokens from the repo and GitHub environment in SUBJECT.
CREATE USER IF NOT EXISTS SVC_STREAMLIT_CICD_DEV
  TYPE = SERVICE
  DEFAULT_ROLE = STREAMLIT_CICD_DEV
  DEFAULT_WAREHOUSE = VWH_STREAMLIT
  WORKLOAD_IDENTITY = (
    TYPE = OIDC
    ISSUER = 'https://token.actions.githubusercontent.com'
    SUBJECT = '<GITHUB_OIDC_SUBJECT_DEV>')
  COMMENT = 'GitHub Actions - CI/CD Streamlit (DEV)';
GRANT ROLE STREAMLIT_CICD_DEV TO USER SVC_STREAMLIT_CICD_DEV;

-- 4. Network: only GitHub Actions runners can use this user (Snowflake-managed rule)
CREATE NETWORK POLICY IF NOT EXISTS NP_GITHUB_ACTIONS
  ALLOWED_NETWORK_RULE_LIST = ('SNOWFLAKE.NETWORK_SECURITY.GITHUBACTIONS_GLOBAL')
  COMMENT = 'GitHub Actions runners -> CI/CD service users';
ALTER USER SVC_STREAMLIT_CICD_DEV SET NETWORK_POLICY = NP_GITHUB_ACTIONS;

-- 5. DEV only: what developers need to work in Snowsight
-- 5a. Git integration for Git workspaces (Snowflake GitHub App, OAuth: each developer signs in)
CREATE API INTEGRATION IF NOT EXISTS GIT_GITHUB
  API_PROVIDER = git_https_api
  API_ALLOWED_PREFIXES = ('https://github.com/<GITHUB_ORG>')
  API_USER_AUTHENTICATION = (TYPE = SNOWFLAKE_GITHUB_APP)
  ENABLED = TRUE
  COMMENT = 'Snowsight Git workspaces (verisure-streamlit-cicd)';

-- 5b. Skill CI/CD: release email and the skill reader role.
--     No ALLOWED_RECIPIENTS: the integration can email any user of the account with a VERIFIED email.
--     The CI/CD emails the users who hold the skill roles (reader role + DEVELOPER roles), so it
--     reads users and grants from ACCOUNT_USAGE (SECURITY_VIEWER, read-only).
CREATE NOTIFICATION INTEGRATION IF NOT EXISTS SKILLS_EMAIL_INT
  TYPE = EMAIL ENABLED = TRUE
  COMMENT = 'Skill CI/CD release emails';
GRANT USAGE ON INTEGRATION SKILLS_EMAIL_INT TO ROLE STREAMLIT_CICD_DEV;
GRANT DATABASE ROLE SNOWFLAKE.SECURITY_VIEWER TO ROLE STREAMLIT_CICD_DEV;
CREATE ROLE IF NOT EXISTS STREAMLIT_APP_STANDARDS_SKILL_DEV COMMENT = 'Can use the streamlit-app-standards skill (DEV)';
GRANT ROLE STREAMLIT_APP_STANDARDS_SKILL_DEV TO ROLE STREAMLIT_CICD_DEV;   -- the CI/CD grants READ on each new version

-- Check
DESC USER SVC_STREAMLIT_CICD_DEV;
SHOW GRANTS TO ROLE STREAMLIT_CICD_DEV;

# Qué ve cada usuario (FINANCE)

- **What:** shows the viewer's user and role, and sales per country read with the viewer's permissions.
- **Access model:** restricted caller's rights. Each viewer needs their own SELECT on the data;
  the owner role (team DEPLOYER) only has caller grants (snowflake/06_caller_grants.sql).
- **Data:** `DB_STREAMLIT.DEMO_DATA.SALES` (test data)
- **Contact:** andrea.rajola@external.verisure.com

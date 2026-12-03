# verisure-streamlit-cicd

CI/CD for Streamlit in Snowflake apps (container runtime, shared compute pool) and the CoCo skill
`streamlit-app-standards`, for Verisure.

| Environment | Snowflake account | Git branch | Deploy |
| --- | --- | --- | --- |
| DEV | `BL35257-BI_GROUP_DEV` | `dev` | on merge into `dev` |
| PRD | `BL35257-BI_GROUP` | `main` | on merge `dev` → `main`, after an approval in GitHub |

**Installation and operation guide (Spanish): [`docs/GUIA_DESPLIEGUE_ES.md`](docs/GUIA_DESPLIEGUE_ES.md).**

## How it works
1. A developer builds an app in `apps/<team>/<app_name>/` with CoCo and the skill
   `/streamlit-app-standards` (7 files: `streamlit_app.py`, `app.yml`, `snowflake.yml`, `pyproject.toml`,
   `requirements.txt`, `.streamlit/config.toml`, `README.md`), in a Snowsight Git workspace (Run) or in
   VS Code (F5). CoCo only writes files; it never deploys.
2. Pull request into `dev` from `feature/<team>-<description>` (or `fix/...`): GitHub runs the standards
   checklist, comments what failed and how to fix it, and **blocks the merge** on errors.
3. Merge into `dev`: GitHub logs in to Snowflake with OIDC (no secrets) and deploys only the changed apps
   to `DB_STREAMLIT.<TEAM>.<APP>` **as the team DEPLOYER role**, then verifies owner, schema (owner and
   managed access), compute pool, warehouse, runtime, commit, grants and (caller's rights) caller grants.
4. Pull request `dev` → `main`, merge, approval in the `prd` GitHub environment: same deploy in PRD.

## Roles (per team, in each account)
| Role | Who | What |
| --- | --- | --- |
| `AZ-SF-<TEAM>-STREAMLIT-DEPLOYER` | CI/CD only | owns schema `DB_STREAMLIT.<TEAM>` (managed access) and its apps; has the caller grants |
| `AZ-SF-<TEAM>-STREAMLIT-DEVELOPER` | engineers | DEV: Git workspace, Run, skill; both: open the team apps |
| `STREAMLIT_CICD_<ENV>` | CI/CD platform role | owns `DB_STREAMLIT`, publishes the skill (DEV) |

## Layout
| Path | What |
| --- | --- |
| `apps/<team>/<app>/` | the apps (developers) |
| `skills/streamlit-app-standards/` | the skill: `SKILL.md`, `standards.yml` (rules), checklist script |
| `config/teams.yml` | teams: folder, warehouse, `deploy_role`, viewer roles, allowed access models |
| `config/envs.yml` | environments: account, branch, database, compute pool |
| `ci/` | deploy and skill sync scripts, skill validation, unit tests |
| `.github/workflows/` | `pr-checks`, `deploy-apps`, `sync-skills` (DEV); manual: `connection-test`, `permissions-check`, `demo-data` |
| `snowflake/01_platform_<ENV>.sql` | one-time admin setup per account |
| `snowflake/02_team_roles_<ENV>.sql` | team roles (DEPLOYER/DEVELOPER, caller grants) per account |
| `snowflake/skills_setup.sql`, `snowflake/90_demo_data.sql` | skill objects (run by the CI/CD); test data |
| `snowflake/pilot/` | SQL run during the DEV pilot (history) |
| `demo/` | demo script and reference apps (never deployed) |
| `requirements-dev.txt`, `.vscode/` | local checklist and tests; Run and Debug → "Streamlit: run this app" (F5) |

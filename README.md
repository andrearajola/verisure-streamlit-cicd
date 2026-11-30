# verisure-streamlit-cicd

Streamlit (container runtime, compute pool) and CoCo skill CI/CD for the Verisure pilot.
Snowflake account: Verisure DEV (GitHub repo variable `SNOWFLAKE_ACCOUNT`), database `DB_STREAMLIT`.

## How it works
1. A developer builds an app in `apps/<team>/<app_name>/` with CoCo and the skill
   `/streamlit-app-standards` (7 files: `streamlit_app.py`, `app.yml`, `snowflake.yml`, `pyproject.toml`, `requirements.txt`,
   `.streamlit/config.toml`, `README.md`). The folder is a Snowsight Streamlit project, so the Git
   workspace shows **Run** (private development app); deploys only go through the CI/CD.
2. Pull request into `dev`: GitHub runs the standards checklist, posts a comment with what failed and
   how to fix it, and **blocks the merge** on errors (`app-checks`, `skill-checks`).
3. Merge into `dev`: GitHub logs in to Snowflake with OIDC (no secrets) and deploys only the changed apps
   to `DB_STREAMLIT.<TEAM>.<APP>`, then verifies owner, compute pool, warehouse, runtime and commit.

## Pilot setup
| | Value |
| --- | --- |
| Pipeline role (creates and owns the apps) | `STREAMLIT_CICD_DEV` |
| Service user (OIDC, GitHub environment `dev`) | `SVC_STREAMLIT_CICD_DEV` |
| Compute pool (shared by all apps) | `SYSTEM_COMPUTE_POOL_CPU` |
| Warehouse | `VWH_STREAMLIT` (per team in `config/teams.yml`) |
| PyPI access | no extra packages: empty `requirements.txt` + `pyproject.toml` with `dependencies = []`; every app has the Snowflake PyPI mirror `snowflake.snowpark.pypi_shared_repository` attached (no EAI) so the container can build its environment |
| Access model | owner's rights |

## Layout
| Path | What |
| --- | --- |
| `apps/<team>/<app>/` | the apps (developers) |
| `skills/streamlit-app-standards/` | the skill: `SKILL.md`, `standards.yml` (rules), checklist script |
| `config/teams.yml`, `config/envs.yml` | teams and environments |
| `ci/` | deploy script, skill validation, unit tests |
| `.github/workflows/` | `pr-checks`, `deploy-apps`, `demo-data` (manual), `connection-test` (manual) |
| `snowflake/00_admin_setup.sql` | one-time admin setup (already run) |
| `snowflake/90_demo_data.sql` | test data for the sample apps |
| `demo/DEMO.md`, `demo/reference/` | demo script (Snowsight + VS Code) and reference apps (`demo/reference/apps/`); never deployed |
| `requirements-dev.txt`, `.vscode/` | local checklist and tests in VS Code |

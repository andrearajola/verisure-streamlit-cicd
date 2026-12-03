# Guía de despliegue: CI/CD de Streamlit en Snowflake (Verisure)

Esta guía explica cómo instalar y usar el CI/CD de apps Streamlit en las cuentas de Verisure:

| Entorno | Cuenta Snowflake (organización `BL35257`) | Rama de Git | Cuándo se despliega |
| --- | --- | --- | --- |
| DEV | `BL35257-BI_GROUP_DEV` | `dev` | al hacer merge de una PR en `dev` |
| PRD | `BL35257-BI_GROUP` | `main` | al hacer merge de `dev` en `main`, tras una aprobación en GitHub |

Para quién es: el equipo de plataforma (instalación, sección 3 a 6) y los ingenieros de cada equipo
(cómo trabajar, sección 7).

---

## 1. Qué hace

1. **El ingeniero crea la app** con CoCo y la skill `streamlit-app-standards`, en Snowsight (Git workspace)
   o en VS Code. CoCo solo crea los ficheros: **nunca despliega**.
2. **La prueba**: en Snowsight con **Run** (app privada de desarrollo) o en VS Code con **F5** (en local).
3. **Push y Pull Request a `dev`**: GitHub pasa el checklist de estándares. Si hay errores, comenta en la PR
   qué falla y cómo arreglarlo, y **bloquea el merge**.
4. **Merge en `dev`**: GitHub entra en Snowflake DEV **sin contraseñas** (OIDC), vuelve a pasar el checklist,
   crea o actualiza solo las apps que han cambiado, **con el rol DEPLOYER del equipo**, y comprueba el resultado.
5. **PR de `dev` a `main` y merge**: alguien aprueba en GitHub y se despliega lo mismo en PRD.

Nadie despliega a mano. Lo que hay en `DB_STREAMLIT` siempre viene de una PR revisada.

## 2. Piezas

### 2.1 En Snowflake (cada cuenta)

| Objeto | Para qué |
| --- | --- |
| Base de datos `DB_STREAMLIT` | todas las apps. Un schema por equipo: `DB_STREAMLIT.FINANCE`, `DB_STREAMLIT.COMERCIAL` |
| Schema `DB_STREAMLIT.<EQUIPO>` | **managed access**. Su dueño es el DEPLOYER del equipo. Lo crea el CI/CD en el primer despliegue |
| Warehouse `VWH_STREAMLIT` | las consultas de las apps (el mismo que usa el dominio) |
| Compute pool `SYSTEM_COMPUTE_POOL_CPU` | donde corren las apps (runtime de contenedor, Python 3.11). Lo da Snowflake |
| Rol `STREAMLIT_CICD_<ENV>` | rol de plataforma del CI/CD: dueño de `DB_STREAMLIT`; en DEV publica la skill |
| Usuario `SVC_STREAMLIT_CICD_<ENV>` | usuario de servicio de GitHub Actions. Sin contraseña: OIDC (Workload Identity Federation) |
| Network policy `NP_GITHUB_ACTIONS` | ese usuario solo se puede usar desde GitHub Actions |
| Solo DEV: integración `GIT_GITHUB` | Git workspaces en Snowsight (app de GitHub de Snowflake, OAuth) |
| Solo DEV: integración `SKILLS_EMAIL_INT` y rol `STREAMLIT_APP_STANDARDS_SKILL_DEV` | aviso por email y acceso a cada versión nueva de la skill |

### 2.2 Roles por equipo (en cada cuenta)

| Rol | Quién lo usa | Qué puede hacer |
| --- | --- | --- |
| `AZ-SF-<EQUIPO>-STREAMLIT-DEPLOYER` | **solo el CI/CD** | dueño del schema del equipo y de sus apps; tiene los *caller grants* |
| `AZ-SF-<EQUIPO>-STREAMLIT-DEVELOPER` | ingenieros del equipo | DEV: Git workspace, Run, skill de CoCo. DEV y PRD: abrir las apps del equipo. **No puede crear apps** |
| rol analyst del equipo | usuarios de negocio | lee los datos; se le comparten apps concretas en `app.yml` (`viewers`) |

Jerarquía: `DEPLOYER` → hereda `DEVELOPER` → hereda el rol analyst del equipo. Todo cuelga de `AZ-SF-BIGROUP-DBA`.

### 2.3 En GitHub

| Pieza | Para qué |
| --- | --- |
| Repositorio (este código) | apps, skill, reglas, CI/CD |
| Ramas `dev` (por defecto) y `main` | DEV y PRD |
| Entorno `dev` con variable `SNOWFLAKE_ACCOUNT = BL35257-BI_GROUP_DEV` | despliegues a DEV |
| Entorno `prd` con variable `SNOWFLAKE_ACCOUNT = BL35257-BI_GROUP` y **revisores obligatorios** | despliegues a PRD, tras aprobación |
| Protección de ramas `dev` y `main` | sin push directo; checks `app-checks` y `skill-checks` obligatorios |

### 2.4 Workflows (`.github/workflows/`)

| Workflow | Cuándo | Qué hace |
| --- | --- | --- |
| `pr-checks` | cada PR a `dev` o `main` | checklist de estándares + tests; comenta en la PR; bloquea si hay errores |
| `deploy-apps` | merge en `dev` (DEV) o `main` (PRD); también manual | despliega las apps cambiadas como el DEPLOYER del equipo y las verifica |
| `sync-skills` | merge en `dev` que cambia `skills/` | publica la nueva versión de la skill en DEV y avisa por email |
| `connection-test` | manual (dev o prd) | prueba el login OIDC y lo que ve el rol |
| `permissions-check` | manual (DEV) | comprueba la integración de email y el rol de la skill |
| `demo-data` | manual (DEV) | crea los datos de prueba `DB_STREAMLIT.DEMO_DATA` |

### 2.5 Ficheros de configuración

| Fichero | Qué contiene |
| --- | --- |
| `config/envs.yml` | por entorno: cuenta, rama, base de datos, compute pool, roles que ven todas las apps |
| `config/teams.yml` | por equipo: carpeta, warehouse, `deploy_role` (su DEPLOYER), `viewer_roles` (su DEVELOPER), modelos de acceso permitidos (`owner`, `caller`) |
| `skills/streamlit-app-standards/standards.yml` | las reglas del checklist (las mismas en CoCo y en la PR) |

---

## 3. Antes de empezar

- **Snowflake**: un administrador con `ACCOUNTADMIN` en cada cuenta (solo para la instalación).
- **GitHub**: una organización o cuenta de Verisure en github.com, y un administrador del repositorio.
- **Entra ID**: si los roles `AZ-SF-*` se crean desde Entra ID (SCIM), crear los grupos antes de la sección 5.
- **Correo de plataforma** para los avisos de la skill (DEV).

---

## 4. Instalación (una vez por cuenta)

Orden: **DEV primero**, probarlo, y después **PRD**.

### 4.1 Subir el código a GitHub

1. Crear el repositorio vacío en la organización de Verisure (por ejemplo `verisure-streamlit-cicd`).
2. Descomprimir el zip y subirlo:
   ```bash
   cd verisure-streamlit-cicd
   git init -b dev
   git add .
   git commit -m "Streamlit CI/CD: initial version"
   git remote add origin https://github.com/<ORG>/verisure-streamlit-cicd.git
   git push -u origin dev
   git checkout -b main && git push -u origin main && git checkout dev
   ```
3. En **Settings → General**, poner `dev` como rama por defecto.
4. En `.github/CODEOWNERS`, cambiar el usuario por el equipo de plataforma (por ejemplo `@<ORG>/plataforma-datos`).
5. En `config/envs.yml`, cambiar `dev.skill_notify` por el correo de plataforma (el mismo que se pone en
   `ALLOWED_RECIPIENTS` de la integración `SKILLS_EMAIL_INT`, sección 4.4).

### 4.2 Entornos de GitHub

En **Settings → Environments**:

| Entorno | Variable (`Environment variables`) | Ramas que pueden desplegar | Revisores |
| --- | --- | --- | --- |
| `dev` | `SNOWFLAKE_ACCOUNT` = `BL35257-BI_GROUP_DEV` | solo `dev` | no |
| `prd` | `SNOWFLAKE_ACCOUNT` = `BL35257-BI_GROUP` | solo `main` | **sí** (plataforma) |

En **Settings → Secrets and variables → Actions → Variables** crear también la variable del repositorio
`SNOWFLAKE_ACCOUNT` = `BL35257-BI_GROUP_DEV` (la usan los workflows manuales de DEV).

No hay secretos que guardar: el login es por OIDC.

Seguridad extra: el despliegue comprueba que la cuenta de la variable es la de `config/envs.yml`. Si el
entorno `prd` no tuviera su variable, no despliega en DEV por error: se para con un mensaje claro.

### 4.3 El "subject" de OIDC

Snowflake solo acepta tokens de GitHub de **este repositorio y este entorno**. El valor va en
`<GITHUB_OIDC_SUBJECT_DEV>` y `<GITHUB_OIDC_SUBJECT_PRD>` del SQL de la sección 4.4.

Formato:
```
repo:<ORG>@<ORG_ID>/<REPO>@<REPO_ID>:environment:dev
repo:<ORG>@<ORG_ID>/<REPO>@<REPO_ID>:environment:prd
```
Los ids numéricos salen de la API de GitHub:
```bash
curl -s https://api.github.com/repos/<ORG>/<REPO> | grep -E '"id"|"login"' | head -3
```
(el primer `id` es el del repositorio; el `id` dentro de `owner` es el de la organización).
Si GitHub envía el subject sin ids (`repo:<ORG>/<REPO>:environment:dev`), usar ese formato. Si el login
falla, el motivo está en Snowflake: Monitoring → Login History, usuario `SVC_STREAMLIT_CICD_<ENV>`.

### 4.4 Snowflake: plataforma

En cada cuenta, con `ACCOUNTADMIN`, ejecutar el fichero de su entorno **después** de sustituir los
marcadores `<...>`:

| Cuenta | Fichero | Marcadores |
| --- | --- | --- |
| `BL35257-BI_GROUP_DEV` | `snowflake/01_platform_DEV.sql` | `<GITHUB_OIDC_SUBJECT_DEV>`, `<GITHUB_ORG>`, `<email-plataforma@verisure.com>` |
| `BL35257-BI_GROUP` | `snowflake/01_platform_PRD.sql` | `<GITHUB_OIDC_SUBJECT_PRD>` |

Qué crea: warehouse `VWH_STREAMLIT` (si no existe), base de datos `DB_STREAMLIT`, rol `STREAMLIT_CICD_<ENV>`,
usuario de servicio con OIDC y su network policy. En DEV, además, la integración de Git, la de email y el rol
de la skill.

Si el warehouse o la base de datos ya existen con otro nombre, cambiar el nombre en el SQL, en
`config/envs.yml` y en `config/teams.yml`.

### 4.5 Probar el login

En GitHub → **Actions → Connection test → Run workflow** → `dev` (y después `prd`). Debe mostrar el usuario
`SVC_STREAMLIT_CICD_<ENV>`, el rol `STREAMLIT_CICD_<ENV>` y la base de datos `DB_STREAMLIT`.

### 4.6 Protección de ramas

En **Settings → Branches** (o *Rulesets*), para `dev` y para `main`:
- Require a pull request before merging.
- Require status checks to pass: **`app-checks`** y **`skill-checks`**.
- Sin force push.
- En `main`, solo se aceptan PRs que vienen de `dev` (lo comprueba también el checklist, regla BR001).

---

## 5. Dar de alta un equipo

Ejemplo: FINANCE y COMERCIAL ya están preparados.

### 5.1 Snowflake (administrador, en cada cuenta)

Ejecutar `snowflake/02_team_roles_DEV.sql` en DEV y `snowflake/02_team_roles_PRD.sql` en PRD.
Por cada equipo:

1. Crea `AZ-SF-<EQUIPO>-STREAMLIT-DEPLOYER` y `AZ-SF-<EQUIPO>-STREAMLIT-DEVELOPER` (saltar si vienen de Entra ID).
2. Jerarquía: DEPLOYER → DEVELOPER (→ rol analyst del equipo: completar la línea comentada).
3. DEVELOPER: uso de la base de datos y del warehouse. En DEV también compute pool (Run), Git y la skill.
4. DEPLOYER: crear schemas en `DB_STREAMLIT`, compute pool, y se da al usuario de servicio.
5. **Caller grants del DEPLOYER** (al crear el rol). Hacen falta para apps con *caller's rights*:
   ```sql
   GRANT CALLER USAGE ON WAREHOUSE VWH_STREAMLIT TO ROLE "AZ-SF-<EQUIPO>-STREAMLIT-DEPLOYER";
   GRANT CALLER DATA READ ON DATABASE <base de datos del equipo> TO ROLE "AZ-SF-<EQUIPO>-STREAMLIT-DEPLOYER";
   ```
   El alcance (`ON DATABASE` / `ON SCHEMA`) lo decide el dueño de los datos. Nunca `ON ACCOUNT`.
   En DEV, la línea de `DB_STREAMLIT.DEMO_DATA` necesita que el schema exista: ejecutarla después del
   workflow *Demo data* (sección 6), o quitarla si no se usan datos de prueba.

Además, cada ingeniero necesita:
- el rol DEVELOPER de su equipo (por Entra ID o `GRANT ROLE ... TO USER`);
- en DEV, **ese rol como rol por defecto** (`ALTER USER ... SET DEFAULT_ROLE`). Si no, **Run** en Snowsight
  usa `PUBLIC` y falla con "Database 'DB_STREAMLIT' does not exist or not authorized".

### 5.2 Repositorio (PR de plataforma)

En una rama `feature/platform-alta-<equipo>`, añadir el equipo a `config/teams.yml`:
```yaml
NUEVO_EQUIPO:
  folder: nuevo_equipo                       # carpeta apps/nuevo_equipo/
  allowed_rights: [owner]                    # añadir caller si tiene caller grants
  warehouse: VWH_STREAMLIT
  viewer_roles: [AZ-SF-NUEVO_EQUIPO-STREAMLIT-DEVELOPER]
  deploy_role: AZ-SF-NUEVO_EQUIPO-STREAMLIT-DEPLOYER
```
y en `config/envs.yml` → `dev.skill_reader_roles`, su rol DEVELOPER. El checklist (regla CFG001) comprueba
que el `deploy_role` sigue el nombre correcto.

El schema del equipo **no se crea a mano**: lo crea el CI/CD en el primer despliegue, como el DEPLOYER y con
*managed access*.

---

## 6. Primer despliegue y paso a PRD

1. **Datos de prueba (opcional, DEV)**: Actions → *Demo data* → Run. Crea `DB_STREAMLIT.DEMO_DATA`.
2. **Skill (DEV)**: Actions → *Sync skills* → Run. Publica `DB_STREAMLIT.SKILLS_DEV.STREAMLIT_APP_STANDARDS`;
   los roles DEVELOPER la ven en CoCo (`/streamlit-app-standards`).
3. **Apps en DEV**: Actions → *Deploy Streamlit apps* → `dev`, app vacía (todas). Cada app sale en
   Snowsight → Projects → Streamlit, con dueño el DEPLOYER del equipo.
4. **PRD**: PR de `dev` a `main` → checks en verde → merge → en Actions, el despliegue espera **aprobación**
   (*Review deployments*) → aprobar → despliega en `BL35257-BI_GROUP`.

Después, cada merge despliega solo las apps que han cambiado. Si un despliegue falla, la app se queda en su
versión anterior.

Manual en cualquier momento: Actions → *Deploy Streamlit apps* → elegir entorno y, si se quiere, una app
(`apps/<equipo>/<app>`).

---

## 7. Cómo trabaja un ingeniero

Las ramas siempre salen de `dev` y se llaman `feature/<equipo>-<descripción>` (o `fix/<equipo>-<descripción>`),
en minúsculas y con guiones. Ejemplo: `feature/finance-ventas-mensuales`.

### 7.1 En Snowsight

1. Rol `AZ-SF-<EQUIPO>-STREAMLIT-DEVELOPER`.
2. **Projects → Workspaces → From Git repository**: URL del repositorio, integración `GIT_GITHUB`, **Sign in**
   con GitHub (una sola vez).
   - En GitHub, la app *snowflakedb* debe estar **instalada** en la organización con acceso al repositorio
     (Settings → Applications → Installed GitHub Apps). Si no, se puede hacer Pull pero no Push.
3. Rama `dev` → **Pull** → **Create branch** `feature/<equipo>-<descripción>` ("from dev").
4. CoCo: chat nuevo → escribir `/` → `streamlit-app-standards` → pedir la app, por ejemplo:
   ```
   Crea la app apps/finance/ventas_mensuales, título "Ventas mensuales", owner nombre@verisure.com.
   Datos: <BASE>.<SCHEMA>.<TABLA> (<COLUMNAS>). Un filtro de país y un gráfico de líneas por mes.
   ```
   CoCo crea 7 ficheros y pasa el checklist. No despliega.
5. Abrir `streamlit_app.py` → **Run**.
6. Changes → **Commit** → **Push**.
7. En GitHub: **Pull request** a `dev` → comentario **PASSED** → **Merge**.

### 7.2 En VS Code

Una vez: clonar el repositorio, crear el entorno de Python y la conexión de Snowflake.
```bash
git clone https://github.com/<ORG>/verisure-streamlit-cicd.git && cd verisure-streamlit-cicd
python3.11 -m venv .venv && source .venv/bin/activate
pip install -r requirements-dev.txt "streamlit>=1.50" "snowflake-snowpark-python[pandas]"
```
En `~/.snowflake/connections.toml`:
```toml
[VERISURE_DEV]
account = "BL35257-BI_GROUP_DEV"
user = "<USUARIO>@VERISURE.ES"
authenticator = "externalbrowser"
role = "AZ-SF-<EQUIPO>-STREAMLIT-DEVELOPER"
warehouse = "VWH_STREAMLIT"
database = "DB_STREAMLIT"
```
y en `~/.snowflake/config.toml`: `default_connection_name = "VERISURE_DEV"`.

Cada app:
1. `git checkout dev && git pull && git checkout -b feature/<equipo>-<descripción>`
2. CoCo con `/streamlit-app-standards` (igual que en Snowsight).
3. Probar: abrir `streamlit_app.py` → **Run and Debug** → *Streamlit: run this app* → **F5**
   (o `streamlit run apps/<equipo>/<app>/streamlit_app.py`).
4. Checklist en local:
   ```bash
   python skills/streamlit-app-standards/scripts/check_streamlit_app.py apps/<equipo>/<app> \
     --head-branch "$(git branch --show-current)" --base-branch dev
   ```
5. `git add apps/<equipo>/<app> && git commit -m "..." && git push -u origin <rama>` → PR a `dev`.

### 7.3 Si la PR falla

El comentario de la PR lista cada error con su regla y cómo arreglarlo. Arreglarlo en la **misma rama**
(o pedir a CoCo: "*Mi PR de apps/<equipo>/<app> ha fallado. Arréglalo y pasa el checklist.*") y volver a hacer
push: el mismo comentario se actualiza a PASSED.

Errores típicos que bloquea: `USE WAREHOUSE` o `USE ROLE` en el código (los pone el CI/CD),
`get_active_session()` (usar `st.connection("snowflake")`), paquetes en `requirements.txt` o `pyproject.toml`
(no hay acceso a PyPI), contraseñas o tokens en el código, rama mal nombrada.

---

## 8. Reglas de las apps (resumen)

Una app es una carpeta `apps/<equipo>/<app>/` con 7 ficheros:

| Fichero | Qué es |
| --- | --- |
| `streamlit_app.py` | el código |
| `app.yml` | nombre, título, responsable (`owner_email`), modelo de acceso (`rights`), `viewers` extra |
| `snowflake.yml` | proyecto de Snowsight (para **Run**); solo el destino `dev` |
| `pyproject.toml` | `dependencies = []` |
| `requirements.txt` | **vacío** (el runtime ya trae Streamlit, pandas y Snowpark) |
| `.streamlit/config.toml` | configuración de Streamlit |
| `README.md` | qué hace, datos que usa, contacto |

**Modelo de acceso**:
- `owner` (por defecto): la app lee con el rol DEPLOYER. Todos ven los mismos datos. Los usuarios solo
  necesitan acceso a la app.
- `caller` (*restricted caller's rights*): la app lee con el rol de quien la abre, así que RLS y masking se
  aplican a cada usuario. Necesita que el equipo tenga `caller` en `allowed_rights` y los *caller grants* del
  DEPLOYER (sección 5.1). Cada usuario necesita su propio SELECT sobre los datos.

**Compartir una app** con otro rol: añadirlo a `viewers` en `app.yml` (nunca con *Share* en Snowsight).

---

## 9. Problemas frecuentes

| Síntoma | Causa | Solución |
| --- | --- | --- |
| **Run**: "Failed to get the version of the Streamlit library" | el contenedor de desarrollo guardó una instalación fallida | Settings → cambiar cualquier ajuste → Save → dejarlo como estaba → Save → Run. Comprobar `requirements.txt` vacío y sin `uv.lock` |
| **Run**: "Database 'DB_STREAMLIT' does not exist… primary role PUBLIC" | el *preview* corre con el rol por defecto del usuario | Settings → *Preview executes as role* → rol DEVELOPER. Definitivo: `ALTER USER ... SET DEFAULT_ROLE` |
| Push desde Snowsight: "push is not permitted" | la app *snowflakedb* de GitHub no está instalada en la organización o el repositorio | instalarla (Installed GitHub Apps → Configure → acceso al repositorio) y volver a hacer Sign in |
| La PR se queda en "Waiting for status to be reported" | GitHub no lanzó el workflow | cerrar y volver a abrir la PR |
| Despliegue: "has no caller grant on warehouse" | app `caller` sin caller grants del DEPLOYER | ejecutar los caller grants (sección 5.1) y en Actions → *Re-run failed jobs* |
| Despliegue: "must deploy to account …" | el entorno de GitHub no tiene su variable `SNOWFLAKE_ACCOUNT` | ponerla en Settings → Environments (sección 4.2) |
| Despliegue a PRD no empieza | espera aprobación | Actions → el run → *Review deployments* → aprobar |
| CoCo no ve `/streamlit-app-standards` | el rol no es el DEVELOPER, o el chat se abrió antes de cambiar de rol | cambiar al rol DEVELOPER y abrir un chat nuevo |
| VS Code: "missing ScriptRunContext" | se ejecutó con Python en vez de Streamlit | usar F5 (*Streamlit: run this app*) o `streamlit run` |

---

## 10. Decisiones pendientes

- **Dónde viven las skills**: hoy en `DB_STREAMLIT.SKILLS_DEV`. Propuesta: un schema solo para skills (por ejemplo
  `DB_ADMIN_DEV.SKILLS`).
- **Paquetes externos** (plotly, etc.): hoy bloqueados. Opción: el mirror de PyPI de Snowflake
  (`SNOWFLAKE.SNOWPARK.PYPI_SHARED_REPOSITORY`), con versiones fijas y una lista aprobada.
- **Caller grants**: alcance por equipo (base de datos o schema) que aprueba cada dueño de datos.
- **Skill en PRD**: hoy solo en DEV (nadie desarrolla en PRD).

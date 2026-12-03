#!/usr/bin/env python3
"""Upload skills/ to the skill stage and run the Snowflake skill sync (DEV).

  sync_skills.py --env dev --commit <sha>

Runs as the environment's deploy_role (config/envs.yml), on the team warehouse of the first team.
Release emails go to envs.yml skill_notify plus, with skill_notify_role_users, the users who hold a skill role
(verified emails; the pipeline role needs SNOWFLAKE.SECURITY_VIEWER).
Same connection rules as deploy_app.py (SNOW_CONN_ARGS, default -x). Exit 1 if any skill FAILED.
"""
from __future__ import annotations

import argparse
import os
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from deploy_app import Snow, ident, load_yaml, role_name, role_sql, sql_str  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
EMAIL = re.compile(r"^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+$")


def role_user_emails(snow: Snow, env: dict) -> list[str]:
    """envs.yml skill_notify_role_users: also email the users who hold a skill role (the skill reader
    role STREAMLIT_APP_STANDARDS_SKILL_DEV and skill_reader_roles). Direct user grants only. Needs
    SNOWFLAKE.SECURITY_VIEWER on the pipeline role (ACCOUNT_USAGE, up to ~2 h latency); if the query
    fails, only the skill_notify list is used."""
    if not env.get("skill_notify_role_users"):
        return []
    roles = ["STREAMLIT_APP_STANDARDS_SKILL_DEV"] + [role_name(str(r), "skill reader role")
                                                   for r in (env.get("skill_reader_roles") or [])]
    rows = snow.run(
        "SELECT DISTINCT u.EMAIL FROM SNOWFLAKE.ACCOUNT_USAGE.GRANTS_TO_USERS g "
        "JOIN SNOWFLAKE.ACCOUNT_USAGE.USERS u ON u.NAME = g.GRANTEE_NAME AND u.DELETED_ON IS NULL "
        "WHERE g.DELETED_ON IS NULL AND NOT COALESCE(u.DISABLED::BOOLEAN, FALSE) AND u.EMAIL IS NOT NULL "
        f"AND g.ROLE IN ({', '.join(sql_str(r) for r in roles)});", check=False)
    if rows is None:
        print("::warning::could not read the users of the skill roles (SNOWFLAKE.SECURITY_VIEWER missing?): "
              "only skill_notify gets the email")
        return []
    emails = [str(r.get("EMAIL") or "").strip() for r in rows]
    return [e for e in emails if EMAIL.match(e)]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--env", required=True)
    ap.add_argument("--commit", required=True)
    a = ap.parse_args()
    if not re.fullmatch(r"[0-9a-f]{7,40}", a.commit):
        sys.exit(f"invalid commit {a.commit}")
    envs = load_yaml(ROOT / "config/envs.yml")
    if a.env not in envs:
        sys.exit(f"unknown environment {a.env!r} (config/envs.yml has {list(envs)})")
    env = envs[a.env]
    branch = env["branch"]
    db = ident(env["database"], "database")
    role = ident(env["deploy_role"], "deploy role")
    wh = ident(env.get("skill_warehouse") or next(iter(load_yaml(ROOT / "config/teams.yml").values()))["warehouse"],
               "warehouse")
    notify = [str(e).strip() for e in (env.get("skill_notify") or [])]
    bad = [e for e in notify if not EMAIL.match(e)]
    if bad:
        sys.exit(f"invalid email address in skill_notify: {bad}")

    snow = Snow(role, wh)
    notify = sorted(set(notify) | set(role_user_emails(snow, env)), key=str.lower)
    print(f"release email recipients: {len(notify)}")
    stage = f"@{db}.SKILLS_CICD.SKILL_SRC/{branch}"
    files = [p for p in sorted((ROOT / "skills").rglob("*")) if p.is_file() and "__pycache__" not in p.parts]
    stmts = [f"REMOVE {stage}/;"]  # deleted files in git must disappear from the stage
    for p in files:
        rel = p.parent.relative_to(ROOT).as_posix()
        stmts.append(f"PUT {sql_str('file://' + p.as_posix())} {stage}/{rel}/ AUTO_COMPRESS=FALSE OVERWRITE=TRUE;")
    snow.run("\n".join(stmts))
    print(f"uploaded {len(files)} files to {stage}")

    rows = snow.run(f"CALL {db}.SKILLS_CICD.SP_SKILL_SYNC_ALL({sql_str(branch)}, {sql_str(a.commit)}, "
                    f"{sql_str(','.join(notify))});")
    out = next(iter(rows[0].values())) if rows else "no result"

    # envs.yml skill_reader_roles: extra roles that can use every skill of this environment
    # (READ on the skill + USAGE on the database and schema; the pipeline role owns them all)
    readers = [role_name(str(r), "skill reader role") for r in (env.get("skill_reader_roles") or [])]
    if readers:
        exts = snow.run(f"SHOW CORTEX EXTENSIONS IN SCHEMA {db}.SKILLS_DEV;") or []
        stmts = []
        for r in readers:
            stmts += [f"GRANT USAGE ON DATABASE {db} TO ROLE {role_sql(r)};",
                      f"GRANT USAGE ON SCHEMA {db}.SKILLS_DEV TO ROLE {role_sql(r)};"]
            stmts += [f"GRANT READ ON CORTEX EXTENSION {db}.SKILLS_DEV.{ident(e['name'], 'skill')} TO ROLE {role_sql(r)};"
                      for e in exts]
        snow.run("\n".join(stmts))
        out += f"skill readers: {', '.join(readers)} ({len(exts)} skill(s))\n"
    print(out)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as f:
            f.write(f"### Skill sync ({branch} @ {a.commit[:7]})\n```\n{out}\n```\n")
    return 1 if "FAILED" in out else 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env bash
# deptry per uv workspace member (ADR-0021): each member declares its own dependencies, so a
# single run at the root sees every import between members as undeclared.
set -uo pipefail
root=$(pwd); rc=0
"$root/.venv/bin/deptry" tools/quality/python || rc=1
for toml in apps/*/pyproject.toml libs/*/pyproject.toml; do
  [ -f "$toml" ] || continue
  dir=$(dirname "$toml")
  echo "deptry: $dir"
  (cd "$dir" && "$root/.venv/bin/deptry" src --per-rule-ignores DEP004=pytest) || rc=1
done
exit $rc

#!/usr/bin/env bash
# mypy --strict over the src/ folder of every Python package and the gate's own code (ADR-0021).
# mypy fails on a folder with no Python files and on a glob that matches nothing, so pass only the
# src/ of folders that have a pyproject.toml: apps in other languages also have a src/.
set -uo pipefail
shopt -s nullglob
paths=(tools/quality/python)
for toml in apps/*/pyproject.toml libs/*/pyproject.toml; do
  [ -d "${toml%pyproject.toml}src" ] && paths+=("${toml%pyproject.toml}src")
done
exec .venv/bin/mypy "${paths[@]}"

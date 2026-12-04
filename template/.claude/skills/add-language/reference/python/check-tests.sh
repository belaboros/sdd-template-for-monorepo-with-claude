#!/usr/bin/env bash
# pytest with coverage over the src/ folder of every Python package and the sample (ADR-0021).
# Coverage finds files no test imports only below the folders it is given, and only inside
# packages, so it gets each package's src/; a glob over apps/ or libs/ would miss them. Only
# folders with a pyproject.toml count: apps in other languages also have a src/.
set -uo pipefail
shopt -s nullglob
cov=(--cov=tools/quality/python/sample)
for toml in apps/*/pyproject.toml libs/*/pyproject.toml; do
  [ -d "${toml%pyproject.toml}src" ] && cov+=("--cov=${toml%pyproject.toml}src")
done
exec .venv/bin/pytest -q -p no:cacheprovider "${cov[@]}" "$@"

#!/usr/bin/env bash
# pytest with coverage over every package's src/ and the sample (ADR-0021). Coverage finds files
# no test imports only below the folders it is given, and only inside packages, so it gets each
# src/ folder that exists; a glob over apps/ or libs/ would miss them.
set -uo pipefail
shopt -s nullglob
cov=(--cov=tools/quality/python/sample)
for d in apps/*/src libs/*/src; do cov+=("--cov=$d"); done
exec .venv/bin/pytest -q -p no:cacheprovider "${cov[@]}" "$@"

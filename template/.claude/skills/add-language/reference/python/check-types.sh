#!/usr/bin/env bash
# mypy --strict over every package's src/ and the gate's own code (ADR-0021). mypy fails on a
# folder with no Python files and on a glob that matches nothing, so pass only what exists.
set -uo pipefail
shopt -s nullglob
exec .venv/bin/mypy apps/*/src libs/*/src tools/quality/python

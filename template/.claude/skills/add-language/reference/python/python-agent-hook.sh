#!/usr/bin/env bash
# Claude Code PostToolUse hook for Python (ADR-0021 layer 0): ruff format --check and
# ruff check on the edited file. Exits 2 with the findings, or with the install command.
set -uo pipefail
root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
file=$(jq -r '.tool_input.file_path // empty' 2>/dev/null)
[[ "$file" =~ \.pyi?$ ]] || exit 0
[ -f "$file" ] || exit 0
cd "$root" || exit 2
if [ ! -x .venv/bin/ruff ]; then
  echo "Python gate tool missing: .venv/bin/ruff. Run at the repo root: uv sync --frozen --all-packages" >&2; exit 2
fi
fmt=$(.venv/bin/ruff format --check "$file" 2>&1); f=$?
lint=$(.venv/bin/ruff check "$file" 2>&1); l=$?
if [ $f -ne 0 ] || [ $l -ne 0 ]; then
  printf 'Python checks failed on %s:\n%s\n%s\n' "$file" "$fmt" "$lint" >&2; exit 2
fi
exit 0

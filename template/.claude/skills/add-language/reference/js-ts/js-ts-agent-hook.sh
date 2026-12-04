#!/usr/bin/env bash
# Claude Code PostToolUse hook for js-ts (ADR-0021 layer 0): Prettier check and ESLint on the
# edited file. Exits 2 with the findings, or with the install command when the tools are missing.
set -uo pipefail
root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
file=$(jq -r '.tool_input.file_path // empty' 2>/dev/null)
[[ "$file" =~ \.[cm]?[jt]sx?$ ]] || exit 0
[ -f "$file" ] || exit 0
cd "$root" || exit 2
for t in prettier eslint; do
  if [ ! -x "node_modules/.bin/$t" ]; then
    echo "js-ts gate tool missing: node_modules/.bin/$t. Run at the repo root: npm ci" >&2; exit 2
  fi
done
fmt=$(node_modules/.bin/prettier --check "$file" 2>&1); f=$?
lint=$(node_modules/.bin/eslint "$file" 2>&1); l=$?
if [ $f -ne 0 ] || [ $l -ne 0 ]; then
  printf 'js-ts checks failed on %s:\n%s\n%s\n' "$file" "$fmt" "$lint" >&2; exit 2
fi
exit 0

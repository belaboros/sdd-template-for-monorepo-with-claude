#!/usr/bin/env bash
# Claude Code SessionStart hook (ADR-0019). The pre-commit gate only runs in a clone where
# `pre-commit install` was run. If it wasn't, say so at the start of the session, so Claude can tell
# the user before the first commit goes through unchecked. Never blocks; prints nothing when all is well.
set -uo pipefail

root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
cd "$root" 2>/dev/null || exit 0
git rev-parse --git-dir >/dev/null 2>&1 || exit 0

hooks_dir="$(git rev-parse --git-path hooks)"
hook="$hooks_dir/pre-commit"
problems=()
command -v pre-commit >/dev/null 2>&1 || problems+=("pre-commit is not installed (brew install pre-commit)")
if [ ! -f "$hook" ] || ! grep -q 'pre-commit' "$hook" 2>/dev/null; then
  problems+=("the git pre-commit hook is not installed in this clone (run: pre-commit install)")
fi
[ ${#problems[@]} -eq 0 ] && exit 0

echo "Quality gate warning: commits in this clone are NOT checked locally:"
for p in "${problems[@]}"; do echo "- $p"; done
echo "Tell the user before committing anything. CI and branch protection still check pushes (ADR-0019)."
exit 0

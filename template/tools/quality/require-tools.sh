#!/usr/bin/env bash
# Guard hook for a language's quality gate (ADR-0019). /add-language adds it as the language's first
# pre-commit hook, so a commit (or the CI job) fails with the install command, instead of with
# "command not found", when the tools are missing or older than the lockfile.
#
# Usage: require-tools.sh --install "<install command>" [--lock <lockfile> --stamp <file the install writes>] <tool>...
#   <tool> is a path to an executable (e.g. node_modules/.bin/eslint) or a command name on PATH.
# Example (js-ts):
#   require-tools.sh --install "npm ci" --lock package-lock.json --stamp node_modules/.package-lock.json \
#     node_modules/.bin/eslint node_modules/.bin/depcruise node_modules/.bin/tsc
set -uo pipefail

install="" lock="" stamp=""
tools=()
while [ $# -gt 0 ]; do
  case "$1" in
    --install) install="${2:-}"; shift 2 ;;
    --lock)    lock="${2:-}"; shift 2 ;;
    --stamp)   stamp="${2:-}"; shift 2 ;;
    *)         tools+=("$1"); shift ;;
  esac
done
if [ -z "$install" ] || [ ${#tools[@]} -eq 0 ] || { [ -n "$lock" ] && [ -z "$stamp" ]; }; then
  echo "usage: $0 --install \"<command>\" [--lock <lockfile> --stamp <installed-file>] <tool>..." >&2
  exit 2
fi

missing=()
for t in "${tools[@]}"; do
  if [[ "$t" == */* ]]; then [ -x "$t" ] || missing+=("$t")
  else command -v "$t" >/dev/null 2>&1 || missing+=("$t"); fi
done
if [ ${#missing[@]} -gt 0 ]; then
  printf 'Quality gate tools missing: %s\nRun this at the repo root, then commit again: %s\n' "${missing[*]}" "$install" >&2
  exit 1
fi

if [ -n "$lock" ] && [ -f "$lock" ]; then
  if [ ! -e "$stamp" ] || [ "$lock" -nt "$stamp" ]; then
    printf 'Quality gate tools are older than %s.\nRun this at the repo root, then commit again: %s\n' "$lock" "$install" >&2
    exit 1
  fi
fi
exit 0

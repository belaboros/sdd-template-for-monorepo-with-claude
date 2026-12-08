#!/usr/bin/env bash
# Smoke test of the monorepo tooling in a project generated from this template.
# Usage: tests/monorepo-smoke.sh <generated-project-dir>
# Works on a throwaway copy, so the generated project itself is left unchanged.
set -euo pipefail

src="$(cd "${1:?usage: $0 <generated-project-dir>}" && pwd)"
work="$(mktemp -d)"; trap 'rm -rf "$work"' EXIT
cp -R "$src/." "$work/"
cd "$work"

fail() { echo "FAIL: $*" >&2; exit 1; }
ok() { echo "ok: $*"; }
expect_fail() { if "$@" >/dev/null 2>&1; then fail "expected failure: $*"; fi; }

tools/monorepo/system-map.sh --check >/dev/null || fail "fresh project: system map check"
ok "fresh project passes the system map check"

# --- always-loaded instructions stay small (ADR-0027) ---
size="$(wc -c <CLAUDE.md)"
[ "$size" -le 8192 ] || fail "CLAUDE.md has $size bytes (limit 8192): move details to .claude/rules/, apps/<app>/CLAUDE.md or docs/"
ok "root CLAUDE.md is within its size limit"

# --- scaffolding and the system map ---
for app in smoke-writer smoke-reader; do
  [ -d "apps/$app" ] || tools/monorepo/new.sh app "$app" "Smoke-test app $app." >/dev/null
done
tools/monorepo/new.sh dataset smoke-data smoke-writer ignore "Data handed from writer to reader." >/dev/null
tools/monorepo/new.sh dataset smoke-seed smoke-writer commit "Small reference data, committed." >/dev/null
tools/monorepo/new.sh lib smoke-lib "Code both smoke apps use." >/dev/null
tools/monorepo/new.sh lib smoke-base "Code smoke-lib builds on." >/dev/null
jq '.components |= map(if .name == "smoke-reader" then .reads = ["smoke-data"] | .mayDependOn = ["smoke-lib"]
                       elif .name == "smoke-lib" then .mayDependOn = ["smoke-base"] else . end)' \
  docs/architecture/components.json >tmp.json && mv tmp.json docs/architecture/components.json
expect_fail tools/monorepo/system-map.sh --check                      # block is stale now
tools/monorepo/system-map.sh >/dev/null
tools/monorepo/system-map.sh --check >/dev/null || fail "system map after render"
grep -q 'ds_smoke_data -. read by .-> app_smoke_reader' docs/architecture/architecture.md || fail "data flow edge not rendered"
grep -q 'lib_smoke_lib -- uses --> lib_smoke_base' docs/architecture/architecture.md || fail "lib -> lib edge not rendered"
[ -f apps/smoke-reader/CLAUDE.md ] && [ -f libs/contracts/smoke-data/README.md ] && [ -f libs/smoke-lib/README.md ] && [ ! -e shared ] || fail "skeleton files"
! grep -rl '__NAME__\|__TEXT__\|__OWNER__\|__DATE__' apps libs >/dev/null || fail "unreplaced skeleton placeholders"
ok "scaffold app/lib/dataset, render and check the system map"

cp docs/architecture/components.json good.json
jq '.components |= map(if .name == "smoke-reader" then .mayDependOn = ["smoke-writer"] else . end)' good.json >docs/architecture/components.json
expect_fail tools/monorepo/system-map.sh --check
jq '.components |= map(if .name == "smoke-reader" then .writes = ["smoke-data"] | .reads = [] else . end)' good.json >docs/architecture/components.json
expect_fail tools/monorepo/system-map.sh --check
cp good.json docs/architecture/components.json; mkdir apps/unregistered
expect_fail tools/monorepo/system-map.sh --check
rmdir apps/unregistered
jq '.components |= map(if .name == "smoke-base" then .mayDependOn = ["smoke-lib"] else . end)' good.json >docs/architecture/components.json
expect_fail tools/monorepo/system-map.sh --check                      # lib cycle
jq '.components |= map(if .name == "smoke-lib" then .mayDependOn = ["smoke-reader"] else . end)' good.json >docs/architecture/components.json
expect_fail tools/monorepo/system-map.sh --check                      # lib -> app
cp good.json docs/architecture/components.json; rm good.json
expect_fail tools/monorepo/new.sh lib contracts
expect_fail tools/monorepo/new.sh app smoke-writer
expect_fail tools/monorepo/new.sh app Bad_Name
expect_fail tools/monorepo/new.sh dataset other-data no-such-app ignore
expect_fail tools/monorepo/new.sh dataset other-data smoke-writer
expect_fail tools/monorepo/new.sh dataset other-data smoke-writer maybe
cp .gitignore good.gitignore
grep -vxF '/data/smoke-data/' good.gitignore >.gitignore
expect_fail tools/monorepo/system-map.sh --check                      # ignore without .gitignore line
cp good.gitignore .gitignore; echo '/data/smoke-seed/' >>.gitignore
expect_fail tools/monorepo/system-map.sh --check                      # commit, but listed in .gitignore
cp good.gitignore .gitignore; rm good.gitignore
cp docs/architecture/components.json good.json
jq '.datasets |= map(del(.git))' good.json >docs/architecture/components.json
expect_fail tools/monorepo/system-map.sh --check                      # no git decision
cp good.json docs/architecture/components.json; rm good.json
ok "rule violations are rejected (app->app, lib->app, lib cycle, second writer, unregistered app, bad and reserved names, git choice)"

# --- layered environment ---
printf 'ANTHROPIC_API_KEY=base-key\nCLAUDE_MODEL=base-model\nSHARED_DATA_DIR=data\nLOG_LEVEL=info   # comment\n' >.env
printf 'CLAUDE_MODEL=app-model\nREADER_ONLY="a # b"\n' >apps/smoke-reader/.env
# shellcheck disable=SC2016  # the variables must expand in the child shell, not here
out="$(LOG_LEVEL=debug tools/env/with-env.sh smoke-reader -- sh -c 'echo "$ANTHROPIC_API_KEY|$CLAUDE_MODEL|$LOG_LEVEL|$READER_ONLY|$APP_NAME"')"
[ "$out" = "base-key|app-model|debug|a # b|smoke-reader" ] || fail "env precedence: got '$out'"
# shellcheck disable=SC2016
out="$(tools/env/with-env.sh smoke-writer -- sh -c 'echo "$CLAUDE_MODEL|${READER_ONLY:-unset}|$LOG_LEVEL"')"
[ "$out" = "base-model|unset|info" ] || fail "env isolation between apps: got '$out'"
tools/env/with-env.sh smoke-reader --check >/dev/null || fail "env check with all keys set"
printf 'READER_PORT=\n' >>apps/smoke-reader/.env.example
expect_fail tools/env/with-env.sh smoke-reader --check
printed="$(tools/env/with-env.sh smoke-reader --print)"   # captured: grep -q in a pipe would SIGPIPE it
grep -q 'CLAUDE_MODEL .*apps/smoke-reader/.env' <<<"$printed" || fail "env --print source"
! grep -q 'base-key' <<<"$printed" || fail "env --print leaked a value"
ok "layered env: process > app > base, isolation, --check, --print without values"

for f in .env apps/smoke-reader/.env data/smoke-data/x; do git check-ignore -q "$f" || fail "$f must be git-ignored"; done
for f in data/README.md data/smoke-seed/x data/unlisted/x; do ! git check-ignore -q "$f" || fail "$f must not be ignored"; done
! git check-ignore -q apps/smoke-reader/.env.example || fail ".env.example must not be ignored"
ok "gitignore covers nested .env files; data/<dataset>/ is ignored only by choice"
# --- protect-main hook ---
hook() { jq -nc --arg c "$1" '{tool_input:{command:$c}}' | tools/git/protect-main-branch.sh 2>/dev/null; }
for c in 'git branch -D main' 'git -C . branch --delete main' 'git switch x && git branch -d main' 'git push origin --delete main' \
         'git push origin :main' 'git update-ref -d refs/heads/main' 'gh api -X DELETE repos/o/r/git/refs/heads/main'; do
  expect_fail hook "$c"
done
for c in 'git branch -d feat/x' 'git branch -d feat/x && git push origin main' 'git branch -D maintenance' \
         'git push origin --delete feat/main' 'gh pr merge --merge --delete-branch'; do
  hook "$c" || fail "hook blocked: $c"
done
ok "protect-main hook blocks deleting main and allows feature-branch deletes"

# --- quality-gate tools guard and the SessionStart hook check (ADR-0019) ---
mkdir -p fake/bin && touch fake/lock && sleep 1 && touch fake/stamp
printf '#!/bin/sh\n' >fake/bin/lint && chmod +x fake/bin/lint
guard() { tools/quality/require-tools.sh --install "fake install" --lock fake/lock --stamp fake/stamp "$@"; }
guard fake/bin/lint sh >/dev/null 2>&1 || fail "guard: tools present"
out="$(guard fake/bin/lint fake/bin/missing 2>&1)" && fail "guard: missing tool passed"
if ! grep -q 'fake/bin/missing' <<<"$out" || ! grep -q 'fake install' <<<"$out"; then fail "guard message: '$out'"; fi
expect_fail guard no-such-command-on-path
sleep 1 && touch fake/lock
expect_fail guard fake/bin/lint                                       # lockfile newer than the install
rm fake/stamp; expect_fail guard fake/bin/lint                        # never installed
expect_fail tools/quality/require-tools.sh fake/bin/lint              # usage: no --install
rm -rf fake
ok "require-tools.sh fails on missing or stale tools, with the install command"

hooks_dir="$(git rev-parse --git-path hooks)"; mkdir -p "$hooks_dir"
printf '#!/bin/sh\n# generated by pre-commit\n' >"$hooks_dir/pre-commit"
if command -v pre-commit >/dev/null; then
  [ -z "$(CLAUDE_PROJECT_DIR="$PWD" tools/quality/check-git-hooks.sh)" ] || fail "hook check warned with the hook installed"
fi
rm "$hooks_dir/pre-commit"
out="$(CLAUDE_PROJECT_DIR="$PWD" tools/quality/check-git-hooks.sh)"   # captured: grep -q in a pipe would SIGPIPE it
grep -q 'pre-commit install' <<<"$out" || fail "hook check: no warning without the hook"
ok "check-git-hooks.sh warns only when the git pre-commit hook is missing"

# --- branching strategy (ADR-0025) ---
cfg=.bb-git-workflow.json
answer() { sed -n "s/^$1: *//p" .copier-answers.yml | tr -d "'\""; }
[ "$(jq -r .strategy $cfg)" = "$(answer branching_strategy)" ] || fail "strategy differs from the copier answer"
[ "$(jq -r '.workBranch // ""' $cfg)" = "$(answer work_branch)" ] || fail "workBranch differs from the copier answer"
[ "$(jq -r '.requiredApprovals // ""' $cfg)" = "$(answer required_approvals)" ] || fail "requiredApprovals differs from the copier answer"
tools/bootstrap-github.sh --print-protection >/dev/null || fail "bootstrap rejects the generated $cfg"

# protection <config json>: "<pull request required> <approvals> <number of required checks> <force push> <deletion> <admins>"
protection() {
  echo "$1" >$cfg
  tools/bootstrap-github.sh --print-protection | jq -r '[.required_pull_request_reviews != null,
    (.required_pull_request_reviews.required_approving_review_count // "-"), (.required_status_checks.contexts // [] | length),
    .allow_force_pushes, .allow_deletions, .enforce_admins] | map(tostring) | join(" ")'
}
expect_protection() { local got; got="$(protection "$1")"; [ "$got" = "$2" ] || fail "protection for $1: got '$got'"; }
expect_protection '{"strategy":"direct"}' "false - 0 false false true"
expect_protection '{"strategy":"local-merge","workBranch":"dev"}' "false - 0 false false true"
expect_protection '{"strategy":"pr-auto-merge","requiredApprovals":3}' "true 0 2 false false true"
expect_protection '{"strategy":"pr-human-merge"}' "true 0 2 false false true"
expect_protection '{"strategy":"pr-human-merge","requiredApprovals":2}' "true 2 2 false false true"
for bad in '{}' '{"strategy":"gitflow"}' '{"strategy":"pr-human-merge","requiredApprovals":"many"}' 'not json'; do
  echo "$bad" >$cfg
  expect_fail tools/bootstrap-github.sh --print-protection
done
rm $cfg
expect_fail tools/bootstrap-github.sh --print-protection
ok "protection of main fits the branching strategy; a missing or invalid strategy stops the bootstrap"

# --- default for saving sessions (ADR-0026) ---
cfg=.bb-session-tools.json
[ "$(jq -r .saveChatHistory $cfg)" = false ] || fail "a new project must not save sessions by default"
grep -q 'save-session.sh --session-end' .claude/settings.json || fail "the SessionEnd hook ignores the default"

# Fake dialog and fake summariser, so no desktop and no model call is needed. The dialog records that it was shown.
mkdir -p fake/bin
printf '#!/bin/sh\necho Darwin\n' >fake/bin/uname
# shellcheck disable=SC2016  # $ANSWER is expanded by the fake dialog, not here
printf '#!/bin/sh\ntouch "%s/fake/asked"\necho "button returned:$ANSWER, gave up:false"\n' "$PWD" >fake/bin/osascript
printf '#!/bin/sh\necho summary\n' >fake/bin/claude
chmod +x fake/bin/*
transcript="$PWD/fake/12345678-smoke.jsonl"
echo '{"type":"user","timestamp":"2026-01-02T03:04:05.000Z","message":{"role":"user","content":"hello"}}' >"$transcript"
# session_end <answer> [script args]: "<asked|silent> <saved|unsaved>"
session_end() {
  local answer="$1" asked=silent saved=unsaved f; shift
  rm -f fake/asked docs/sessions/*-12345678.md
  jq -nc --arg t "$transcript" '{transcript_path: $t}' \
    | ANSWER="$answer" PATH="$PWD/fake/bin:$PATH" CLAUDE_PROJECT_DIR="$PWD" tools/sessions/save-session.sh "$@" >/dev/null 2>&1
  if [ -e fake/asked ]; then asked=asked; fi
  for f in docs/sessions/*-12345678.md; do
    [ -f "$f" ] || continue
    saved=saved
    # The summary is written in the background; wait for it, or it could write the file again after the next rm.
    for _ in {1..100}; do grep -q -e '^summary$' -e 'could not be generated' "$f" && break; sleep 0.1; done
  done
  echo "$asked $saved"
}
expect_end() { local want="$1" got; shift; got="$(session_end "$@")"; [ "$got" = "$want" ] || fail "$(cat $cfg 2>/dev/null) $*: got '$got', want '$want'"; }
expect_end "silent unsaved" Save --session-end                        # as generated
expect_end "silent saved" Save                                        # an explicit run ignores the default
for v in '"false"' 'false'; do echo "{\"saveChatHistory\": $v}" >$cfg; expect_end "silent unsaved" Save --session-end; done
for v in '"true"' 'true'; do echo "{\"saveChatHistory\": $v}" >$cfg; expect_end "silent saved" Save --session-end; done
for c in '{"saveChatHistory": "ask"}' '{"saveChatHistory": "maybe"}' '{}' 'not json'; do
  echo "$c" >$cfg
  expect_end "asked saved" Save --session-end
  expect_end "asked unsaved" "Don't save" --session-end
done
rm $cfg
expect_end "asked saved" Save --session-end
expect_end "asked unsaved" "Don't save" --session-end
ok "the session-end hook follows .bb-session-tools.json; missing or invalid means ask"
echo "monorepo smoke test passed"

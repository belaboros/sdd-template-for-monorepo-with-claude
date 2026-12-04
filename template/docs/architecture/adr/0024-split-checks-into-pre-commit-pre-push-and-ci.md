# ADR-0024: Split the language checks into pre-commit, pre-push and CI layers, when commits get slow

- **Status:** proposed (deferred: adopt when the trigger below is met)
- **Scope:** system
- **Date:** 2026-12-04
- **Related:** changes the layers of [ADR-0021](0021-default-guardrails-per-language.md); keeps the one gate definition of [ADR-0019](0019-one-ci-gate-for-every-language.md); e2e stays in CI per [ADR-0022](0022-e2e-tests-in-their-own-ci-job.md)

## Context
ADR-0021 runs every language check at pre-commit: formatter, linter, type check, tests with coverage, boundary, dead-code and duplication checks, dependency audit, and with ADR-0023 the metrics gate. That keeps one place to look and catches problems before they reach a commit, but in a growing monorepo it makes each commit slow. The *Planned future layers* table in `.claude/skills/add-language/DeterministicGuardrails.md` sketches a split by speed: fast checks at commit (budget about 10 s), slow ones at push (about 60 s), and the slowest only in CI. The budgets are guidelines.

## Decision
When the trigger is met, a new version of this ADR is accepted, and then:

1. **Two git hook stages, one definition.** In `.pre-commit-config.yaml` the slow hooks get `stages: [pre-push]` and the fast ones keep the default commit stage. `default_install_hook_types: [pre-commit, pre-push]` makes `pre-commit install` install both hooks. The pre-commit framework stays the only hook runner (no lefthook, no husky).
2. **The split per language** follows the *Planned future layers* table: formatter, linter on staged files and type check at commit; tests with coverage, boundaries, dead code, duplication and the metrics gate at push; the dependency audit, which needs network and can change result without a code change, only in CI.
3. **CI stays complete.** The `Pre-commit hooks (all files)` job runs both stages (`pre-commit run --all-files` and `pre-commit run --all-files --hook-stage pre-push`), so a check moved to pre-push is never lost in CI, and the required check does not change.
4. **Unhooked clones are reported.** `tools/quality/check-git-hooks.sh` also checks that the pre-push hook is installed.
5. **Trigger.** Adopt this when the pre-commit run in a real project regularly takes longer than about 30 s on a typical commit, or when people start using `--no-verify` to get around it.

## Alternatives considered
| Option | Pros | Cons | Why not chosen |
|--------|------|------|----------------|
| Keep everything at pre-commit (ADR-0021) | Simplest; earliest feedback | Commits get slow as the project grows | The current state; this ADR is the way out when it hurts |
| lefthook, or husky + lint-staged, for the pre-push stage | Popular, fast | A second hook runner splits the gate | Against ADR-0019 |
| Move slow checks to CI only | Fastest local work | Problems found only minutes after the push | Pre-push still catches them before anyone else sees them |

## Consequences
- **Positive:** fast commits; slow checks still run before code leaves the machine and always in CI.
- **Negative / trade-offs:** a commit can contain code that fails a slow check until the push; a clone without the pre-push hook checks less locally, which CI still catches.
- **Follow-up (on adoption):** update `.pre-commit-config.yaml` and `DeterministicGuardrails.md` (the planned table becomes current), the CI job in `security.yml`, `tools/quality/check-git-hooks.sh`, `/add-language` and its playbook.

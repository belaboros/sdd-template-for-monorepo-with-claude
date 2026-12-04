# ADR-0019: One CI gate for every language: the pre-commit job, with each language's toolchain set up

- **Status:** accepted
- **Scope:** system
- **Date:** 2026-12-04
- **Related:** supersedes the "CI step" of point 3 in [ADR-0006](0006-enforce-modularity-per-language.md); builds on [ADR-0008](0008-security-checks-for-a-public-repository.md) and [ADR-0009](0009-github-repository-protection.md)

## Context
`/add-language` added a language's checks in two places: as `language: system` hooks in `.pre-commit-config.yaml`, and as a CI job of its own. The CI job `Pre-commit hooks (all files)` in `security.yml` runs *every* pre-commit hook, but it set up only Python. In the first project that added a language (js-ts), every hook that needed the language's tools failed in CI with exit code 127 (`eslint: not found`). The same checks passed in the language's own job, so the pre-commit job stayed red on every push. Three more gaps showed up at the same time:
- The language's own job was never a required check (`bootstrap-github.sh` requires only the two security jobs), so its failures did not block a merge either.
- Locally, a missing tool only showed up as `command not found`, and an install older than the lockfile was not caught. The Claude lint hook passed silently when the linter was missing.
- A clone where `pre-commit install` was never run checks nothing, and nobody notices.

## Decision
1. **One gate definition.** `.pre-commit-config.yaml` defines the whole gate. CI runs it in the existing `Pre-commit hooks (all files)` job. `/add-language` adds the language's toolchain setup to that job (a SHA-pinned setup action, then a locked install without install scripts) and **no** job of its own. No language hook is ever listed in `SKIP`.
2. **Enforced through the existing required check.** `Pre-commit hooks (all files)` is already required by `tools/bootstrap-github.sh`, so each language's gate blocks merges into `main` without new required checks.
3. **Missing tools fail loudly.** Each language's first pre-commit hook is a guard, `tools/quality/require-tools.sh`, which fails with the install command when a tool is missing or (where the install leaves a stamp file) older than the lockfile. The language's Claude `PostToolUse` lint hook exits 2 when the linter is missing, never 0.
4. **Unhooked clones are reported.** A `SessionStart` hook (`tools/quality/check-git-hooks.sh`) tells Claude when `pre-commit` or the git hook is not installed, so the user hears about it before the first commit.

## Alternatives considered
| Option | Pros | Cons | Why not chosen |
|--------|------|------|----------------|
| Skip the language hooks in the CI pre-commit job; keep a job per language | Smallest change | Two definitions to keep in sync; the skip list grows with every hook; each language job needs its own required check | Drift between the two is what caused the problem |
| Set up the toolchain in the pre-commit job *and* keep a job per language | No change to the language jobs | Every check runs twice per push | Twice the CI time for nothing |
| Hooks exit 0 when their tools are missing | No setup needed anywhere | Silently weakens the gate on any machine without the tools | Against ADR-0006: rules must fail fast |

## Consequences
- **Positive:** local and CI run exactly the same checks; adding a language changes one job; a red gate blocks the merge.
- **Negative / trade-offs:** the `Pre-commit hooks (all files)` job takes longer and its log mixes every language. The job lives in `security.yml`, although it now also runs the quality checks. With several languages the setup steps add up; if that gets slow, split the hooks into per-language jobs with `pre-commit run --hook-stage` or hook ids, still from the one config.
- **Follow-up:** projects that already added a language: run `copier update`, then move the language's setup steps into the pre-commit job, delete its own CI job, add the guard hook, and make the lint hook exit 2 when the linter is missing. Projects that numbered their own ADRs after the template's renumber them first ([ADR-0020](0020-number-adrs-by-owner.md)).

# ADR-0022: Run e2e tests in their own CI job, per affected app, with one required check

- **Status:** proposed
- **Scope:** system
- **Date:** 2026-12-04
- **Related:** an exception to the one gate definition of [ADR-0019](0019-one-ci-gate-for-every-language.md); extends [ADR-0021](0021-default-guardrails-per-language.md) and the branch protection of [ADR-0009](0009-github-repository-protection.md)

## Context
Nothing in the template creates, runs or requires e2e tests. `/add-language` runs before any app code exists, so it has no e2e tests to hook up, and `/plan`, `/implement` and `/scaffold` never mention them. Tests Claude writes later run only when someone starts them by hand.

Running e2e tests as a pre-commit hook, the only place language checks run today, would make every commit wait minutes, needs browsers and services on every machine, and is skipped with `--no-verify`. A pre-push hook has the same problems. The repos made from this template are often open source on GitHub: pull requests come from forks, whose code must never see the repo's secrets, and GitHub's standard runners are free for public repos.

## Decision
1. **Their own workflow.** e2e tests run in `.github/workflows/e2e.yml`, on GitHub's runners, never in a git hook. Triggers: `pull_request`, `push` to `main`, a nightly `schedule` and `workflow_dispatch`.
2. **Only the affected apps on a pull request.** A `changes` job lists the apps a pull request touches (`git diff` against the base branch). A change to `libs/`, `data/`, the root lockfile or the workflow itself means all apps. On `main`, nightly and on demand, all apps run. Only apps that define an e2e command count.
3. **One runner per app.** An `e2e` matrix job runs each app's e2e command in parallel (`fail-fast: false`, a timeout), and uploads the test report as an artifact on failure.
4. **One required check that always reports.** A final job named `E2E tests` always runs (`if: always()`) and fails when change detection or any app's e2e failed. It passes when there was nothing to test. `tools/bootstrap-github.sh` adds `E2E tests` to the required checks on `main`. The workflow never uses a trigger path filter, because a required check whose workflow never starts blocks the pull request forever.
5. **Safe for fork pull requests.** The workflow uses `pull_request`, which gives fork code a read-only token and no secrets, and **never** `pull_request_target`. Tests that need a secret (such as an API key) use a mock on pull requests; tests against the real service run only on `main` and nightly, in a separate job that reads the secret from a GitHub Environment.
6. **Workflow rules as elsewhere (ADR-0008):** `permissions: {}` at the top and the least needed per job, actions pinned to a full commit SHA, `persist-credentials: false`, values from the event passed through `env:`, never written into `run:` directly. zizmor must pass.
7. **Per-app convention.** An app with e2e tests defines one e2e command: an `e2e` script in `apps/<app>/package.json` for JS/TS (Playwright by default; its config starts the app with `webServer`, sets `forbidOnly` and retries on CI), or the language's equivalent recorded in the language's ADR (for example `pytest -m e2e`, or a `tests/e2e` suite).
8. **Claude runs them while working.** `/implement` runs the e2e tests of the app it changes before it reports a task done, and `/review-spec` runs them as evidence for the spec's acceptance criteria.
9. **The first e2e test is set up with the app.** `/scaffold app` (or `/plan`, when the app's first user-visible behaviour is planned) adds the e2e command and a first smoke test, so the CI job has something to run from the start.

## Alternatives considered
| Option | Pros | Cons | Why not chosen |
|--------|------|------|----------------|
| A pre-commit hook (all language checks today) | One gate definition | Minutes per commit; browsers and services on every machine; skipped with `--no-verify` | Too slow, and people learn to skip it |
| A pre-push hook | Runs before the pull request | Still slow and local; not installed in every clone | Same problems, one step later |
| A `manual`-stage pre-commit hook that the CI job calls | Keeps the one definition of ADR-0019 | One hook per app, and an extra layer of indirection in the matrix | More complex for little gain; may be revisited |
| A trigger path filter on the workflow | Simplest way to skip unrelated pull requests | A required check that never starts blocks the pull request | Breaks branch protection |
| Nightly or after merge only | Cheap | Breakage found after the merge | Too late for a gate; kept as the extra full run |
| After deploy, against staging or a preview | Tests the real deployment | No environment exists in the template | Later, once apps are deployed |
| `pull_request_target`, to have secrets on fork pull requests | Real services in every run | Runs untrusted fork code with secrets and a write token | A known way to leak secrets |

## Consequences
- **Positive:** e2e failures block merges into `main` without slowing commits; contributors' fork pull requests are tested safely; Claude sees e2e failures while it can still fix them.
- **Negative / trade-offs:** a second CI definition next to `.pre-commit-config.yaml` (an exception to ADR-0019); the per-app filter can miss a cross-app break, which the full run on `main` and nightly catches; minutes count against the plan on private repos; scheduled runs email only the person who last changed the cron line.
- **Follow-up:** add `.github/workflows/e2e.yml` to the template; add `E2E tests` to `tools/bootstrap-github.sh`; update `DeterministicGuardrails.md`, the playbook (e2e tool and CI setup per language) and `/add-language`; update `/implement`, `/review-spec` and `/scaffold` (or `/plan`); say in `CLAUDE.md` that e2e runs in CI.

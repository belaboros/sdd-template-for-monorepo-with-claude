# Deterministic guardrails per language

The default protection that `/add-language` sets up for each major language ([ADR-0021](../../../docs/architecture/adr/0021-default-guardrails-per-language.md)). Every check is a tool that gives the same answer for the same code, so the agent cannot argue its way past it. The one exception is the dependency audit, which asks a live advisory database: a new advisory can fail an unchanged commit, and it needs network. `/add-language` validates the result against the **Current layers** table before it finishes.

**Decided for JS/TS and Python; Rust and Go are a draft.** The JS/TS and Python columns were tried in generated projects and have tested files in [reference/](reference/). The Rust and Go columns have not been tried: treat them as a starting point, and expect to change tools (ADR-0021). A check it leaves out must be recorded, with the reason, in the language's ADR.

The layers are ordered from fastest to slowest. CI repeats every check, because local hooks can be skipped.

**Speed budgets are guidelines, not limits.** They say how fast a layer should feel in a small project. Large projects need more time for the same checks: a type check, a test suite or a duplication scan over the whole repo can take well over the budget. When a layer gets slow, use the tools' incremental or cached modes first (`tsc --incremental`, the mypy daemon `dmypy`, Cargo's and Go's build caches). Never drop a check to meet a budget.

## Current layers

What `/add-language` sets up today. All language checks run at pre-commit, from the one gate definition in `.pre-commit-config.yaml`, and CI runs the same hooks over all files (ADR-0019).

| Layer | When it runs | Speed budget (guideline) | JS/TS runs | Python runs | Rust runs | Go runs |
|---|---|---|---|---|---|---|
| 0. Agent-time | Claude Code hook after every file edit | < 3 s | Prettier check and ESLint (complexity, typed rules) on the edited file | `ruff format --check` and `ruff check` (complexity, bugbear, security rules) on the edited file | `rustfmt --check` on the edited file, then `cargo check -p <crate>` (incremental) | `gofmt -l` on the edited file, then `golangci-lint run --fast-only` on its package |
| 1. Pre-commit | git pre-commit hook | < 10 s in a small project; large projects take longer | tools guard, Prettier, ESLint (complexity, typed rules, sonarjs, security) on staged files, `tsc` over the whole project, Vitest unit tests + coverage thresholds, dependency-cruiser, knip, jscpd, `npm audit --audit-level=high` | workspace members and `uv lock --check`, tools guard, `ruff format --check`, `ruff check` on staged files, `radon cc --min C` (warns only), `mypy --strict` (or `pyright` strict) over the whole project, `pytest` + coverage threshold, `import-linter`, `deptry`, `vulture`, jscpd, `pip-audit` | tools guard, `cargo fmt --check`, `cargo clippy --all-targets -- -D warnings`, `cargo llvm-cov nextest` with a line threshold, `cargo deny check`, `cargo machete`, jscpd, `cargo audit` | tools guard, `gofmt` / `goimports`, `go vet ./...`, `golangci-lint run` (complexity, `depguard`, `gosec`, `dupl`, `unused`), `go test -race` + coverage threshold, `deadcode`, `go mod tidy -diff`, `govulncheck` |
| 2. Pre-push | git pre-push hook | < 60 s | — (none installed) | — | — | — |
| 3. CI | every push and PR | minutes | `setup-node` + `npm ci --ignore-scripts`, then every layer 1 hook over all files | `setup-uv` + `uv sync --frozen --all-packages`, then every layer 1 hook over all files | toolchain from `rust-toolchain.toml` + `cargo fetch --locked`, then every layer 1 hook over all files | `setup-go` + `go mod download`, then every layer 1 hook over all files |

In every language, CI runs in the `Pre-commit hooks (all files)` job, which is a required check on `main`, so it cannot be skipped with `--no-verify`.

E2E tests are not a pre-commit hook. They run in their own CI job on GitHub's runners ([ADR-0022](../../../docs/architecture/adr/0022-e2e-tests-in-their-own-ci-job.md), proposed). The coupling metrics (Ce, Ca, stable dependencies) and cognitive complexity get gates of their own in [ADR-0023](../../../docs/architecture/adr/0023-enforce-complexity-and-coupling-metrics.md) (proposed).

## Planned future layers

The target split: fast checks at commit, slow checks at push, and the slowest only in CI. Not set up yet; see [From current to planned](#from-current-to-planned).

| Layer | When it runs | Speed budget (guideline) | JS/TS runs | Python runs | Rust runs | Go runs |
|---|---|---|---|---|---|---|
| 0. Agent-time | Claude Code hook after every file edit | < 3 s | Prettier check and ESLint (complexity, typed rules) on the edited file | `ruff format --check` and `ruff check` (complexity, bugbear, security rules) on the edited file | `rustfmt --check` on the edited file, then `cargo check -p <crate>` (incremental) | `gofmt -l` on the edited file, then `golangci-lint run --fast-only` on its package |
| 1. Pre-commit | git pre-commit hook | < 10 s | Prettier, ESLint on staged files, `tsc` over the whole project | `ruff format --check` and `ruff check` on staged files, `mypy --strict` (or `pyright` strict) over the whole project | `cargo fmt --check`, `cargo clippy --all-targets -- -D warnings` | `gofmt` / `goimports`, `go vet ./...`, `golangci-lint run` (complexity, `gosec`, `unused`) |
| 2. Pre-push | git pre-push hook | < 60 s | unit tests + coverage, dependency-cruiser, knip, jscpd | `pytest` + coverage threshold, `import-linter`, `deptry`, `vulture`, jscpd | `cargo llvm-cov nextest` with a line threshold, `cargo deny check`, `cargo machete`, jscpd | `go test -race` + coverage threshold, `depguard` boundaries, `deadcode`, `go mod tidy -diff`, `dupl` |
| 3. CI | every push and PR | minutes | everything above, plus `npm audit --audit-level=high` | everything above, plus `pip-audit` | everything above, plus `cargo audit` | everything above, plus `govulncheck` |

In every language the CI layer cannot be skipped with `--no-verify`, and e2e tests stay in their own CI job (ADR-0022).

## What each check covers

| Concern | JS/TS | Python | Rust | Go |
|---|---|---|---|---|
| Tools present and current | `require-tools.sh` guard | `require-tools.sh` guard | `require-tools.sh` guard | `require-tools.sh` guard |
| Formatting | Prettier | `ruff format` | `rustfmt` | `gofmt` / `goimports` |
| Complexity (warn above CC 10, fail above 15) | ESLint `complexity` (fail), `sonarjs/cyclomatic-complexity` (warn), `sonarjs/cognitive-complexity` | ruff `C901` (fail), `radon cc --min C` (warn), `PLR0912`, `PLR0913`, `PLR0915` | clippy `cognitive_complexity` | golangci-lint `cyclop`, `gocognit` |
| Types | `tsc` + typescript-eslint `strictTypeChecked` | `mypy --strict` or `pyright` strict | the compiler (`cargo check`, clippy) | the compiler (`go vet`, `go build`) |
| Boundaries and cycles, generated from `components.json` | dependency-cruiser | import-linter | one workspace crate per component (Cargo forbids cycles), `cargo-modules` inside a crate | golangci-lint `depguard` (Go forbids import cycles) |
| Dead code and unused dependencies | knip | `vulture`, `deptry` | `cargo machete`, rustc `dead_code` warnings | `deadcode`, `go mod tidy -diff`, golangci-lint `unused` |
| Duplication | jscpd | jscpd | jscpd | golangci-lint `dupl` |
| Tests and coverage threshold (default: 80 % of lines) | Vitest coverage thresholds | `pytest-cov` (`--cov-fail-under`) | `cargo llvm-cov nextest --fail-under-lines` | `go test -race -coverprofile` + `go-test-coverage` |
| Security (code) | `eslint-plugin-security`, its rules raised to errors | ruff `S` rules (bandit) | clippy, `#![forbid(unsafe_code)]` by default | golangci-lint `gosec` |
| Security (dependencies) | `npm audit --audit-level=high` | `pip-audit` | `cargo audit`, `cargo deny` | `govulncheck` |

## Tools per language

- **JS/TS:** ESLint + typescript-eslint (`strictTypeChecked`) + eslint-plugin-sonarjs + eslint-plugin-security, dependency-cruiser, knip, jscpd, Prettier, Vitest coverage thresholds, the pre-commit framework, the `Pre-commit hooks (all files)` CI job and a Claude Code hook.
- **Python:** uv (locked installs), ruff (lint and format, with the `C90`, `PLR`, `B` and `S` rules), mypy `--strict` or pyright, import-linter, deptry, vulture (with a whitelist file for false positives), jscpd, pytest + pytest-cov, pip-audit, the pre-commit framework, the `Pre-commit hooks (all files)` CI job and a Claude Code hook.
- **Rust:** rustfmt, clippy (`pedantic`, `cognitive-complexity-threshold` in `clippy.toml`), cargo-nextest, cargo-llvm-cov, cargo-deny, cargo-audit, cargo-machete, cargo-modules, jscpd, a `rust-toolchain.toml`, the pre-commit framework, the `Pre-commit hooks (all files)` CI job and a Claude Code hook.
- **Go:** gofmt / goimports (or gofumpt), go vet, golangci-lint v2 (`cyclop`, `gocognit`, `depguard`, `gosec`, `dupl`, `unused`), `deadcode`, go-test-coverage, govulncheck, the pre-commit framework, the `Pre-commit hooks (all files)` CI job and a Claude Code hook.

jscpd is a Node.js tool. It runs as a pre-commit hook with `language: node` in every language, JS/TS included, so pre-commit installs a pinned Node.js and jscpd itself, and a Python or Rust project needs no Node. A project has one jscpd hook and one `.jscpd.json`: each new language extends their `files:` and `pattern` instead of adding a second copy.

## Common to every language

These are already in every new project before `/add-language` runs, and stay in place:

- **Agent-time:** Claude cannot write a source file in a language without a gate, or delete `main`.
- **Pre-commit:** gitleaks, `detect-private-key`, large-file and merge-conflict checks, shellcheck, zizmor (GitHub Actions security) and the monorepo system-map check.
- **CI:** a gitleaks scan of the full history, and every pre-commit hook over all files. With a `pr-*` branching strategy, both are required checks on `main` once `tools/bootstrap-github.sh` has run; with `direct` or `local-merge` they report after the push (ADR-0025).

## Rules for every check

- **Missing tools fail loudly.** Each language's first pre-commit hook is the guard (`tools/quality/require-tools.sh`), which fails with the install command. The agent-time hook exits 2 when a tool is missing, never 0 (ADR-0019).
- **A check fails; it does not only warn.** A finding that should block is an error. A tool whose preset only warns (eslint-plugin-security) has its rules raised to errors, because warnings never fail a hook. Warnings are only for the warn bands (for example CC 11–15).
- **Each language checks only its own files.** A formatter or linter that also handles other file types (Prettier formats JSON, YAML and Markdown) gets a `files:` pattern limited to the language's extensions, so it never reformats template files and `copier update` stays clean.
- **Every check fails on purpose once.** `/add-language` proves each check by adding a deliberate violation, confirming that the check catches it, then removing it.
- **Tests run every suite.** A test hook must not chain suites with `&&`, which skips the later ones after the first failure.
- **A sample keeps every check fed.** Each language has a hello-world sample with a test in `tools/quality/<language>/sample/`, inside every tool's scope, so no check runs on an empty project (ADR-0021). No setting that lets an empty test suite pass is added.
- **Rust at agent time:** `cargo check` is incremental but can take longer than 3 s on a large crate. If it does, keep only `rustfmt` at layer 0 and leave the compiler to pre-commit.

## From current to planned

Moving to the planned layers is proposed in [ADR-0024](../../../docs/architecture/adr/0024-split-checks-into-pre-commit-pre-push-and-ci.md) and needs these changes:

1. **Add the pre-push layer.** Mark the slow hooks `stages: [pre-push]` in `.pre-commit-config.yaml` and install both hook types with `default_install_hook_types: [pre-commit, pre-push]`. The pre-commit framework stays the one definition of the gate (ADR-0019); lefthook or husky would split it across two hook runners.
2. **Keep CI complete.** The CI job must then also run the pre-push stage (`pre-commit run --all-files --hook-stage pre-push`), so no check is lost in CI. `tools/quality/check-git-hooks.sh` must also check that the pre-push hook is installed.

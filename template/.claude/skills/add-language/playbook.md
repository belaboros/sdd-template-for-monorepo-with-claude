# Quality-gate playbook per language

How to set up each check. **Which** checks a language gets, and in which layer, is in [DeterministicGuardrails.md](DeterministicGuardrails.md) (*Current layers*); `/add-language` validates against it. The tools here are starting points: the final choice for each language is recorded in its ADR. Pin versions when you set them up.

The same structure applies to every language: a **formatter**, a **complexity linter**, a **type check**, a **boundary checker** generated from `components.json`, **dead-code, duplication and coverage checks**, a **dependency audit**, a **hello-world sample** so that every check has code to run on, a **metrics collector** that emits the snapshot schema, and **hooks** (Claude PostToolUse → pre-commit → CI).

## Hooks in CI, for every language (ADR-0019)
CI runs `.pre-commit-config.yaml` in the `Pre-commit hooks (all files)` job of `security.yml`; there is no separate job per language. Each language adds two things:
- **Toolchain setup** in that job, before `Run hooks`: a SHA-pinned setup action plus a locked install that runs no install scripts.
- **A guard hook** that runs first and fails with the install command when the tools are missing or older than the lockfile: `tools/quality/require-tools.sh --install "<cmd>" [--lock <lockfile> --stamp <file the install writes>] <tool>...`. Pass `--lock`/`--stamp` only when the install reliably rewrites the stamp file (npm does: `node_modules/.package-lock.json`); otherwise leave them out.

| Language | CI setup in the pre-commit job | Guard hook arguments |
|----------|--------------------------------|----------------------|
| js-ts (npm) | `actions/setup-node` (`cache: npm`), then `npm ci --ignore-scripts` | `--install "npm ci" --lock package-lock.json --stamp node_modules/.package-lock.json node_modules/.bin/prettier node_modules/.bin/eslint node_modules/.bin/tsc node_modules/.bin/vitest node_modules/.bin/depcruise node_modules/.bin/knip node_modules/.bin/jscpd` |
| Python (uv) | `astral-sh/setup-uv`, then `uv sync --frozen --no-install-project` | `--install "uv sync --frozen" .venv/bin/ruff .venv/bin/mypy .venv/bin/pytest .venv/bin/lint-imports .venv/bin/deptry .venv/bin/vulture .venv/bin/pip-audit` (jscpd runs as a `language: node` hook, which pre-commit installs itself) |
| Go | `actions/setup-go` (`cache: true`), then `go mod download` | `--install "go install <tools>" golangci-lint deadcode go-test-coverage govulncheck` (Go's module cache needs no lockfile check) |
| Rust | toolchain from `rust-toolchain.toml`, `cargo fetch --locked` | `--install "cargo install --locked cargo-nextest cargo-llvm-cov cargo-deny cargo-audit cargo-machete" cargo cargo-nextest cargo-llvm-cov cargo-deny cargo-audit cargo-machete` (jscpd runs as a `language: node` hook) |

## Sample, for every language (ADR-0021)
`/add-language` runs before any code in the language exists, and several checks fail with nothing to check (`tsc` stops with "No inputs were found", pytest exits 5 when it collects no tests, nextest fails with no tests). So each language gets a permanent sample in `tools/quality/<language>/sample/`: a main file whose function prints `Hello world!`, and a test that captures standard output and checks it. Every tool's scope includes it (type check, linter, formatter, tests and coverage, dead-code and duplication checks). It is not a component, so the boundary checker and `components.json` ignore it. No test setting that lets an empty suite pass is needed, and none is added.

| Language | Sample | Test that checks standard output |
|----------|--------|----------------------------------|
| js-ts | `hello.ts`: `export function main(): void` that calls `console.log("Hello world!")`; list it as a knip entry | `hello.test.ts`: `vi.spyOn(console, "log")`, call `main()`, expect the spy to have been called with `"Hello world!"` |
| Python | `hello.py`: `def main() -> None` that calls `print("Hello world!")`, plus `if __name__ == "__main__": main()` | `test_hello.py`: call `main()` with pytest's `capsys` fixture and check `capsys.readouterr().out == "Hello world!\n"` |
| Go | `hello.go` in its own `package main`: `func Hello()` that calls `fmt.Println("Hello world!")`, called from `main()` | `hello_test.go`: `func ExampleHello()` that calls `Hello()` and ends with the comment `// Output: Hello world!` |
| Rust | a workspace member crate `hello-sample` whose `src/main.rs` prints `Hello world!` with `println!` | `tests/stdout.rs`: run `env!("CARGO_BIN_EXE_hello-sample")` with `std::process::Command` and check its stdout |

## Security, for every language (ADR-0008)
Each new language also adds:
- **Dependency audit:** `pip-audit` (Python), `npm audit --audit-level=high` (JS/TS), `govulncheck` (Go), `cargo audit` / `cargo deny` (Rust), as a pre-commit hook and in CI.
- **Static security analysis:** `bandit` or ruff's `S` rules (Python), `eslint-plugin-security` (JS/TS), `gosec` via golangci-lint (Go), clippy (Rust). Optionally a GitHub CodeQL workflow for the language.
- **Dependabot:** a `package-ecosystem` entry in `.github/dependabot.yml` with the same 7-day cooldown.
- A lockfile, committed.

## Python (`python`)
| Need | Tool |
|------|------|
| Lint + CC | `ruff`: rule `C901` with `max-complexity = 10`; also `PLR0912` (branches), `PLR0913` (arguments), `PLR0915` (statements) |
| CC report | `radon cc -j` or `lizard` (functions with CC 11–15 are warnings in the report) |
| Boundaries / cycles | `import-linter`: `layers`, `independence` and `forbidden` contracts generated from `components.json`; runs as `lint-imports` |
| Ca / Ce graph | `grimp` (the import-graph library behind import-linter): build the graph, then map modules to components |
| Types | `mypy` or `pyright` (strict), which keeps interfaces honest |
| Format | `ruff format` |
| Dead code / unused deps | `vulture` (with a whitelist file for false positives), `deptry` |
| Duplication | `jscpd` as a `language: node` pre-commit hook |
| Coverage | `pytest-cov`: `--cov-fail-under` in `pyproject.toml` |
| Security | ruff `S` rules, `pip-audit` |
| Abstractness | count `abc.ABC` and `typing.Protocol` classes |

## JavaScript / TypeScript (`js-ts`)
| Need | Tool |
|------|------|
| Lint + CC | ESLint: `complexity: ["error", 15]` plus warn at 10, `max-depth`, `max-params`, `max-lines-per-function` |
| Typed rules | typescript-eslint `strictTypeChecked`, eslint-plugin-sonarjs (`cognitive-complexity`), eslint-plugin-security |
| Types | `tsc --noEmit` over the whole project (`--incremental` in large repos) |
| Format | Prettier (`prettier --check`) |
| Dead code / unused deps | knip |
| Duplication | jscpd |
| Coverage | Vitest `coverage.thresholds` in `vitest.config.*` |
| Security | `npm audit --audit-level=high` |
| Boundaries / cycles | `dependency-cruiser`: `no-circular`, plus `forbidden` / `allowed` rules generated from `components.json`; optionally `eslint-plugin-boundaries` for in-editor feedback |
| Ca / Ce graph | `depcruise --output-type json`; its `--metrics` option also reports Ca/Ce/I per folder |
| Abstractness | count TS `interface`s and abstract classes |
| Hooks | `pre-commit`, shared across languages (ADR-0019); not `husky` + `lint-staged`, which would split the gate |

## Go (`go`)
| Need | Tool |
|------|------|
| Lint + CC | `golangci-lint` with `gocyclo` / `cyclop` (max 10/15) and `gocognit` |
| Format | `gofmt` / `goimports` (or `gofumpt`) |
| Dead code / unused deps | `deadcode`, `go mod tidy -diff`, golangci-lint `unused` |
| Duplication | golangci-lint `dupl` |
| Coverage | `go test -race -coverprofile`, then `go-test-coverage` with a threshold |
| Security | golangci-lint `gosec`, `govulncheck` |
| Boundaries | `depguard` rules per component generated from `components.json`; Go itself forbids import cycles between packages |
| Ca / Ce graph | `go list -json ./...` → the `Imports` of each package, mapped to components |
| Abstractness | count interface types |

## Rust (`rust`)
| Need | Tool |
|------|------|
| Lint + CC | `clippy` with `cognitive_complexity` enabled (`clippy.toml`: `cognitive-complexity-threshold`); `lizard` for McCabe CC |
| Format | `rustfmt` (`cargo fmt --check`) |
| Dead code / unused deps | rustc `dead_code` (as errors through clippy `-D warnings`), `cargo machete` |
| Duplication | `jscpd` as a `language: node` pre-commit hook |
| Tests + coverage | `cargo llvm-cov nextest --fail-under-lines` (one test run, with coverage) |
| Security | `#![forbid(unsafe_code)]` by default, `cargo audit`, `cargo deny check` |
| Boundaries / cycles | map each component to a **workspace crate**; Cargo forbids cycles between crates and `[dependencies]` makes the allowed edges explicit. Within a crate: `cargo-modules` |
| Ca / Ce graph | `cargo metadata --format-version 1` (between crates) plus `cargo modules dependencies` (within a crate) |
| Abstractness | count traits |

## Any other language
- `lizard` computes CC for most mainstream languages (C/C++, Java, C#, Kotlin, Swift, Ruby, PHP, Scala, …).
- For the dependency graph, use the language's own import or dependency tooling, or a parser-based script; map files to components through the `paths` globs.
- If there is no boundary checker, write a small script that checks the graph against `mayDependOn` and fails on violations or cycles.

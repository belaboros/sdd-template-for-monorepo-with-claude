# Quality-gate playbook per language

How to set up each check. **Which** checks a language gets, and in which layer, is in [DeterministicGuardrails.md](DeterministicGuardrails.md) (*Current layers*); `/add-language` validates against it. The tools here are starting points: the final choice for each language is recorded in its ADR. Pin versions when you set them up.

Where a language has a folder under [`reference/`](reference/), start from its files: they were tried in a generated project, where every check passed with only the sample and caught a deliberate violation. Its README says where each file goes. Tool names alone are not enough: several tools fail, or silently check nothing, when a folder is empty or not laid out the way they expect.

The same structure applies to every language: a **formatter**, a **complexity linter**, a **type check**, a **boundary checker** generated from `components.json`, **dead-code, duplication and coverage checks**, a **dependency audit**, a **hello-world sample** so that every check has code to run on, a **metrics collector** that emits the snapshot schema, and **hooks** (Claude PostToolUse → pre-commit → CI).

## Hooks in CI, for every language (ADR-0019)
CI runs `.pre-commit-config.yaml` in the `Pre-commit hooks (all files)` job of `security.yml`; there is no separate job per language. Each language adds two things:
- **Toolchain setup** in that job, before `Run hooks`: a SHA-pinned setup action plus a locked install that runs no install scripts.
- **A guard hook** that runs first and fails with the install command when the tools are missing or older than the lockfile: `tools/quality/require-tools.sh --install "<cmd>" [--lock <lockfile> --stamp <file the install writes>] <tool>...`. Pass `--lock`/`--stamp` only when the install reliably rewrites the stamp file (npm does: `node_modules/.package-lock.json`); otherwise leave them out.

| Language | CI setup in the pre-commit job | Guard hook arguments |
|----------|--------------------------------|----------------------|
| js-ts (npm) | `actions/setup-node` (`cache: npm`), then `npm ci --ignore-scripts` | `--install "npm ci" --lock package-lock.json --stamp node_modules/.package-lock.json node_modules/.bin/prettier node_modules/.bin/eslint node_modules/.bin/tsc node_modules/.bin/vitest node_modules/.bin/depcruise node_modules/.bin/knip` (jscpd runs as the shared `language: node` hook) |
| Python (uv) | `astral-sh/setup-uv`, then `uv sync --frozen --all-packages` (`--no-install-project` would leave the apps and libraries out, so their tests fail with `No module named …`) | `--install "uv sync --frozen --all-packages" .venv/bin/ruff .venv/bin/radon .venv/bin/mypy .venv/bin/pytest .venv/bin/lint-imports .venv/bin/deptry .venv/bin/vulture .venv/bin/pip-audit` (jscpd runs as a `language: node` hook, which pre-commit installs itself) |
| Go | `actions/setup-go` (`cache: true`), then `go mod download` | `--install "go install <tools>" golangci-lint deadcode go-test-coverage govulncheck` (Go's module cache needs no lockfile check) |
| Rust | toolchain from `rust-toolchain.toml`, `cargo fetch --locked` | `--install "cargo install --locked cargo-nextest cargo-llvm-cov cargo-deny cargo-audit cargo-machete" cargo cargo-nextest cargo-llvm-cov cargo-deny cargo-audit cargo-machete` (jscpd runs as a `language: node` hook) |

## Sample, for every language (ADR-0021)
`/add-language` runs before any code in the language exists, and several checks fail with nothing to check (`tsc` stops with "No inputs were found", pytest exits 5 when it collects no tests, nextest fails with no tests). So each language gets a permanent sample in `tools/quality/<language>/sample/`: a main file whose function prints `Hello world!`, and a test that captures standard output and checks it. Every tool's scope includes it (type check, linter, formatter, tests and coverage, dead-code and duplication checks). It is not a component, so the boundary checker and `components.json` ignore it. No test setting that lets an empty suite pass is needed, and none is added.

| Language | Sample | Test that checks standard output |
|----------|--------|----------------------------------|
| js-ts | `hello.ts`: `export function main(): void` that calls `console.log("Hello world!")`; list it as a knip entry | `hello.test.ts`: `vi.spyOn(console, "log")`, call `main()`, expect the spy to have been called with `"Hello world!"` |
| Python | `hello.py`: `def main() -> None` that calls `print("Hello world!")`, plus `if __name__ == "__main__": main()`, which coverage's `exclude_also` skips. The sample is a module, not a package: pytest `pythonpath`, mypy `mypy_path` and deptry `known_first_party` name its folder ([`reference/python/`](reference/python/)) | `test_hello.py`: call `main()` with pytest's `capsys` fixture and check `capsys.readouterr().out == "Hello world!\n"` |
| Go | `hello.go` in its own `package main`: `func Hello()` that calls `fmt.Println("Hello world!")`, called from `main()` | `hello_test.go`: `func ExampleHello()` that calls `Hello()` and ends with the comment `// Output: Hello world!` |
| Rust | a workspace member crate `hello-sample` whose `src/main.rs` prints `Hello world!` with `println!` | `tests/stdout.rs`: run `env!("CARGO_BIN_EXE_hello-sample")` with `std::process::Command` and check its stdout |

## Security, for every language (ADR-0008)
Each new language also adds:
- **Dependency audit:** `pip-audit` (Python), `npm audit --audit-level=high` (JS/TS), `govulncheck` (Go), `cargo audit` / `cargo deny` (Rust), as a pre-commit hook and in CI.
- **Static security analysis:** `bandit` or ruff's `S` rules (Python), `eslint-plugin-security` (JS/TS), `gosec` via golangci-lint (Go), clippy (Rust). Its findings must be **errors**: a preset that only warns (eslint-plugin-security's `recommended` sets every rule to `warn`) is raised to `error`, or the check never fails. Optionally a GitHub CodeQL workflow for the language.
- **Dependabot:** a `package-ecosystem` entry in `.github/dependabot.yml` with the same 7-day cooldown.
- A lockfile, committed.

## Ignored files, for every language
Each language adds its install folders and tool output to `.gitignore`, in the *Tool output* section under a `# <language>` comment. Never append them at the end: the data section must stay last, because `tools/monorepo/new.sh` adds its lines there.

| Language | Lines |
|----------|-------|
| js-ts | `node_modules/`, `coverage/` |
| Python | `.venv/`, `__pycache__/`, `.coverage`, `htmlcov/`, `.mypy_cache/`, `.ruff_cache/`, `.pytest_cache/` |
| Go | `coverage.out` (or the coverage profile name the hook writes) |
| Rust | `target/` |

## Python (`python`)
Start from [`reference/python/`](reference/python/). One uv workspace holds every Python app and library: one `pyproject.toml` per member, one lockfile, one `.venv`.

| Need | Tool |
|------|------|
| Lint + CC | `ruff`: rule `C901` with `max-complexity = 15` fails above 15; also `PLR0912` (branches), `PLR0913` (arguments), `PLR0915` (statements) |
| CC warning | ruff has one level per rule, so the warning above 10 is a second tool: a pre-commit hook `radon cc --min C --show-complexity` with `verbose: true`, which lists every function with CC 11 or more and always exits 0 (radon's rank C starts at 11). `radon cc -j` or `lizard` also feed the metrics report |
| Workspace | uv workspace whose `members` list is written by `sync_workspace.py` (hook `python-workspace`) from the `apps/*/` and `libs/*/` folders that have a `pyproject.toml`; it also runs `uv lock --check`. Not globs: uv stops on every folder a glob matches that has no `pyproject.toml` (`libs/contracts/`, a freshly scaffolded app, an app in another language). Each member's package has an empty `py.typed`, or mypy skips imports between members |
| Boundaries / cycles | `import-linter`, with contracts generated from the `components.json` files at run time by `check_boundaries.py`: `forbidden` for every dependency not in `mayDependOn` and for a library's modules outside its `public` entry points (import-linter has no notion of public entry points), `independence` between apps, `acyclic_siblings` (import-linter 2.17 or later) for cycles. It reports that there is nothing to check until the first Python package exists |
| Ca / Ce graph | `grimp` (the import-graph library behind import-linter): build the graph, then map modules to components |
| Types | `mypy --strict` through `check-types.sh`, which passes only the `src/` folders that exist: mypy fails on an empty folder and on a glob that matches nothing, and pointing it at the whole repo makes it find each package twice |
| Format | `ruff format` |
| Dead code / unused deps | `vulture` (with a whitelist file for false positives); `deptry` through `check-deps.sh`, once per workspace member, because one run at the root sees every import between members as undeclared |
| Duplication | `jscpd` as a `language: node` pre-commit hook |
| Tests + coverage | `pytest` + `pytest-cov` through `check-tests.sh`, with one `--cov` per existing `src/` folder and `fail_under = 80` in `pyproject.toml`. A `--cov` on a parent folder leaves out every file no test imports, because `src/` has no `__init__.py`, so an untested new file would pass unseen |
| Security | ruff `S` rules, `pip-audit` |
| Abstractness | count `abc.ABC` and `typing.Protocol` classes |

## JavaScript / TypeScript (`js-ts`)
Start from [`reference/js-ts/`](reference/js-ts/). npm workspaces (`apps/*`, `libs/*`) hold every JS/TS app and library; npm skips folders without a `package.json`, so apps in other languages do no harm.

| Need | Tool |
|------|------|
| Lint + CC | ESLint: `complexity: ["error", 15]` fails above 15; `sonarjs/cyclomatic-complexity: ["warn", { threshold: 10 }]` warns above 10 (one ESLint rule has only one level, so the warning needs a second rule); `max-depth`, `max-params`, `max-lines-per-function` |
| Typed rules | typescript-eslint `strictTypeChecked`, eslint-plugin-sonarjs (`cognitive-complexity`), eslint-plugin-security with every rule of its preset raised to `error` for `apps/` and `libs/` (config files may read computed paths): `rules: Object.fromEntries(Object.keys(security.configs.recommended.rules).map((r) => [r, "error"]))`. `detect-object-injection` gives false positives on plain `obj[key]`; if it is turned off, the language's ADR says why |
| Types | `tsc --noEmit` over the whole project (`--incremental` in large repos) |
| Format | Prettier (`prettier --check`), with the hook's `files:` limited to JS/TS (`'\.[cm]?[jt]sx?$'`) and a `.prettierignore` for `node_modules/`, `coverage/`, the lockfile and `*.md`, so it never reformats template files |
| Dead code / unused deps | knip |
| Duplication | jscpd, as the one `language: node` hook shared with the other languages |
| Coverage | Vitest `coverage.thresholds` in `vitest.config.*`; `coverage.include` lists the source globs, so a file no test imports counts at 0 % |
| Security | `npm audit --audit-level=high` |
| Boundaries / cycles | `dependency-cruiser`: `no-circular`, plus `forbidden` rules generated from the `components.json` files at run time by `.dependency-cruiser.cjs`; a library with an empty `public` gets no internal rule yet. Optionally `eslint-plugin-boundaries` for in-editor feedback |
| Ca / Ce graph | `depcruise --output-type json`; its `--metrics` option also reports Ca/Ce/I per folder |
| Abstractness | count TS `interface`s and abstract classes |
| Hooks | `pre-commit`, shared across languages (ADR-0019); not `husky` + `lint-staged`, which would split the gate |

## Go (`go`)
Draft, not yet tried in a generated project (ADR-0021).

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
Draft, not yet tried in a generated project (ADR-0021).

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

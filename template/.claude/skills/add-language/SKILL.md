---
name: add-language
description: Set up the quality gate (formatter, complexity and coupling linters, type check, boundary rules, dead-code, duplication and coverage checks, dependency audit, metrics collector, pre-commit, Claude hooks, CI) for a programming language before any code in it is written, and validate it against DeterministicGuardrails.md. Use when the user runs /add-language, or when the check-language-registered hook blocks a write.
argument-hint: <language, e.g. python | js-ts | rust | go>
disable-model-invocation: true
---

Introduce the language `$ARGUMENTS` with its quality gate (ADR-0006, ADR-0021). **What** to set up is the language's column of the *Current layers* table in [DeterministicGuardrails.md](DeterministicGuardrails.md); **how** (tool configs, CI setup, guard arguments) is in [playbook.md](playbook.md), and for a language with a folder under [reference/](reference/), in tested files to copy. For a language that has no column there, pick the equivalent tool for each row of *What each check covers*. The Rust and Go columns are a draft that has not been tried (ADR-0021): start from them, but expect to change tools, record every change in the ADR, and rely on the validation step.

1. **Decide.** Read `DeterministicGuardrails.md`, `playbook.md`, `docs/architecture/metrics/README.md`, the root `docs/architecture/components.json` and every `apps/*/docs/architecture/components.json`. The gate is repo-wide: one setup serves every app and library written in this language (ADR-0010). If apps need separate project files (e.g. one `pyproject.toml` or `package.json` per app), use the language's workspace feature so that one command lints and tests them all. Pick the tools, and pin the latest stable versions at setup time. If `reference/<language>/` exists, start from its files and record every change from them in the ADR. Ask the user about anything that is genuinely their choice (for example the package manager), and log each question and answer in the related idea's Q&A log.
2. **ADR.** Run `/adr Introduce <language> and its quality gate`, recording the tools, the versions, the coverage threshold and why they were picked. List every check from the language's column that is left out or replaced, with the reason (for example: no such tool exists for the language).
3. **Register.** Add `{name, extensions, added, adr, lint, metrics}` to `tools/quality/languages.json`. Use the same `name` that the case statement in `tools/quality/check-language-registered.sh` uses. This unblocks the write hook, so do it before creating any config file in that language.
4. **Sample.** Add the language's hello-world sample in `tools/quality/<language>/sample/` (playbook, *Sample*): a main file whose function prints `Hello world!` to standard output, and a test that captures standard output and checks it. It stays in the repo, so every check has code to run on from the start, before any app is written. Include it in the scope of every tool: type check, linter, formatter, tests and coverage, dead-code and duplication checks. It is not a component: it does not go into `components.json`, and no app or library may import it.
5. **Complexity.** Configure the linter to warn above CC 10 and fail above 15 (or as close as the tool allows), plus limits on nesting depth and parameter count.
6. **Boundaries.** Generate the boundary-checker config **from the `components.json` files at both levels**: (a) system level: an app may import only the libraries in its `mayDependOn`, only through their `public` entry points, and **never another app**; a library may import only the libraries in its own `mayDependOn`, the same way, and never an app; (b) app level: allowed dependencies between the app's components only. No cycles at either level. If the format allows, add a small generator script so the config never has to be maintained by hand.
7. **The other checks.** Set up every remaining check in the language's layer 1 cell: formatter, type check, tests with a coverage threshold (80 % of lines unless the user chooses otherwise), dead-code and unused-dependency checks, duplication check, dependency audit and static security analysis. Findings that should block are errors, not warnings, and each formatter and linter checks only this language's files (*Rules for every check*). Add the language's install folders and tool output to the *Tool output* section of `.gitignore` (playbook, *Ignored files*), never after the data section.
8. **Metrics collector.** Add a command that takes a `components.json` path and emits the snapshot JSON schema from `metrics/README.md`, so `/arch-metrics` can run it at system level and per app. If this is the first language, also build the shared merge/render step used by `/arch-metrics`.
9. **Hooks.** `.pre-commit-config.yaml` is the **one definition** of the gate, locally and in CI (ADR-0019). Every check sits in the layer of the *Current layers* table it is listed in; do not add a pre-push stage (that is the *Planned future layers* table, not set up yet).
   - `.pre-commit-config.yaml`: in one `repo: local` block, first a guard hook `<language>-tools` that runs `tools/quality/require-tools.sh` with the install command, the lockfile, the file the install writes and every tool the next hooks call (`language: script`, `pass_filenames: false`, the same `files:` pattern as the hooks it guards; the playbook has the line for each language). Then one hook for each check in the language's layer 1 cell, in that order. Tests must run **every** suite and fail if any failed: don't chain suites with `&&`, which skips the later ones after the first failure.
   - `.claude/settings.json`: add a `PostToolUse` hook (matcher `Write|Edit|MultiEdit`) that runs the language's layer 0 checks on the edited file, if it is in this language. It exits 2 with the findings on failure, and also exits 2 with the install command when the linter is not installed, so Claude fixes or installs straight away. It never passes silently. Keep the existing `PreToolUse` gate and the `SessionStart` hook check.
   - CI: **no job of its own.** In the `Pre-commit hooks (all files)` job of `.github/workflows/security.yml`, add the language's toolchain setup at the marked place, before `Run hooks`: a SHA-pinned setup action with the version from the ADR and its dependency cache, then the locked install without install scripts (playbook). Never add a language hook to `SKIP`. With a `pr-*` branching strategy that job is already a required check (`tools/bootstrap-github.sh`, ADR-0025), so the language's gate is enforced on `main` without new required checks.
   - Dependabot: add the language's `package-ecosystem` entry (playbook, "Security, for every language").
10. **Validate against `DeterministicGuardrails.md`.** Do not finish until every line below passes.
   1. **Checklist.** Make a table with one line per check in the language's column of the *Current layers* table (layers 0, 1 and 3), and for each line the file and hook id or CI step that runs it. A check with no hook is a failure, unless the ADR from step 2 records why it is left out.
   2. **Each check fails on purpose.** Add a temporary violation for each check, confirm the check fails on it, then remove it:
      - layer 0: edit a file with a lint error and a formatting error, and confirm the `PostToolUse` hook exits 2 with the findings;
      - formatting: a badly formatted file;
      - complexity: a function with CC > 15;
      - types: a type error;
      - boundaries: an import that breaks a boundary inside an app, an import from one app into another (scaffold two throwaway apps with `tools/monorepo/new.sh` if needed, and remove them after), and a cycle;
      - dead code and unused dependencies: an unused export or function, and an unused dependency in the manifest;
      - duplication: a copied block above the duplication threshold;
      - coverage: an untested function that takes coverage below the threshold, and a failing test in a later suite (to prove every suite runs);
      - static security: a known insecure call (for example `eval`, `subprocess(..., shell=True)`, `unsafe`, or a hard-coded credential pattern);
      - tools guard: with the tools missing (move the install folder aside), the `<language>-tools` hook fails with the install command.
      The dependency audit cannot be made to fail on demand: confirm it runs and passes.
   3. **Clean run.** Remove every temporary violation and throwaway app, so that the sample is the language's only code, then confirm that `pre-commit run --all-files` passes from a clean checkout with only the CI job's setup steps (or push the branch and check the `Pre-commit hooks (all files)` job).
   4. **Report** the checklist with, for each line, the command run and the result of steps 2 and 3.
11. **Document.** Write the build, test, lint and metrics commands and the language's coding conventions to `.claude/rules/<language>.md`, so they load only when Claude works on such files (ADR-0027). Start the file with `paths:` frontmatter that covers every extension registered in step 3 and the language's manifest, with each pattern quoted, for example:

    ```
    ---
    paths:
      - "**/*.py"
      - "**/pyproject.toml"
    ---
    ```

    In the Conventions section of the root `CLAUDE.md`, add one line only: the install, lint and test commands and the path of the rule file. Per-app commands go in `apps/<app>/CLAUDE.md`.

    Code that loads `.env` files itself must follow the order in ADR-0012. Run `/arch-metrics` to store the baseline snapshot.

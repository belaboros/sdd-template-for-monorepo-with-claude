# Python reference files

Tried and tested configuration for the Python gate ([ADR-0021](../../../../../docs/architecture/adr/0021-default-guardrails-per-language.md)). `/add-language python` copies these files instead of writing them from scratch, sets the versions, and records any change in the Python ADR. In a trial project, every check passed with only the sample and caught a deliberate violation of its own.

| File here | Goes to | Why it exists |
|-----------|---------|---------------|
| `pyproject.toml` | `pyproject.toml` | uv workspace, ruff, mypy, pytest, coverage and deptry settings |
| `member-pyproject.toml` | `apps/<name>/pyproject.toml`, `libs/<name>/pyproject.toml` | template for each Python app or library, with a `py.typed` marker in its package |
| `pre-commit-hooks.yaml` | `.pre-commit-config.yaml` | the hooks, in order |
| `sync_workspace.py` | `tools/quality/python/` | writes the workspace member list from the folders that have a `pyproject.toml`, and checks `uv.lock`; uv globs stop on folders without one |
| `check-types.sh` | `tools/quality/python/` | mypy over the `src/` folders that exist; mypy fails on an empty folder or a glob that matches nothing |
| `check-tests.sh` | `tools/quality/python/` | pytest with one `--cov` per `src/` folder; otherwise a file no test imports is left out of the coverage report |
| `check-deps.sh` | `tools/quality/python/` | deptry once per workspace member; one run at the root sees every import between members as undeclared |
| `check_boundaries.py` | `tools/quality/python/` | import-linter contracts generated from the `components.json` files at run time |
| `python-agent-hook.sh` | `tools/quality/` | the Claude Code `PostToolUse` hook (layer 0) |
| `jscpd.json` | `.jscpd.json` | duplication settings; if the file exists, add `python` to `format` and the Python paths to `pattern` |
| `sample/` | `tools/quality/python/sample/` | the hello-world sample and its test |

Make the copied `.sh` files executable. The hooks exclude `.claude/skills/`, so these copies are never checked as project code.

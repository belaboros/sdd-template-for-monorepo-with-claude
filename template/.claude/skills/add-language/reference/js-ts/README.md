# JS/TS reference files

Tried and tested configuration for the JS/TS gate ([ADR-0021](../../../../../docs/architecture/adr/0021-default-guardrails-per-language.md)). `/add-language js-ts` copies these files instead of writing them from scratch, sets the versions, and records any change in the JS/TS ADR. In a trial project, every check passed with only the sample and caught a deliberate violation of its own.

| File here | Goes to | Why it exists |
|-----------|---------|---------------|
| `package.json` | `package.json` | npm workspaces (`apps/*`, `libs/*`: npm skips folders without a `package.json`), scripts and pinned dev dependencies |
| `member-package.json` | `apps/<name>/package.json`, `libs/<name>/package.json` | template for each JS/TS app or library; code in `src/`, entry point `src/index.ts` or `src/main.ts`, tests next to it as `*.test.ts` |
| `pre-commit-hooks.yaml` | `.pre-commit-config.yaml` | the hooks, in order |
| `eslint.config.mjs` | `eslint.config.mjs` | complexity (fail above 15, warn above 10), `strictTypeChecked`, sonarjs, and eslint-plugin-security with its rules raised to errors |
| `tsconfig.json` | `tsconfig.json` | strict type check over every `src/` and the sample; `tsc` stops with "No inputs were found" without the sample |
| `vitest.config.ts` | `vitest.config.ts` | tests and an 80 % line threshold; coverage `include` makes files no test imports count at 0 % |
| `dependency-cruiser.cjs` | `.dependency-cruiser.cjs` | boundary rules generated from the `components.json` files at run time |
| `knip.json` | `knip.json` | dead code and unused dependencies per workspace; the sample is an entry |
| `prettierignore` | `.prettierignore` | keeps Prettier off the lockfile, Markdown and the template's files |
| `jscpd.json` | `.jscpd.json` | duplication settings; if the file exists, extend its `pattern` with the JS/TS paths |
| `js-ts-agent-hook.sh` | `tools/quality/` | the Claude Code `PostToolUse` hook (layer 0) |
| `sample/` | `tools/quality/js-ts/sample/` | the hello-world sample and its test |

Make the copied `.sh` file executable. The hooks, ESLint, knip and Prettier skip `.claude/`, so these copies are never checked as project code. jscpd runs as one `language: node` hook for every language; in a project that also has Python, keep one `jscpd` hook whose `files:` covers both, and one `.jscpd.json` whose `pattern` covers both (for example `{apps,libs,tools/quality/*/sample}/**/*.{ts,tsx,py}`).

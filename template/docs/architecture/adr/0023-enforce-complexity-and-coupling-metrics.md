# ADR-0023: Enforce complexity and coupling metrics with deterministic gates, and never let them get worse

- **Status:** proposed
- **Scope:** system
- **Date:** 2026-12-04
- **Related:** extends [ADR-0005](0005-modularity-metrics.md) (adds a metric and changes one threshold) and [ADR-0006](0006-enforce-modularity-per-language.md); runs in the gate of [ADR-0019](0019-one-ci-gate-for-every-language.md); adds to [ADR-0021](0021-default-guardrails-per-language.md)

## Context
The goal is maintainable code with high cohesion and low coupling, kept so by checks that give the same answer every time. ADR-0005 defines the metrics and thresholds in `docs/architecture/metrics/README.md`, but only part of them is enforced:

| Metric | Threshold | Enforced today |
|---|---|---|
| Cyclomatic complexity (CC) | warn > 10, fail > 15 | yes: each language's linter, after every Claude edit, at commit and in CI |
| Cognitive complexity | none | no; tools are named in `DeterministicGuardrails.md`, without a limit, and Python has none |
| Efferent coupling (Ce) | warn 5–7, fail > 7 | no; only measured by `/arch-metrics` |
| Afferent coupling (Ca) | none ("shown for context") | no |
| Stable Dependencies violations | warn ≥ 1 | no; only measured by `/arch-metrics` |

`/arch-metrics` is a skill that Claude follows, run on demand or by `/review-spec`. It is a report, not a gate: nothing stops a commit that raises Ce above 7. The boundary checkers set up by `/add-language` already block dependencies that are not in `mayDependOn`, and cycles. And metrics that stay inside the warn range can still creep up one change at a time.

## Decision
1. **Cognitive complexity is a metric**, per function: pass ≤ 10, warn 11–15, fail > 15, the same bands as CC (15 is also SonarSource's default). Each language's linter fails above 15: eslint-plugin-sonarjs `cognitive-complexity` (JS/TS), `complexipy` (Python, since ruff does not measure it), clippy `cognitive_complexity` (Rust), golangci-lint `gocognit` (Go). It runs wherever CC runs: after every Claude edit, at commit and in CI.
2. **Ce as designed is checked on the declarations.** `tools/monorepo/system-map.sh --check` counts each component's `mayDependOn`, in the root `components.json` and in every `apps/<app>/docs/architecture/components.json`, and fails above 7 and warns above 4. It runs at commit and in CI (it already does), and as a Claude `PostToolUse` hook when Claude edits a `components.json`. Because the boundary checker blocks every undeclared dependency, Ce in the code can never be higher than Ce as designed.
3. **Ce, Ca and stability as built are checked on the code** by a new script, `tools/quality/check-metrics.sh`, which is a pre-commit hook (on source files and `components.json`) and so also runs in CI's required job (ADR-0019). It:
   1. runs the metrics command of every registered language (`metrics` in `tools/quality/languages.json`) at system level and for each app;
   2. merges the languages with `jq` into one graph per level (counts summed per component, edges unioned, I, cycles and violations recomputed);
   3. applies the thresholds from `metrics/README.md`, fails on any failure and prints the warnings. It writes nothing; snapshots stay the job of `/arch-metrics`.
4. **Ca gets no hard limit**, because a widely used library is normal. Its health is checked through stability instead: a **Stable Dependencies violation (depending on a less stable component) now fails** instead of warning, and a component with distance D > 0.5 warns.
5. **Ratchet: metrics never get worse.** `check-metrics.sh` compares the result with the newest snapshot in `metrics/history/` at each level, and fails when it is worse: more warnings, a component's Ce higher, a new function over the warn threshold, or a lower result. Accepting a new warning means committing a new snapshot with `/arch-metrics`, together with the one-line justification `metrics/README.md` already requires, so the acceptance is visible in review.
6. **`/arch-metrics` calls the same script** for its numbers and keeps what needs judgement: the dated snapshot, `latest.md`, the coupling diagrams and the explanation of failures.
7. **Not after every edit, except declarations.** Coupling needs the whole dependency graph, which is too slow after each edit. After an edit Claude gets CC and cognitive complexity from the linter, and `system-map.sh --check` when it changes a `components.json`.

## Alternatives considered
| Option | Pros | Cons | Why not chosen |
|--------|------|------|----------------|
| Keep `/arch-metrics` as the only check | Nothing to build | Not a gate; runs only when someone starts it | The gap this ADR closes |
| A hosted quality service (SonarQube, Code Climate) | Ready-made metrics and quality gates | External service; results outside the repo; per-component coupling not modelled | Rejected in ADR-0005 for the same reasons |
| A hard limit on Ca | Simple | Punishes the shared libraries that should be widely used | Stability (SDP, D) is the meaningful rule for Ca |
| Only fixed thresholds, no ratchet | Simpler | Metrics drift inside the warn range unnoticed | The ratchet makes every step visible |
| Coupling checks after every Claude edit | Earliest feedback | Whole-graph analysis takes too long per edit | Commit and CI are early enough; declarations are checked per edit |

## Consequences
- **Positive:** all four metrics (CC, cognitive complexity, Ce, Ca through stability) are enforced by tools, not by review; a design that is too coupled fails before code is written; metrics can only improve or stay, unless a new baseline is committed on purpose.
- **Negative / trade-offs:** commits get slower by the metrics run; the ratchet needs a committed baseline snapshot per level, and accepting a warning takes an extra step; changing SDP from warn to fail changes a threshold of ADR-0005.
- **Follow-up:** add cognitive complexity and the SDP change to `metrics/README.md`; extend `system-map.sh` with the Ce count at both levels and a `PostToolUse` hook for `components.json`; add `tools/quality/check-metrics.sh` and its pre-commit hook; update `DeterministicGuardrails.md`, the playbook (cognitive complexity tool per language) and `/add-language` (the tools, the metrics hook, and a deliberate violation for each: cognitive complexity over 15, Ce over 7, an SDP violation, a ratchet regression); make `/arch-metrics` use the script; store the first baseline snapshot when the first language is added.

# ADR-0021: Set up a fixed list of deterministic guardrails per language, and validate against it

- **Status:** proposed
- **Scope:** system
- **Date:** 2026-12-04
- **Related:** extends [ADR-0006](0006-enforce-modularity-per-language.md) and [ADR-0008](0008-security-checks-for-a-public-repository.md); keeps the one gate of [ADR-0019](0019-one-ci-gate-for-every-language.md); e2e tests in [ADR-0022](0022-e2e-tests-in-their-own-ci-job.md), metric gates in [ADR-0023](0023-enforce-complexity-and-coupling-metrics.md), pre-push layer in [ADR-0024](0024-split-checks-into-pre-commit-pre-push-and-ci.md)

## Context
`/add-language` set up complexity linting, boundary rules, a type check, tests, static security analysis and a dependency audit, and proved the complexity and boundary rules with deliberate violations. Several checks that catch common agent mistakes were missing: formatting, dead code and unused dependencies, duplicated code and a coverage threshold. The playbook described tools per language, but nothing said which checks were required, so two languages in one project could end up with different protection, and nothing showed afterwards whether a check had been left out.

## Decision
1. **One list.** [`.claude/skills/add-language/DeterministicGuardrails.md`](../../../.claude/skills/add-language/DeterministicGuardrails.md) lists, per language (JS/TS, Python, Rust, Go), the checks for each layer: agent-time (Claude `PostToolUse` hook), pre-commit, pre-push and CI. Its *Current layers* table is what `/add-language` sets up; the playbook says how.
2. **The required checks.** Every language gets a formatter, complexity linting, a type check, boundary rules, a dead-code and unused-dependency check, a duplication check, tests with a coverage threshold (default: 80 % of lines), static security analysis and a dependency audit. The formatter, dead-code, duplication and coverage checks are new.
3. **Changing the list.** The categories in point 2 and the default coverage threshold are the decision: removing a category or changing the default needs a new ADR. Changing a tool, or adding a check, in `DeterministicGuardrails.md` does not.
4. **Layers.**
   1. Every language check is a pre-commit hook, and CI runs the same hooks over all files (ADR-0019). There is no pre-push layer; [ADR-0024](0024-split-checks-into-pre-commit-pre-push-and-ci.md) proposes one, and the *Planned future layers* table sketches it. That table is a direction, not a decision.
   2. E2E tests are **not** a pre-commit hook: they run in their own CI job ([ADR-0022](0022-e2e-tests-in-their-own-ci-job.md)).
   3. Speed budgets per layer are guidelines. A large project takes longer, and no check is dropped to meet a budget.
5. **A hello-world sample keeps every check fed.** `/add-language` runs before any code in the language exists, and several checks fail when there is nothing to check (in a trial, `tsc` and dependency-cruiser stopped with "No inputs were found"; pytest and nextest fail with no tests). So `/add-language` adds a permanent sample in `tools/quality/<language>/sample/`: a main file whose function prints `Hello world!`, and a test that checks standard output. Every tool's scope includes it; it is not a component. No setting that lets an empty test suite pass is used, so the gate fails if the tests ever disappear.
6. **Validated before `/add-language` finishes.** The skill builds a checklist with one line per check in the language's column and the hook that runs it, proves each check with a deliberate violation, and reports the result. A check left out is allowed only when the language's ADR records why.

## Alternatives considered
| Option | Pros | Cons | Why not chosen |
|--------|------|------|----------------|
| Leave the checks to each language's ADR (no fixed list) | No new file; full freedom per language | Protection differs between languages; a missing check is not visible | The situation this ADR changes |
| Split now into pre-commit, pre-push and CI | Faster commits | Needs a second hook type installed in every clone and a change to the CI job; a clone without the pre-push hook checks less | Do it once the checks themselves are settled; recorded as the planned layers and ADR-0024 |
| lefthook or husky + lint-staged for the language hooks | Popular in JS/TS | A second hook runner next to pre-commit splits the gate | Against ADR-0019 |
| Keep the playbook as the only guide | No new file | No list to validate against; checks get left out silently | The missing checks are the problem |
| Let empty suites pass (`passWithNoTests`, `--no-tests=pass`) instead of a sample | No extra files | Needs a different setting per tool, does not help `tsc` or the boundary checker, and hides tests that disappear later | The sample fixes every check at once |
| The sample as an app in `apps/` | Shows the app layout | Adds an app nobody asked for to the system map; deleting it brings the empty-project failure back | The sample belongs to the gate, not to the architecture |

## Consequences
- **Positive:** every language gets the same kinds of protection; whatever is missing is visible in the checklist and the language's ADR.
- **Negative / trade-offs:**
  - pre-commit gets slower (tests, coverage, dead-code and duplication scans on every commit).
  - The dependency audit is the one check that is not deterministic: it asks a live advisory database, so a new advisory can fail a commit that changed nothing related, and it needs network. It stays at pre-commit until ADR-0024 moves it to CI.
  - jscpd needs Node.js. In Python and Rust projects it runs as a `language: node` pre-commit hook, so pre-commit installs Node.js itself. There is one jscpd hook per project, whose `files:` pattern grows with each language, never a second copy.
- **Follow-up:** try the list in a generated project before accepting this ADR. Projects that already added a language: run `copier update`, then add the missing checks from the language's column, record any left out in the language's ADR, and run the *Validate against DeterministicGuardrails.md* step of `/add-language` by hand.

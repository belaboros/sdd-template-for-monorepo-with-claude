# ADR-0020: Number ADRs by owner: the template uses 0001–0999, the project 1000 and up

- **Status:** accepted
- **Scope:** system
- **Date:** 2026-12-04
- **Related:** refines numbering in [ADR-0001](0001-record-architecture-decisions.md) and [ADR-0011](0011-two-level-documentation-and-architecture.md)

## Context
A generated project gets the template's ADRs in `docs/architecture/adr/`, and `copier update` brings in the ones the template adds later. The project's own `/adr` picked "the next free number in the folder", so both sides counted on from the same last number. After a project had written ADR-0018 and ADR-0019, the template also added an ADR-0018 and an ADR-0019. `copier update` then put two different decisions under one number, and every `ADR-0018` citation became ambiguous. The README index, which both sides add rows to, conflicted on every update.

## Decision
1. **Two ranges.** `0001`–`0999` belong to the template: only the template creates them, and only `copier update` brings them into a project. **Every ADR a project writes, at the root or in an app, is numbered from `1000` up**, by the next free number in that range in its folder.
2. **One rule for both levels.** App ADRs (`apps/<app>/docs/architecture/adr/`) also start at `1000`. The template ships none, but one rule means a number below 1000 always points to a template decision.
3. **Two index tables.** The root `README.md` index has a *Template ADRs* table, maintained by the template, and a *Project ADRs* table that the project fills. So `copier update` and the project don't edit the same lines.
4. **Superseding across ranges.** A project ADR may supersede a template ADR. Then the project changes only the template ADR's status line, as usual. That line may conflict on the next `copier update`; keep the project's version.

## Alternatives considered
| Option | Pros | Cons | Why not chosen |
|--------|------|------|----------------|
| A prefix for project ADRs (`P-0001`) | The owner is visible in the name | Breaks the plain 4-digit pattern that skills, links and sorting rely on | More churn than a number range |
| Template ADRs in their own folder | No shared folder at all | Two places to read decisions in order; links from every template file change | Bigger change; reading order gets harder |
| Leave it, and renumber on conflict | No rule to learn | Each `copier update` can renumber decisions already cited in specs, plans and commits | Citations must stay stable |

## Consequences
- **Positive:** `copier update` never creates a number the project already uses; a citation's number tells who owns the decision.
- **Negative / trade-offs:** the template has room for 999 decisions; a project's first ADR is `ADR-1000`, which looks odd at first.
- **Follow-up:** projects generated before this ADR renumber their own ADRs into the 1000 range once, in one change. Use `1000 + the old number` (`0018` → `1018`), so old citations stay easy to map. Rename the files, update every citation (`ADR-0018`, `<app>/ADR-0018`, links) across the repo, and move their rows to the *Project ADRs* table. Do it on a clean branch before the next `copier update`.

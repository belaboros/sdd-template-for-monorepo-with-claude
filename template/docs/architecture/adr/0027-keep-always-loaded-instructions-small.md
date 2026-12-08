# ADR-0027: Keep the always-loaded instructions small

- **Status:** accepted
- **Scope:** system
- **Date:** 2026-12-08
- **Related:** builds on [ADR-0011](0011-two-level-documentation-and-architecture.md) (nested `CLAUDE.md` files)

## Context
Claude Code loads the root `CLAUDE.md` into every session. It had grown to about 10 KB in a new project, and `/add-language` and `/plan` kept adding commands to it. Most of that is reference material that a given session doesn't need: it costs tokens, and long instructions are followed less reliably.

## Decision
Each instruction goes where it loads only when it is needed:

| Place | Loaded | Holds |
|-------|--------|-------|
| Root `CLAUDE.md` | every session | The rules, the workflow, a short map of the repo, and one line of commands per language |
| `.claude/rules/<topic>.md` with `paths:` | when Claude works on a matching file | Commands and conventions of a language or an area that spans folders |
| `apps/<app>/CLAUDE.md` | when Claude works in the app | The app's commands and rules, without repeating the root |
| `docs/`, READMEs | when read | Setup, maintenance and background |

Rules that must always hold stay in the root. `/add-language` and `/plan` write to these places. The template's smoke test fails if the root `CLAUDE.md` of a generated project is larger than 8 KB.

## Alternatives considered
| Option | Pros | Cons | Why not chosen |
|--------|------|------|----------------|
| Split the file with `@imports` | Easy to do | Imported files load at startup too | Saves nothing |
| Only nested `CLAUDE.md` files | One mechanism | A language's files are spread over `apps/`, `libs/` and `tools/`, so its rules would be repeated | Kept for apps only |

## Consequences
- **Positive:** fewer tokens in every session, and the rules stand out.
- **Negative / trade-offs:** a path-scoped rule is not in context until Claude touches a matching file, so the basic commands stay in the root. The size limit is checked in the template only, not in generated projects.
- **Follow-up:** existing projects move their own additions from the root `CLAUDE.md` to `.claude/rules/` when they run `copier update`, and shorten their existing app `CLAUDE.md` files by hand.

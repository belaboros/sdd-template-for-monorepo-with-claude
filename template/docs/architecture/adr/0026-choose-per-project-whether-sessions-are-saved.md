# ADR-0026: Choose per project whether sessions are saved at their end, and start with "don't save"

- **Status:** accepted
- **Scope:** system
- **Date:** 2026-12-07
- **Related:** supersedes point 1 of [ADR-0018](0018-ask-before-saving-a-session.md); its dialog stays, as one of three choices

## Context
Since ADR-0018 a dialog asks at the end of every session whether to save it. That is one fixed behaviour for every project. Some projects never keep sessions, so the dialog is only an interruption; others keep all of them and don't need the question.

## Decision
1. **One file decides:** `.bb-session-tools.json` in the repo root holds the project's default under `saveChatHistory`. `/bb-session-tools:set-default-for-saving-chat-history [true | false | ask]` from the plugin changes it.

   | Value | When a session ends |
   |-------|---------------------|
   | `"true"` | saved without asking |
   | `"false"` | not saved, nothing asked |
   | `"ask"` | the dialog of ADR-0018 asks; no answer means "don't save" |

2. **The hook applies it:** the `SessionEnd` hook runs `tools/sessions/save-session.sh --session-end`, which reads the file. A missing file or an invalid value means `ask`, so nothing is saved without a yes.
3. **New projects start with `false`.** Copier writes the file when it creates a project, and never on `copier update`: the file belongs to the project. An existing project without it keeps being asked.
4. **An explicit request always saves:** `/bb-session-tools:save-chat-history [name]` and manual runs of the script without `--session-end` ignore the default.

## Alternatives considered
| Option | Pros | Cons | Why not chosen |
|--------|------|------|----------------|
| The on-demand command obeys the default too | One rule for everything | With `false`, keeping a single session means changing the default twice | Typing the command already is the answer |
| A template file with `_skip_if_exists`, like `.bb-git-workflow.json` | Same mechanism as ADR-0025 | `copier update` would add `false` to existing projects and silently stop their dialog | Changes behaviour nobody chose |
| A copier question | Choice visible at creation | One more question, with an answer that is easy to change later | `false` fits most new projects |

## Consequences
- **Positive:** no dialog and no unwanted files in new projects; a project that wants its history sets it once, for every clone.
- **Negative / trade-offs:** with `false`, a session worth keeping is saved only if someone remembers to run the command. With `true`, sessions land in `docs/sessions/` unseen, so review them before committing, above all in a public repository.
- **Follow-up:** `docs/sessions/README.md` and `CLAUDE.md` describe the choice; ADR-0018's status line points here.

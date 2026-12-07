# ADR-0018: Ask before saving a session at its end; save on demand with the bb-session-tools plugin

- **Status:** accepted; point 1 superseded by [ADR-0026](0026-choose-per-project-whether-sessions-are-saved.md)
- **Scope:** system
- **Date:** 2026-11-29
- **Related:** supersedes points 1 and 4 of [ADR-0014](0014-save-each-session-once-with-subagent-output.md)

## Context
ADR-0014 saves every session: on demand with the project skill `/save-claude-chat-session [name]`, otherwise automatically through the `SessionEnd` hook. Two problems came up:
- Many sessions aren't worth keeping (a quick question, a `/clear` straight after starting), yet each one became a file in `docs/sessions/` that had to be deleted by hand.
- The `bb-session-tools` plugin's `/bb-session-tools:save-chat-history [name]` now writes the same file (`docs/sessions/YYYYMMDD-HHMMSS[-name]-<id8>.md`, with subagent output), so the project skill duplicated it.

## Decision
1. **Ask at the end:** the `SessionEnd` hook runs `tools/sessions/save-session.sh --ask`. The script shows a desktop dialog ("Save" / "Don't save"; `osascript` on macOS, `zenity` on Linux) and saves only on "Save". Cancelling, no answer within 50 seconds, or no dialog available all mean "don't save". It doesn't ask for a session that is already saved or has no requests.
2. **On demand:** `/bb-session-tools:save-chat-history [name]` from the plugin. The project skill `/save-claude-chat-session` is removed. A file saved by the plugin ends in `-<id8>.md`, so the hook sees it and neither asks nor saves again.
3. **Unchanged from ADR-0014:** the file format, subagent output (point 2) and the save-once guard in the script (point 3). Slash commands without a reply are still left out; the script no longer needs a special case for the removed command.

## Alternatives considered
| Option | Pros | Cons | Why not chosen |
|--------|------|------|----------------|
| Ask in the terminal (`/dev/tty`) | No GUI needed | No terminal in the IDE extensions; on `/clear` it would fight the running TUI | Doesn't work where most sessions run |
| Save on no answer | Nothing is lost by accident | Brings back the unwanted files | The user wants to decide each time |
| Keep the project skill next to the plugin | Works without the plugin | Two commands for one job | The plugin already does it |

## Consequences
- **Positive:** only sessions someone chose to keep end up in `docs/sessions/`. One command saves on demand in every repo.
- **Negative / trade-offs:** each session end that has something to save shows a dialog. Without a desktop (SSH, CI, containers) the hook never saves; use the plugin or run `tools/sessions/save-session.sh <session-id>` by hand. Saving on demand needs the `bb-session-tools` plugin, and re-running it replaces the session's file, unlike the script.
- **Follow-up:** `docs/sessions/README.md` and `CLAUDE.md` describe the new flow; ADR-0014's status line points here.

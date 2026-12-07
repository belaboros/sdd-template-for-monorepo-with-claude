# Sessions

One file per saved Claude Code session (ADR-0014, ADR-0018, ADR-0026): a short summary, the user's requests word for word, Claude's replies, and the prompt and replies of every subagent Claude launched (in collapsible blocks). Thinking, tool calls and tool output are left out, including the subagents' ones.

- **Save now:** `/bb-session-tools:save-chat-history [name]` (bb-session-tools plugin) saves the current session at once, whatever the default is. Running it again replaces that file.
- **At the end:** when a session nobody saved ends, the project's default in `.bb-session-tools.json` decides (`SessionEnd` hook → [tools/sessions/save-session.sh](../../tools/sessions/save-session.sh) `--session-end`, ADR-0026). Change it with `/bb-session-tools:set-default-for-saving-chat-history [true | false | ask]`:
  - `true`: the session is saved without asking.
  - `false` (new projects start with this): it isn't saved, and nothing is asked.
  - `ask` (also when the file is missing or invalid): a dialog asks. Cancel or no answer means it isn't saved. Without a desktop (SSH, CI) nothing is asked and nothing is saved.
- **Saved once:** if a file for the session already exists, the hook and manual runs of the script write nothing. To save a session anew, delete its file first.
- **Manually:** `tools/sessions/save-session.sh [--ask | --session-end] [--name NAME] [path/to/transcript.jsonl | session-id]`. Without a transcript it uses the newest session of this project.
- File name: `YYYYMMDD-HHMMSS[-name]-<first 8 characters of the session id>.md`; the time is the session's first request, in UTC, and the name is turned into a lowercase slug.
- Review before committing. These files are history, not the source of truth: specs, ADRs and idea files take precedence.

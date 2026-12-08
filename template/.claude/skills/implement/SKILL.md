---
name: implement
description: Implement the next open tasks of an approved plan, test-first. Use when the user runs /implement.
argument-hint: <spec number, e.g. 0001> [task id]
disable-model-invocation: true
---

Implement spec `$ARGUMENTS`.

1. Find the spec folder: `docs/specs/<number>-*/` or `apps/*/docs/specs/<number>-*/`. If the plan is not `approved`, stop. Read only what this session needs:
   - `tasks.md` in full, then choose this session's batch (step 3).
   - From `spec.md`: the goals, the non-goals, and the requirements, acceptance criteria and edge cases the batch covers. From `plan.md`: the approach, the sections the tasks name under `read:`, and the batch's rows of the file table and the Verification map. List the headings with `grep -n '^#'` and read by line range. If a task names no sections, pick them from the headings. If something stays unclear, read more instead of guessing.
   - The `CLAUDE.md` of every app involved, and `.claude/rules/<language>.md` (if it exists) for every language involved. The root `CLAUDE.md` is already loaded.
   - Architecture documents, ADRs and the idea file only when a task needs them, and then only the part it needs.
2. Set the idea's status to `in-progress`, in its file and in `docs/ideas/README.md`. Find the line with `grep` and change only that; do not read the whole idea file.
3. **Batch:** the next 3 to 5 unticked tasks that belong together, in order, or only the task named in the arguments. Say which tasks you took. For each task:
   - Write or extend the test that proves its acceptance criteria first, and confirm that it fails.
   - Implement just enough to make it pass. Stay inside the plan.
   - Run the task's check plus the full test suite and the quality gate (lint, complexity, boundary check; commands in `.claude/rules/<language>.md`). Tick the box only when they pass.
   - Run code with the app's environment: `tools/env/with-env.sh <app> -- <command>`. If a key is missing, run `tools/env/with-env.sh <app> --check` and ask the user to set it; never read `.env` files yourself.
   - Never import from another app. If you need its data, read the dataset through its contract; if you need its code, that is a plan change (move it to a library in `libs/`).
   - Never silence a complexity or boundary finding. Refactor instead: extract a function, move code to the component that owns it, or depend on a public entry point. If the fix needs a new dependency between components, a new dataset read or write, or a contract change, that is a plan change: ask, then update the `components.json` at the right level and add an ADR at the right level.
   - Make one commit per task when the user has asked for commits, with a message that names the task, e.g. `T2 (spec 0001): …`.
4. **Deviation:** if a task cannot be done as specified, or the spec turns out to be wrong, stop. Explain, ask with AskUserQuestion, log the question and answer in the idea file's `## Q&A log` (stage `implement`), update spec/plan/tasks, then continue.
5. **Stop after the batch**, or earlier, after a finished task, if the context has grown to about 150,000 tokens. A long session pays for its whole context again on every request. Do not start another batch in the same session, unless the user asks for it.
   - Unticked tasks left: write anything the next session must know and cannot see in the code under the task it concerns in `tasks.md`. Then report what is done and what is left, and suggest `/clear` and `/implement <number>`.
   - Every task ticked: run `/review-spec <number>`.

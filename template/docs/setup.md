# Setup and maintenance

## After cloning

1. `brew install gitleaks pre-commit jq && pre-commit install`
2. Run the install command of each registered language (Conventions in [CLAUDE.md](../CLAUDE.md)).
3. `cp .env.example .env` and fill it in. Apps layer their own `.env` on top (ADR-0012). Check an app's environment with `tools/env/with-env.sh <app> --check`.
4. Run every check: `pre-commit run --all-files`.

## GitHub protection

Run `tools/bootstrap-github.sh` after the first push, and again after changing the branching strategy. It applies the GitHub security settings (ADR-0009) and the protection of `main` that fits the strategy in [.bb-git-workflow.json](../.bb-git-workflow.json) (ADR-0025).

## Saving sessions

`.bb-session-tools.json` decides whether a session is saved when it ends: `true`, `false` or `ask` (no file means `ask`). Change it with `/bb-session-tools:set-default-for-saving-chat-history`; save on demand with `/bb-session-tools:save-chat-history [name]` (ADR-0026).

## Template updates

This project was generated from [sdd-template-for-monorepo-with-claude](https://github.com/belaboros/sdd-template-for-monorepo-with-claude). Pull template improvements with `copier update --trust` on a clean branch, and review the diff. Never edit `.copier-answers.yml` by hand.

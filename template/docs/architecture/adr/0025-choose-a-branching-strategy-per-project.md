# ADR-0025: Choose a branching strategy per project, and let one file decide it

- **Status:** accepted
- **Scope:** system
- **Date:** 2026-12-07
- **Related:** supersedes the branch protection and required approvals in [ADR-0009](0009-github-repository-protection.md) and point 1 of [ADR-0017](0017-finish-feature-branches-with-one-command.md); the other GitHub settings of ADR-0009 and the hook that protects `main` (ADR-0017, point 2) stay

## Context
ADR-0009 and ADR-0017 fix one way of working for every project: a feature branch, a pull request, and an automatic merge once CI passes. That doesn't fit every project. A small experiment doesn't need pull requests, a single developer may prefer to merge locally, and a team wants a person to review and merge. The way of working shows up in three places: the GitHub protection of `main`, the command that finishes work, and the docs. If each of them has its own copy of the choice, they drift apart, and the first sign is a rejected push.

## Decision
1. **Four strategies.**

   | Strategy | How finished work reaches `main` | GitHub protection of `main` |
   |----------|----------------------------------|-----------------------------|
   | `direct` | commit on `main`, push | no pull request and no checks required |
   | `local-merge` | merge a short-lived branch, or a permanent one such as `dev`, locally; push `main` | no pull request and no checks required |
   | `pr-auto-merge` (default) | pull request, merged by Claude once CI passes | pull request and checks required, 0 approvals |
   | `pr-human-merge` | pull request, reviewed and merged by a person | pull request and checks required, `requiredApprovals` approvals |

   Every strategy blocks force pushes to `main` and its deletion, also for admins.
2. **`.bb-git-workflow.json` is the only place that holds the choice.** Copier asks for the strategy and writes the file once; `copier update` never overwrites it. The answer in `.copier-answers.yml` is only the starting value.
3. **Everything else reads that file.** `/bb-git-workflow:finish [message]`, from the bb-git-workflow plugin (0.5.0 or later), follows the strategy; it replaces `/bb-git-workflow:commit-push-pr-merge`. `tools/bootstrap-github.sh` applies the matching protection, and stops if the file is missing or invalid. `CLAUDE.md` points to the file and doesn't name a strategy.
4. **Changing the strategy:** run `/bb-git-workflow:select-branching-strategy`, commit the file, then run `tools/bootstrap-github.sh` again. Moving from a `pr-*` strategy to `direct` or `local-merge` removes the CI gate from `main`, so record the reason in a project ADR.

## Alternatives considered
| Option | Pros | Cons | Why not chosen |
|--------|------|------|----------------|
| Keep one strategy for all projects | Nothing to choose | Forces pull requests on experiments, and gives teams no review step | The reason for this ADR |
| Render the strategy into the script and the docs from the Copier answer | No file to read at run time | Changing it later means `copier update` with new answers, and the copies can disagree | One file that is read is simpler |
| Derive the strategy from the GitHub protection | No config file | Needs network and admin rights, and can't tell `direct` from `local-merge` or a permanent work branch | Not enough information |
| Full Gitflow (release and hotfix branches) | Supports several maintained releases | Much more process | No project needs it yet |

## Consequences
- **Positive:** each project works the way that fits it; the command, the protection and the docs can't disagree about which strategy applies.
- **Negative / trade-offs:** with `direct` and `local-merge`, CI only reports after the push, so the local pre-commit hooks are the gate. With `requiredApprovals: 0`, GitHub can't tell a person's merge from one made with that person's credentials, so "a person merges" is a rule Claude follows, not one GitHub enforces; a single maintainer can't do better, because GitHub doesn't let authors approve their own pull request. CI runs on pushes to `main` and on pull requests, not on pushes to a permanent work branch.
- **Follow-up:** existing projects get `.bb-git-workflow.json` with `pr-auto-merge`, their current way of working, on the next `copier update`.

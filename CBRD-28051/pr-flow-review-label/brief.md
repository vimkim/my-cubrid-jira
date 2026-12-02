# Brief: give cubrid-pr-flow review Spaces a distinct label `<TICKET>-pr-<N>-review`

You are the Space Lead of a new Herdr Space opened for this one task. The user approved the goal. Work only in the repositories named below. Read `~/.claude/CLAUDE.md`, `~/.agents/references/git-workflow.md` and each repository's `AGENTS.md` before you edit it.

## Problem

Two Herdr Spaces had the same label `CBRD-28051-pr-8844`:

- `w2TN`: the implementation Space Lead (worktree `~/gh/cb/CBRD-28051`), named by the Commander and `cubrid-pr-patrol` by the `<TICKET>-pr-<N>` convention.
- `w2X4`: the `cubrid-pr-flow` self-review Space (review worktree `~/gh/cb/CBRD-28051-pr-8844`, `cubrid-role=review`).

People and tools cannot tell which one is the lead. Run `herdr workspace list` to see this.

## Goal

The review Space that `cubrid-pr-flow` creates or reuses gets the label `<TICKET>-pr-<N>-review`, or `PR-<N>-review` when there is no ticket. Implementation Spaces keep `<TICKET>-pr-<N>`. Review worktree paths and names do not change: `~/gh/cb/<TICKET>-pr-<N>` stays the same unless you show a strong reason to change it.

## Known code locations (verify them, and look for others)

- `/home/vimkim/gh/cubrid-pr-flow` (an installed uv tool; the user service `cubrid-pr-flow.service` is active):
  - `src/cubrid_pr_flow/executors.py`
    - `_is_review_space_label` (~L462)
    - `_resolve_review_space_label` (~L478). It takes `space_label` from `cubrid-worktree name --pr N --json`.
    - The existing-review-Space lookup (~L849, ~L896)
    - `expected_label` (~L984)
  - Its tests.
- `/home/vimkim/gh/cubrid-worktree`: `cubrid-worktree name --pr N --json` returns `space_label` equal to the worktree name. Decide whether the review `space_label` changes there, in pr-flow, or both. Make one source of truth.
- `/home/vimkim/gh/my-cubrid-skills/cubrid-pr-patrol/scripts/patrol_state.py`
  - L115 builds `<cbrd>-pr-<pr>`.
  - L165 matches Spaces with `(?:^|[-_])pr-<N>(?:$|[-_])`, which ALSO matches `…-pr-<N>-review`.
  - Patrol must never pick a `-review` Space as the implementation Space. Update its tests and `SKILL.md`.
- Search for other matches of the old label: hcmd and herdr-commander code, the `hcmd-*` skills, `cubrid-common` references, and `cubrid-review-intake`/`cubrid-review-flow`. For example, grep `-pr-` together with `space_label`/`label` across `~/gh/my-cubrid-skills`, `~/gh/cubrid-pr-flow`, `~/gh/cubrid-worktree`, and the source of the `hcmd` tool (`readlink -f $(command -v hcmd)`).

## Requirements

1. New review Spaces get the `-review` label.
2. Backward compatibility: pr-flow must still find and reuse an existing review Space with the legacy label `<TICKET>-pr-<N>`. It must not mistake an implementation Space for it. Identify the review Space by its cwd/worktree role (`cubrid-role=review`, or the review worktree path), not by the label alone. If it reuses a legacy-labelled review Space, rename it to the new label when herdr supports renaming a workspace label (check `herdr workspace --help`). Otherwise leave it alone. Do not create a duplicate.
3. Never rename, close, or send prompts to any Space other than review Spaces that pr-flow owns. Never touch implementation Spaces.
4. Add or adjust unit tests for:
   - the label builder
   - the review-Space matcher (new label, legacy label, and an implementation Space with the same base label in a different cwd)
   - the patrol matcher (excludes `-review`)
5. Run each repository's test suite and linters. Commit on a topic branch in a sibling worktree per the git workflow. These are Tier 1 personal repositories (confirm in each `AGENTS.md`). After the checks pass, fast-forward merge to main and push.

## Deploy carefully

- `cubrid-pr-flow` currently runs live flows. PR 8844 review attempt 6 is running in Space `w2X4`, and other PRs may also be active. Before you reinstall the tool (`uv tool install --reinstall` or the repo's just recipe) or restart `cubrid-pr-flow.service`:
  - Check `cubrid-pr-flow status` (or the equivalent) for reviews that are in progress.
  - Make sure the new code handles their legacy-labelled Spaces (requirement 2).
  - If a restart could interrupt an active review, do not restart. Report the condition and the exact deploy command for the user instead.
- Reinstall `cubrid-worktree` and sync the skills by their documented procedure.
- Do not rename `w2X4` or any live Space by hand.

## Out of scope

- Do not run `gh` mutations, CI, JIRA, or anything on CUBRID repositories.
- Do not edit the `CBRD-28051` worktrees.

## Report

Write `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/pr-flow-review-label/report.md`. Include:

- The design: the single source of truth for the label, and the legacy handling.
- The files changed in each repository, with commit SHAs and push results.
- The test and lint commands with their exit codes. Save the logs next to the report.
- The deploy status: what you reinstalled and restarted, or why you held back.
- Any remaining places that use the old convention.

End with a 3-line Korean summary.

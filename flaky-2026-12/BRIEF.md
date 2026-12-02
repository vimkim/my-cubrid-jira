# Worker brief: draft JIRA Sub-tasks for strict flaky TCs (2026-12)

You are a Pane Worker. Do only the work below. Do not create Herdr tabs or panes.

## Goal

For each TC in your assignment file, collect CI failure evidence and write a Korean
JIRA Sub-task draft. The lead reviews all drafts and creates the issues later.

- Parent issue: CBRD-28582 "[관리용] [EPIC] 2026년 12월 develop strict flaky 모음" (Task).
- Snapshot: `flaky-2026-12/blockers-snapshot.json` (cubrid-tc-health blockers --json,
  generated 2026-12-02T18:51:58Z, develop HEAD 09a34bf50c). Your TCs are in its `flaky`
  array. Each entry has `stats_14d.prs` (failed PRs), `fails`, `flaky_groups`, `signatures`, `notes`.

## Hard limits

- NO live JIRA writes. Do not run `cubrid-jira create/update/comment/link` with `--yes`.
- NO `cubrid-tcr link` or other tcr writes.
- NO git commit, rebase, push, or stash. The lead commits. Write only the files listed below.
- NO local reproduction runs (no builds, no cubrid-testkit). Use retained CI evidence only.
- Do not edit files of other workers. Write only files for your own TCs.

## Working directory

`/home/vimkim/gh/my-cubrid-jira-flaky-2026-12` (worktree of my-cubrid-jira).
Read its `AGENTS.md` first.

## Per-TC steps

`<id>` = file basename without extension (e.g. `cbrd_28061`). If the basename is
shorter than 6 characters or generic (e.g. `1061`, `2`), use `<parentdir>-<basename>`
(e.g. `_001_inner_join-1061`, `code_coverage-2`).

1. **Evidence.** Load skills `cubrid-tc-health`, `cubrid-tcc`, `cubrid-ci` as needed.
   - `cubrid-tc-health diagnose <path> --suite <suite> --json`
   - `cubrid-tcc history ...` / `cubrid-tcc status ...` for the pass/fail pattern.
   - Read the real failure output (answer diff, error log, core, timeout) of 2-3
     failing runs. Find what failed and whether failures share one signature.
   - Save each decisive result to `flaky-2026-12/evidence/<id>/` (command, exit code,
     relevant output excerpt). Cite these paths. Do not dump huge logs; excerpt.
2. **Verdict.** Choose one:
   - `draft`: real intermittent failure, no existing issue. Write a draft.
   - `existing`: an open or recently fixed CBRD issue already covers it. Give the key. No draft.
   - `pr_caused`: failures come only from PR(s) whose change explains them, not flakiness. No draft.
   - `hold`: evidence too weak or unreachable. Explain why. No draft.
3. **Draft** (verdict `draft` only). Load skills `cubrid-jira-issue-write` and `cubrid-jira-dup`.
   - Path: `issues/flaky-2026-12-<id>.md`.
   - Title (H1 and summary): `[TC][flaky] <file name with extension>: <증상 한 줄, 한다체>`.
     For short/generic names put the parent dir in: `[TC][flaky] _001_inner_join/1061.sql: ...`.
   - First line under the title: the full TC path in backticks, e.g.
     `` `shell/_06_issues/_26_2h/cbrd_28061/cases/cbrd_28061.sh` ``.
   - Follow the cubrid-jira-issue-write structure (한 줄 요약, Issue Triage block,
     AI-Generated Context divider). Keep it short: symptom, failure frequency in 14 days
     (fails / PRs / flaky groups), 2-3 example CI run URLs, the failure excerpt, known
     signature, and open questions for ANALYSIS. Do not claim a root cause you did not prove.
   - Never list more than 5 TC file paths in a body (dashboard matching rule).
   - Type: Sub-task, parent CBRD-28582. Do not set Planned Version(s).
   - Run `cubrid-jira-dup candidate-find issues/flaky-2026-12-<id>.md`. If a candidate
     really covers this TC, change the verdict to `existing` and delete the draft.
4. **Result file.** Write `flaky-2026-12/results/<id>.json`:

```json
{
  "id": "<id>",
  "suite": "shell|sql",
  "path": "<full TC path>",
  "verdict": "draft|existing|pr_caused|hold",
  "summary": "<proposed JIRA summary or empty>",
  "draft_file": "issues/flaky-2026-12-<id>.md or null",
  "existing_issue": "CBRD-n or null",
  "failure_signature": "<one line: what fails>",
  "relates_with": ["<other ids that fail in the same CI runs with the same cause>"],
  "dup_candidates": ["CBRD-n ..."],
  "evidence": ["flaky-2026-12/evidence/<id>/..."],
  "notes": "<anything the lead must know>"
}
```

## When done

After all your TCs have a result file, print one final summary table
(id, verdict, summary or reason) and stop.

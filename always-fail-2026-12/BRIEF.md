# Worker brief: classify 5 untriaged always-failing TCs (2026-12-03)

You are a Pane Worker. Do only the work below. Do not create Herdr tabs or panes.

## Goal

These TCs fail at a high rate in recent CUBRID CI and have no JIRA issue. They are
NOT flaky: no run group has both PASS and FAIL on the same engine + TC commit. Each
TC is a recent regression TC named after a CBRD issue. Decide for each TC why it fails
and propose the exact follow-up. The lead executes all writes.

Snapshot: `always-fail-2026-12/blockers-snapshot.json` (`untriaged_repeated` array;
`stats_14d.sample_runs` has run IDs, engine SHAs, PR numbers; `direct_shas` are develop runs).

| TC | origin issue | lead's first look (unverified) |
|---|---|---|
| `shell/_06_issues/_26_2h/cbrd_28271/cases/cbrd_28271.sh` | CBRD-28271 Resolved, fix 4a16c60cee (#8736, 2026-12-01) | failed engine 1ddaa3b9d1 (PR 8878) CONTAINS the fix: maybe not only a stale base |
| `shell/_06_issues/_26_2h/cbrd_28414/cases/cbrd_28414.sh` | CBRD-28414 Resolved, fix 9874899928 (#8774, 2026-12-02) | failed engines 276fcfca77, fa5c597ba2 lack the fix |
| `shell/_06_issues/_26_2h/cbrd_27966/cases/cbrd_27966.sh` | CBRD-27966 status Develop, no fix commit on origin/develop found | also fails on PR-less develop run 46449932502 (engine 9631b440cb): TC merged before the engine fix? |
| `shell/_06_issues/_26_2h/cbrd_27966_1/cases/cbrd_27966_1.sh` | same as above | same |
| `sql/_36_guava/cbrd_27428/cases/cbrd_27428.sql` | CBRD-27428 Resolved | last fail 2026-11-26, only passes since |

## Hard limits

- NO live JIRA writes (`cubrid-jira create/update/comment/link --yes`).
- NO `cubrid-tcr` writes (link, note, blocker, rule, signature). Propose exact commands instead.
- NO git commit, rebase, push, stash. Write only files listed below.
- NO local reproduction runs. Use retained CI evidence only.

## Working directory

`/home/vimkim/gh/my-cubrid-jira-always-fail-2026-12` (worktree of my-cubrid-jira). Read its `AGENTS.md`.
Engine source: `/home/vimkim/gh/cb/develop` (read only; `git fetch` is fine). Use
`git merge-base --is-ancestor <fix> <engine_sha>` to test whether a failing engine has the fix
(fetch PR heads with `git fetch origin pull/<n>/head` if a SHA is missing).

## Per-TC steps

Load skills `cubrid-tc-health`, `cubrid-tcc`, `cubrid-ci`, `cubrid-tcr` as needed.

1. **Evidence.** Pass/fail history per engine SHA (`cubrid-tcc history`), the TC's merge
   commit and date in the testcase repo, the engine fix commit and date, and the real
   failure output of 2-3 failing runs (NOK lines, diff, core). For EVERY failing engine
   SHA you can resolve, record whether it contains the fix. Save decisive results under
   `always-fail-2026-12/evidence/<id>/` and cite them.
2. **Verdict.** Choose one:
   - `stale_base`: fails only on engines that lack the fix; passes on engines that have it.
   - `tc_ahead_of_engine`: the engine fix is not on develop yet, so develop itself fails.
   - `real_defect`: fails on engines that contain the fix (the fix is incomplete, the TC is
     wrong, or a different defect). Write a JIRA draft (below).
   - `resolved`: no failure since a known change; nothing to track.
   - `existing`: another CBRD issue already covers it (run `cubrid-jira-dup`).
3. **Proposed actions.** For `stale_base` and `tc_ahead_of_engine`, read `cubrid-tcr blocker add --help`
   and existing blockers (`cubrid-tcr blockers`) and write the exact `cubrid-tcr blocker add ...`
   command (culprit/origin, fix issue, fix PRs, owner, unblock action) plus any `cubrid-tcr link`.
   For `tc_ahead_of_engine`, also draft a short Korean comment for the origin issue in
   `always-fail-2026-12/comment-<id>.md` (state the evidence and the effect on develop CI; no blame).
   For `resolved`, propose one `cubrid-tcr note` command.
4. **Draft** (`real_defect` only). Load `cubrid-jira-issue-write` and `cubrid-jira-dup`.
   Path `issues/always-fail-2026-12-<id>.md`. Type: Correct Error, Affects Version guava, no parent.
   Title must contain the TC file name, e.g. `[TC] cbrd_28271.sh: ...`. First line under the title:
   the full TC path in backticks. Never list more than 5 TC paths. Propose `relates` to the origin issue.
5. **Result file** `always-fail-2026-12/results/<id>.json`:

```json
{
  "id": "<basename>", "suite": "shell|sql", "path": "<full path>",
  "verdict": "stale_base|tc_ahead_of_engine|real_defect|resolved|existing",
  "origin_issue": "CBRD-n", "fix_commit": "<sha or null>",
  "failing_engines": [{"sha": "...", "pr": 0, "has_fix": true}],
  "summary": "<one line Korean: what fails and why>",
  "draft_file": null, "comment_file": null, "existing_issue": null,
  "proposed_commands": ["cubrid-tcr ...", "cubrid-jira ..."],
  "evidence": ["always-fail-2026-12/evidence/<id>/..."],
  "notes": "<anything the lead must know>"
}
```

cbrd_27966 and cbrd_27966_1 likely share one cause; analyze both and say so in notes.

## When done

Print a final table (id, verdict, one-line reason) and stop.

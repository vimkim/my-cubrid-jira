# Worker brief: CI TC health triage sweep (2026-12-03 afternoon)

Sweep dir: /home/vimkim/gh/my-cubrid-jira-triage-2026-12-03b/triage-2026-12-03b
Queue snapshot: <sweep-dir>/triage-snapshot.json (find your TC by `path` in `.items[]`; read its `notes`, `stats_14d`, `sample_runs`, `tc_history`).
Monthly EPIC: CBRD-28582 ([관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)).

Read first:
- /home/vimkim/.claude/skills/cubrid-tc-health-triage/SKILL.md  (step 4 and 5 only)
- /home/vimkim/.claude/skills/cubrid-tc-health-triage/references/verdicts-and-templates.md  (verdict table, result JSON schema, Sub-task template)
- An example finished result from this morning: /home/vimkim/gh/my-cubrid-jira/triage-2026-12-03/results/cbrd_27494.json and issues/CBRD-28606*.md

Goal: decide one verdict for each assigned TC from retained CI evidence, and why it is still "분석 필요" on the dashboard.

Tools (read-only): `cubrid-tc-health diagnose <path> --suite <suite> --no-fallback --json`, `cubrid-tcc status|history|explain|evidence`, `cubrid-ci`, `cubrid-tcr show`, `cubrid-jira search/jql` (read only), `cubrid-jira-dup candidate-find <draft> --json`, `gh`, `git -C ~/gh/cb/develop` (fetch is OK; merge-base --is-ancestor for fix ancestry). TC repos may exist under ~/gh; else use `gh api`.

Rules:
- Use retained CI evidence only. Never build CUBRID, never run cubrid-testkit.
- ZERO live writes: no `--yes` on cubrid-jira, no cubrid-tcr link/note/blocker/rule writes, no git commit/push. The lead does all writes.
- Write only: <sweep-dir>/evidence/<id>/..., <sweep-dir>/results/<id>.json, and if a new issue is needed, the draft under /home/vimkim/gh/my-cubrid-jira-triage-2026-12-03b/issues/ (flaky-2026-12-<id>.md or seems-broken-2026-12-<id>.md), written in Korean per the template and the cubrid-jira-issue-write skill. Run the three portable-body checks from SKILL.md step 5 on the draft.
- Save every decisive result to a file under evidence/<id>/ (command output, log excerpt) and cite it in results JSON `evidence`.
- Distinguish carefully: true flaky (same engine sha + same TC sha both pass and fail) vs collateral (another TC crashed cub_server in the same shard run) vs stale PR base (engine lacks a fix already on develop) vs PR-caused vs other-branch (feature/* base). Check the failing PRs' base branch and whether the engine sha contains relevant develop fixes.
- If an earlier TCR note exists, explain why the TC is back in the queue (failures after the note?) and whether the note's conclusion still holds for the new failures.
- `proposed_commands` must list the exact cubrid-jira / cubrid-tcr commands the lead should run (with --reason for no-issue verdicts).

When done, print a 5-line summary: id, verdict, one-line cause, proposed action, path to results JSON.

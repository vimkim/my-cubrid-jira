# Worker brief: CI TC health triage sweep (2026-12-04)

Worktree: /home/vimkim/gh/my-cubrid-jira-triage-2026-12-04 (branch triage/2026-12-04)
Sweep dir (<S>): /home/vimkim/gh/my-cubrid-jira-triage-2026-12-04/triage-2026-12-04
Queue snapshot: <S>/triage-snapshot.json (find your TC by `path` in `.items[]`; read `stats_14d`, `sample_runs`, `tc_history`, `analyzed_note`).
Co-failure map (failing run ids per TC since 2026-11-20): <S>/evidence/cofailure-runs-since-1120.json
Monthly EPIC: CBRD-28582 ([관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)).

Read first:
- /home/vimkim/.claude/skills/cubrid-tc-health-triage/SKILL.md (steps 4 and 5 only)
- /home/vimkim/.claude/skills/cubrid-tc-health-triage/references/verdicts-and-templates.md (verdict table, no-issue reasons, result JSON schema, Sub-task template)
- Prior analysis of the same sql/03 mechanism: /home/vimkim/gh/my-cubrid-jira/triage-2026-12-03b/results/_016_insert.json and its evidence dir /home/vimkim/gh/my-cubrid-jira/triage-2026-12-03b/evidence/_016_insert/
- Finished example of a filed issue: /home/vimkim/gh/my-cubrid-jira/triage-2026-12-03/results/cbrd_27494.json and /home/vimkim/gh/my-cubrid-jira/issues/CBRD-28606*.md
- Existing TC knowledge: `cubrid-tcr show <path>` for every assigned TC.

Goal: one verdict per assigned TC from retained CI evidence, with the reason it is "분석 필요" on the dashboard. Group TCs that share a root cause: file at most ONE issue per root cause; the other TCs get `relates_with` + a no-issue TCR note (or a link to the same issue).

Tools (read-only): `cubrid-tc-health diagnose <path> --suite <suite> --no-fallback --json`, `cubrid-tcc status|history|explain|evidence` (`--since` takes an ISO date such as 2026-11-20, not `14d`), `cubrid-ci`, `cubrid-tcr show`, `cubrid-jira search/jql` (read only), `cubrid-jira-dup candidate-find <draft> --json`, `gh` (read only), `git -C ~/gh/cb/develop` (fetch is OK; `merge-base --is-ancestor <fix> <engine_sha>` for fix ancestry). TC repos may exist under ~/gh; else use `gh api`.

Rules:
- Retained CI evidence only. Never build CUBRID, never run cubrid-testkit.
- ZERO live writes: no `--yes` on cubrid-jira, no cubrid-tcr link/note/blocker/rule writes, no git commit/push, no GitHub posts. The lead does all writes after user approval.
- Write only: <S>/evidence/<id>/..., <S>/results/<id>.json, and, if a new issue is needed, the Korean draft at /home/vimkim/gh/my-cubrid-jira-triage-2026-12-04/issues/(flaky|seems-broken)-2026-12-<id>.md per the template and the cubrid-jira-issue-write skill. Run the three portable-body checks from SKILL.md step 5 on each draft, and `cubrid-jira-dup candidate-find`.
- Save every decisive result (command + output, log excerpt, core stack, ancestry check) to a file under evidence/<id>/ and cite it in results JSON `evidence`.
- Distinguish carefully: true flaky (same engine sha + same TC sha both pass and fail) vs collateral (another TC crashed cub_server earlier in the same shard run) vs stale PR base (engine lacks a fix already on develop) vs PR-caused (the PR's own change) vs other-branch (feature/* base). For every failing run, record PR, base branch, engine sha, and whether it contains the relevant develop fix.
- If an earlier TCR note exists, explain why the TC is back in the queue and whether the note's conclusion holds for the new failures.
- `proposed_commands` must list the exact cubrid-jira / cubrid-tcr commands for the lead (with `--reason` for no-issue verdicts; consider a `cubrid-tcr blocker add` when one crasher keeps hitting stale PR bases, because a note only holds until the next failure).

When done, write <S>/results/<tab-label>-SUMMARY.md (one table row per TC: id, verdict, one-line cause, proposed action, results JSON path; plus root-cause groups) and print the same summary. Then stop.

# Worker brief (triage-2026-12-09, unattended daily CI TC health triage)

You analyze CUBRID CI testcase failures from RETAINED CI evidence only and save a verdict. No human is present: never ask questions.

## Paths
- Worktree: /home/vimkim/gh/my-cubrid-jira-triage-2026-12 (branch triage/2026-12)
- Sweep dir: /home/vimkim/gh/my-cubrid-jira-triage-2026-12/triage-2026-12-09
- Queue snapshot (has stats_14d, sample_runs, notes, tc_history per TC): <sweep>/triage-snapshot.json
- Verdict rules, result JSON schema, Korean draft templates: /home/vimkim/.claude/skills/cubrid-tc-health-triage/references/verdicts-and-templates.md  (READ IT FIRST)
- Prior sweeps for context (same month): <worktree>/triage-2026-12-08, triage-2026-12-04, triage-2026-12-03*, flaky-2026-12, always-fail-2026-12, issues/
- Monthly EPIC (exists, reuse): CBRD-28582 "[관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)"
- Engine checkout for ancestry checks: ~/gh/cb/develop (`git -C ~/gh/cb/develop fetch -q origin develop` is OK; then `git -C ~/gh/cb/develop merge-base --is-ancestor <fix> <engine_sha>`)
- develop HEAD now: 45d07efdc8 (2026-12-09)

## Tools (read-only use)
- `cubrid-tc-health diagnose <path> --suite <suite> --no-fallback --json`
- `cubrid-tcc --json status <path>`, `cubrid-tcc history <path> --suite <suite> [--outcome FAIL] [--since ...] [--json]`, `cubrid-tcc explain ...`, `cubrid-tcc evidence ...`, `cubrid-tcc failures ...` (see `--help`)
- `cubrid-tcr show/check` style read commands (see `cubrid-tcr --help`), `cubrid-ci` for logs if needed
- `cubrid-jira search "<text or KEY>" [--no-recurse]`, `cubrid-jira jql '...' --output json` (READ only)
- `cubrid-jira-dup candidate-find "$DRAFT" --json` for each draft you write

## Hard rules
- ZERO live writes: no `cubrid-jira ... --yes`, no `cubrid-tcr note/link/blocker/rule/signature`, no `cubrid-tcr check --record`, no git commit/push. The parent applies TCR writes and commits.
- Never build CUBRID or run local testkit reproductions.
- Skip (verdict note) any item where diagnose says `what.origin == "engine_pair"` or category rebase_pending.
- For `noted_unlinked`/already-noted items: read the existing TCR notes first. A note's `--reason` holds only until the TC fails again after the note; the TC is back in the queue because it failed AFTER its latest note. Explain every failure after the latest note's created_at.
- Write only: <sweep>/evidence/<id>/*, <sweep>/results/<id>.json, and (only for draft_subtask / real_defect) one draft in <worktree>/issues/ named per the reference (flaky-2026-12-<id>.md or seems-broken-2026-12-<id>.md).
- In each result JSON, `proposed_commands` must hold the exact TCR write the parent should run, following this table (body in KOREAN, `--ref` = `run:<run_id>` or the draft path):
  | verdict | TCR write |
  |---|---|
  | existing | cubrid-tcr link <path> --suite <suite> --issue <KEY> --relation tracks (or fixed_by) |
  | resolved | cubrid-tcr note <path> --suite <suite> --reason resolved --ref ... --body "..." (+ link --relation fixed_by when known) |
  | pr_caused | cubrid-tcr note ... --reason collateral (or other-branch) |
  | draft_subtask, real_defect | cubrid-tcr note <path> --suite <suite> --ref <draft path> --body "자동 triage: <판정 한 줄>. JIRA 초안 승인 대기: <draft path>"  (NO --reason) |
  | stale_base, tc_ahead_of_engine | cubrid-tcr note ... (NO --reason) + cubrid-tcr link ... --issue <ORIGIN> --relation suspected; also put the proposed `cubrid-tcr blocker add ...` command in the result `notes` |
  | hold | none; list missing evidence in notes |
  Also put any proposed `cubrid-jira create ... ` / `cubrid-jira link ...` commands (without --yes) in proposed_commands when a draft is written.
- Drafts: Korean, follow cubrid-jira-issue-write style + the reference template exactly; first line below H1 = full TC path in backticks; at most 5 TC paths; no `just` commands, no personal tool names (cubrid-tc-health, cubrid-ci, cubrid-tcc, cubrid-tcr, cubrid-pr-flow, work-tracker, failure-tracker), no private URLs, BMP only. Run on each draft:
  `python3 "$HOME/.agents/skills/cubrid-common/scripts/check-shared-links.py" "$DRAFT"`, `rg -nP '\bjust\s+\w' "$DRAFT"`, `rg -nP '(?<![\w-])(cubrid-tc-health|cubrid-ci(?:-watch)?|cubrid-tcc|cubrid-tcr|cubrid-pr-flow|work-tracker|failure-tracker)(?![\w-])' "$DRAFT"` - all must be clean. Run `cubrid-jira-dup candidate-find "$DRAFT" --json`; if an existing issue covers it, switch to verdict `existing` and delete the draft.
- Evidence paths in results must be absolute and point under the triage-2026-12-09 sweep dir.

## Return
A short English report (<= 25 lines): per TC id -> verdict, one-line reason, key runs, draft path (if any), the exact proposed TCR command(s), and anything a human must decide (e.g. blocker add).

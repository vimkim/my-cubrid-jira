# t-sql03 summary: sql shard 03 co-failures (11 TCs), sweep 2026-12-04

**Verdict for all 11: `pr_caused` (collateral / stale PR base). No new JIRA issue and no draft.**
In each of the 20 failing sql/03 runs since 2026-11-20, a new `_13_issues/_26_2h` regression TC either aborted the debug cub_server or gave its pre-fix answer. Every one of those runs used a PR engine head that lacks that TC's develop fix. The TCs after it in the shard then failed with -581/-493/-494. None of the failures is on an engine that has the crasher's fix, so nothing here is a real defect.

## Answers to the brief

1. **First crasher per run and fix ancestry**: see `evidence/sql03/crasher-table.md`. Crashers by period: cbrd_28321, 28137/28138, 28255 and 28298 (2026-11-25 to 11-27); cbrd_28040, 28413 and 28500 (2026-12-02); cbrd_28500 (PR #8886, 12-03 01:00Z); **cbrd_28394** (PRs #8903 and #8900, 12-03); **cbrd_28426 Case 17** (PR #8052, 12-04). The `--is-ancestor` check shows the crasher's fix missing from every engine (`evidence/sql03/fix-ancestry.txt`). Two PR #8688 runs (11-24/25) were the PR's own DEFAULT-expression change.
2. **No failure on a fresh base.** The 2026-12-03b side note was wrong: run 47034509086 (engine 100f0d65cf) has the CBRD-28500 fix but **lacks the CBRD-28394 fix 825613235c** (#8828, merged 2026-12-03 00:29Z; engine merge-base 2026-12-02 13:29Z). Run 47040810609 (fff09de167) also lacks it. Both engines have every victim's own fix, so those victims are pure collateral. No Sub-task is needed for cbrd_28394.
3. **Latest run 47248861591** (2026-12-04 03:02Z, PR #8052 `feature/CBRD-27508-parallel-applylogdb-writeset` → develop, engine efdeb6432d, develop merge-base 2026-12-04 00:58 KST): tc/pr-8052 (60abc65b8b) already has the new **cbrd_28426 Cases 16–19** (testcases 35e2caffcc, 2026-12-03 17:56Z). The engine lacks the matching second CBRD-28426 fix **81da1ce21e** (#8887, 2026-12-03 17:57Z). Case 16 returns wrong aggregate rows, and Case 17 aborts cub_server in `eval_pred` ← `eval_key_filter` (query_evaluator.c:2242). The next 10 TCs fail with -581/-493. The engine has every other fix.
4. **Which _26_2h TCs crash themselves**: **cbrd_28413** (expr_k_hostvar core in 3 runs on 12-02; engines lack 86811ab6d2) and **cbrd_28426** (Case 17 core in 47248861591; engine lacks 81da1ce21e). Both crash only on stale bases. Each TC was merged within a minute of its engine fix, so neither is `tc_ahead_of_engine`, and develop is consistent. cbrd_28532, 28452, 28455, 28549, 28551 and 28552 are only victims. Exceptions: cbrd_28532 and cbrd_28426 in run 46849796390, and cbrd_28455 in run 46863051590, show their own pre-fix answers on engines without their fixes (also stale base).

The only "Strict Flaky" group for all 11 TCs (engine fff09de167 + TC 29fb3f6d01, PR #8900) comes from a rerun. Run 47086909488 reran 47040810609 with a different shard layout. cbrd_28394 cored again, but the server came back before the other TCs ran, so they passed (`evidence/sql03/rerun-47086909488.txt`).

## Per-TC table

| id | verdict | cause (one line) | proposed action | results |
|---|---|---|---|---|
| _014_repeat | pr_caused | collateral -581/-493 after cbrd_28426 / cbrd_28394 / older _26_2h cores on stale PR heads (13 runs) | `cubrid-tcr note --reason collateral` | results/_014_repeat.json |
| _015_substring_index | pr_caused | same as _014 (11 runs) | note --reason collateral | results/_015_substring_index.json |
| _016_insert | pr_caused | same; back in queue because note 76 (cbrd_28500) was followed by 2 new failures (crashers cbrd_28394, cbrd_28426) | note --reason collateral | results/_016_insert.json |
| cbrd_28532 | pr_caused | collateral (engines have 34eda32fe0); 46849796390 = own pre-fix answer without 34eda32fe0 | note --reason collateral; optional origin link CBRD-28532 | results/cbrd_28532.json |
| cbrd_28426 | pr_caused | **crasher**: Cases 16–19 on PR #8052 engine without 81da1ce21e (#8887); earlier own pre-fix diffs / collateral | origin link + signature + tracks link + **blocker CBRD-28426** (fix engine#8887) + note | results/cbrd_28426.json |
| cbrd_28413 | pr_caused | **crasher** on 12-02 PR heads without 86811ab6d2 (#8791); 12-03 failures collateral after cbrd_28394 | origin link + signature + tracks + optional blocker CBRD-28413 + note | results/cbrd_28413.json |
| cbrd_28452 | pr_caused | collateral (5 runs) | note --reason collateral; optional origin link | results/cbrd_28452.json |
| cbrd_28455 | pr_caused | collateral; 46863051590 = own pre-fix answer without 9a1f70b2ab (TCR note 32 still holds) | note --reason collateral; optional origin link | results/cbrd_28455.json |
| cbrd_28549 | pr_caused | collateral (3 runs, 12-03/04) | note --reason collateral; optional origin link | results/cbrd_28549.json |
| cbrd_28551 | pr_caused | collateral (3 runs) | note --reason collateral; optional origin link | results/cbrd_28551.json |
| cbrd_28552 | pr_caused | collateral (3 runs) | note --reason collateral; optional origin link | results/cbrd_28552.json |

## Root-cause groups

- **G1 – stale PR base × new `_26_2h` crasher in shard sql/03** (all 11). PR CI runs `tc/pr-N`, which pulls in new develop TCs, against an engine head that has not been rebased. The new TC hits the bug it was written for and aborts cub_server, and the following TCs fail until the server restarts. The cure is a rebase onto develop. This is a CI design side effect, not TC flakiness.
  - G1a cbrd_28426 crasher (latest, 12-04): fix CBRD-28426 #8887 → blocker proposed.
  - G1b cbrd_28394 crasher (12-03): fix CBRD-28394 #8828. The TC is not assigned to this tab. It cored in 47034509086, 47040810609 and rerun 47086909488 (checked); TCR also lists a failure in 47031918641 (PR #8900, engine e91a93ba6b; not inspected) → blocker proposed below.
  - G1c cbrd_28500 crasher (12-02/03): blocker CBRD-28500 already exists (lead, 2026-12-03).
  - G1d cbrd_28040 + cbrd_28413 crashers (12-02): fixes #8526 / #8791. Optional blockers.
  - G1e 2026-11 crashers cbrd_28321/28137/28255/28298: covered by _016 note 52; old, no action.

## Crasher-level commands (run once; outside the per-TC results)

```bash
# cbrd_28394 (not assigned here, but the crasher behind the 2026-12-03 failures of every assigned TC)
cubrid-tcr link sql/_13_issues/_26_2h/cases/cbrd_28394.sql --suite sql --issue CBRD-28394 --relation origin
cubrid-tcr signature add sql/_13_issues/_26_2h/cases/cbrd_28394.sql --suite sql --id cbrd_28394-qfile-slot-get-column-core --label 'cub_server core in qfile_slot_get_column_data (dbtype_function.i:2381) running cbrd_28394.sql; engine lacks CBRD-28394 fix #8828 (825613235c)' --frames qfile_slot_get_column_data
cubrid-tcr link sql/_13_issues/_26_2h/cases/cbrd_28394.sql --suite sql --issue CBRD-28394 --relation tracks --signature cbrd_28394-qfile-slot-get-column-core
cubrid-tcr blocker add CBRD-28394 --title 'cbrd_28394.sql aborts cub_server (qfile_slot_get_column_data) on PR engines without CBRD-28394 fix CUBRID/cubrid#8828 (merged 2026-12-03 00:29Z); later TCs in sql shard 03 fail collaterally (-581/-493)' --fix-issue CBRD-28394 --pr engine#8828 --target-branch develop --signature cbrd_28394-qfile-slot-get-column-core
```

The CBRD-28426 and CBRD-28413 blocker commands are in `results/cbrd_28426.json` and `results/cbrd_28413.json`.

## Caveats for the lead

- A `collateral` note holds only until the next failure. The victims (especially _014–_016 and cbrd_28532) will come back the next time any new `_26_2h` crasher hits an unrebased PR head. Blockers on the crashers record the cause durably, but they do not clear the victims. A known-issue rule ("-581/-493 after a cub_server core earlier in the same sql/03 shard") would need separate approval and was not drafted.
- TCR has no `stale-base` reason. `collateral` is the closest fit, including for the few own pre-fix-answer failures (cbrd_28426/28532 in 46849796390, cbrd_28455 in 46863051590).
- Run 47248861591 (PR #8052) also has 7 earlier non-assigned NOKs (cbrd_23749, cbrd_24906_1/2, cbrd_27594/27598/27651, cbrd_28237) before the core. They were not analyzed and are probably the PR's own changes.
- No JIRA write, TCR write, git commit or GitHub post was made. Raw CI logs are in the scratchpad (`/mnt/nvme/data-5/tmp/claude-1000/s/918745912429/scratchpad/ctp/`); the decisive extracts are in `evidence/sql03/`.

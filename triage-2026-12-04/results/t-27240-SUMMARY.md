# t-27240 summary (2026-12-04)

| id | verdict | cause (one line) | proposed action | results JSON |
|---|---|---|---|---|
| cbrd_27240 | tc_ahead_of_engine (origin CBRD-27240) | TC PR tc#5352 was merged on 2026-12-03 07:50Z, but engine PR #8886 is still OPEN. Every engine without the fix fails the same way: prepared 2PC branches take all 11 transaction descriptors, and the debug build aborts on -831, the same core as CBRD-28623. The 4 passes are #8886's own runs. tc#5404 reverted the TC on 2026-12-04 01:18Z. | Optional Korean comment on CBRD-27240 (dry-run OK). `cubrid-tcr link --relation origin CBRD-27240`. `cubrid-tcr blocker add CBRD-27240` (or a `--reason resolved` note citing tc#5404). No new issue. | results/cbrd_27240.json |

## Root-cause groups

- **CBRD-27240 TC merged before its engine fix**: `cbrd_27240.sh` plus `cbrd_26111.sh`. cbrd_26111 is not in this queue. The same TC PR added `max_prepared_transactions` lines to 5 of its answers, and 44 of its 47 failing runs since the merge are cbrd_27240 failing runs. It also has an older, unrelated `--dba-password` usage diff.

## Key facts

- The 44 failing runs are 38 PR runs across 29 PRs plus 6 develop-commit runs. All of them used a TC commit that contains tc#5352 but not the revert.
- 5 failures came after the revert. Those runs used `tc/pr-N` branches made before the revert.
- 8 `tc/pr-N` branches still hold the TC: 8672, 8783, 8811, 8832, 8851, 8911, 8914, 8915. Those PRs can keep failing until they merge TC develop.
- `tc/pr-8886` still has the revised TC, so the TC comes back with the engine merge.
- CBRD-28579 and CBRD-28606 are unrelated (gdb-in-CI TCs).
- CBRD-28623 (Resolved, Duplicate of CBRD-27240) already holds the root-cause analysis. CBRD-27240 has no comments yet.
- Comment draft: `evidence/cbrd_27240/comment-CBRD-27240.md`. Dry-run output: `evidence/cbrd_27240/comment-CBRD-27240.dryrun.txt`.

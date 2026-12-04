# t-misc triage summary (2026-12-04)

| id | verdict | one-line cause | proposed action | results JSON |
|---|---|---|---|---|
| cbrd_26659_oos_insert_select | existing (CBRD-28578) | Collateral: the preceding case `cbrd_26659_oos_fk_actions` crashes cub_server (CBRD-28578 assert `pgbuf_fix_debug` NEW_PAGE <- `file_alloc` <- `oos_file_alloc_new`) in the same sql/09 shard; this case then gets `-581 ER_DB_NO_MODIFICATIONS` / `-493` | `cubrid-tcr link ... --issue CBRD-28578 --relation tracks`; `cubrid-jira link CBRD-28582 --type Relates --to CBRD-28578`; list under the EPIC's existing-issue table | results/cbrd_26659_oos_insert_select.json |
| cbrd_26659_oos_large_keys | existing (CBRD-28578) | Same crash cascade, same 3 runs (next case after insert_select) | `cubrid-tcr link ... --issue CBRD-28578 --relation tracks` | results/cbrd_26659_oos_large_keys.json |
| bug_bts_8363 | draft_subtask | True strict flaky (same engine c890b56 + TC d044d0e failed, then passed 8 min later). Fails when `grep auto_commit broker1_1.sql.log` counts 0 after the broker log replay. Suspected TC design issue: it deletes `sql_log/*` under live CASes and checks a single CAS log file. 2 FAIL / ~1568 PASS in 14 d | Create `[TC][flaky]` Sub-task under CBRD-28582 from `issues/flaky-2026-12-bug_bts_8363.md`, then `cubrid-tcr link --relation tracks`. Alternative if 2 failures is too few to file: hold | results/bug_bts_8363.json |
| bug_xdbms_sus1468 | resolved (note still holds) | The only failure after note 70 (2026-12-04 06:15Z, PR #8404) ran on stale TC branch `tc/pr-8404` @ da3462d, which has regression d18fb37d5 but not fix 89a8bd639 (#5331). All 11 failing TC revisions since 11-20 lack the fix | Renew `cubrid-tcr note --reason resolved`; optional `cubrid-tcr blocker add tc-5331 ... --signature sus1468-rows2-2000` so the next stale-branch failure does not reopen it; PR #8404 needs a TC branch resync | results/bug_xdbms_sus1468.json |

## Root-cause groups

1. **CBRD-28578 OOS NEW_PAGE assert crash** (fix PR CUBRID/cubrid#8903 is open and not merged): `cbrd_26659_oos_insert_select` and `cbrd_26659_oos_large_keys`, plus `cbrd_26659_oos_fk_actions`, which already tracks CBRD-28578.
   - All 3 failing runs are on develop: run 47046909028 and run 47088681090 (PR #8853), run 47070152093 (PR #8908).
   - Each run's fk_actions `.err` holds the same core stack.
   - Neither PR touches OOS, page buffer, file manager or vacuum code.
   - All 3 engines contain develop fc874e82, the base of the first crash.
   - No new issue is needed. Link the two TCs to CBRD-28578.
   - Use a link rather than a collateral note, because the crash will recur until #8903 merges.
   - Other cbrd_26659 cases in the cascade (lob_copy .. update) failed in 1-2 of the runs. They may enter the queue later and can get the same link.
2. **bug_bts_8363**: has its own cause, unrelated to the other TCs here.
3. **bug_xdbms_sus1468**: TC regression CUBRIDQA-1136, already fixed by TC PR #5331. The new failure is a stale per-PR TC branch.

## Live writes proposed for the lead (none performed)

- `cubrid-jira create --project CBRD --type Sub-task --parent CBRD-28582 --priority Minor --summary "[TC][flaky] bug_bts_8363.sh: broker 로그 재생 뒤 broker1_1.sql.log에서 auto_commit 기록을 찾지 못해 간헐적으로 NOK가 된다" --description-file issues/flaky-2026-12-bug_bts_8363.md`
- `cubrid-tcr link shell/_06_issues/_12_2h/bug_bts_8363/cases/bug_bts_8363.sh --suite shell --issue <NEW> --relation tracks`
- `cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_insert_select.sql --suite sql --issue CBRD-28578 --relation tracks`
- `cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_large_keys.sql --suite sql --issue CBRD-28578 --relation tracks`
- `cubrid-jira link CBRD-28582 --type Relates --to CBRD-28578`
- `cubrid-tcr note shell/_05_addition/bug_xdbms_sus1468/cases/bug_xdbms_sus1468.sh --suite shell --reason resolved --ref run:47262994469 --body "..."` (full body in the results JSON)
- Optional: `cubrid-tcr blocker add tc-5331 ...` (full command in the results JSON)

## Draft checks (bug_bts_8363)

- The link checker passed.
- The `just` scan and the personal-tool scan found 0 matches.
- The draft contains only BMP characters and 1 TC path.
- `cubrid-jira-dup candidate-find` found no duplicate. The nearest candidates are other broker flaky Sub-tasks: CBRD-28608, CBRD-28585 and CBRD-28592.

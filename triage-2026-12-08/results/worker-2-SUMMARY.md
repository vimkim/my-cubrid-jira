# Worker 2 Triage Summary: `sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_*.sql` (10 TCs)

- **Monthly EPIC**: `CBRD-28582` (`[관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)`)
- **Sweep dir**: `triage-2026-12-08/`
- **Assigned TCs**: 10 `sql` `flaky` (`needs_analysis`) cases in `sql/_36_guava/cbrd_26659/cases/` (shard `sql/09`)
- **Result**: **All 10 TCs -> `verdict: "existing"`, `existing_issue: "CBRD-28578"`**, zero new JIRA issues drafted.

## Root-Cause Finding

All 10 TCs fail due to the same existing unmerged bug **[CBRD-28578](https://jira.cubrid.org/browse/CBRD-28578)** (`[OOS] OOS 값을 INSERT하다가 새 OOS 파일 페이지를 할당할 때 cub_server가 pgbuf_fix NEW_PAGE assertion으로 비정상 종료한다`, Confirmed Sub-task under `CBRD-26978`, fix PR `#8903` still **OPEN**):

1. **`cbrd_26659_oos_read_relations.sql` is a direct second crash trigger of `CBRD-28578`** (alongside `cbrd_26659_oos_fk_actions.sql`):
   - In **11 of 14** indexed failing `sql/09` runs (`47984081800`, `47933763475`, `47762833340`, `47749491440`, `47535952846`, `47325303149`, `47168016343`, `47143556343`, `47137843913`, `47046281623`, `46679835406`), `cbrd_26659_oos_read_relations.err` contains the exact `CBRD-28578` core dump stack:
     `pgbuf_fix_debug(fetch_mode=NEW_PAGE) <- file_alloc <- oos_file_alloc_new <- oos_alloc_page_with_reclaim <- oos_find_best_page <- oos_insert_single_page_batch <- oos_insert_many <- heap_oos_insert_serialized_values <- heap_oos_finalize_record`
     (runtime 5.1–6.5 s vs ~0.28 s on a pass; client receives `Error:-21019` / `-677` / `-190`).
   - In **3 of 14** runs (`47806017580`, `47088681090`, `47046909028`), `cbrd_26659_oos_fk_actions.sql` hit the exact same `CBRD-28578` `pgbuf_fix_debug(NEW_PAGE)` assertion first, and `read_relations` failed downstream as collateral.
   - Note: In `optdebug` builds on newer `develop` commits (e.g. runs `47749491440`..`47984081800`), DWARF maps the `__assert_fail` site inside `pgbuf_fix_debug` to `src/storage/page_buffer.c:7172` (or `7137`, `6142`, `2527`, `src/base/resource_tracker.hpp:455`) — verified identical in both `read_relations.err` and `47806017580` `fk_actions.err`.

2. **The remaining 9 TCs fail purely as post-crash collateral (plus 2 non-`develop` PR-specific / pre-merge anomalies)**:
   - Immediately after `read_relations` (or `fk_actions`) crashes `cub_server`, the alphabetically following `cbrd_26659_oos_*` cases in `sql/09` fail while `cub_server` recovers/restarts, returning `Error:-581` (`ER_DB_NO_MODIFICATIONS`), `Error:-493`, `Error:-494` (plus `-21003`/`-224`/`-503`/`-64` on `transactions`/`triggers`).
   - **6 TCs** (`record_boundaries`, `representation`, `schema_rewrites`, `string_compression`, `transactions`, `triggers`) have **100%** of their indexed failures in these `CBRD-28578` crash cascades (zero independent failures).
   - **`schema` & `schema_materialize`** have 1 non-cascade failure in run `46849796390` (`PR #8688` `[CBRD-26787] Allow EXPR in DEFAULT`, OPEN), where `ALTER TABLE ... ADD grow_data BIT VARYING NOT NULL DEFAULT cast(repeat('e5', 2500) as bit varying)` failed with `Error:-494` due to that PR's `DEFAULT` expression change.
   - **`schema` & `storage_policy`** have 1 historical failure on `2026-11-24` in run `45384316698` (`PR #8128` `[CBRD-26659] Initialize OOS testcase review`), a pre-merge testcase review run before the OOS testcases were finalized.
   - None of the `develop`-based PRs hitting the crash (`#8894`, `#8985`, `#9019`, `#9005`, `#8999`, `#8913`, `#8525`, `#8912`, `#8674`, `#8887`, `#8853`) caused it.

3. **Why `existing` (`CBRD-28578` + `tracks`) over `pr_caused --reason collateral`**:
   - Follows the exact `2026-12-04` precedent for `cbrd_26659_oos_insert_select` and `cbrd_26659_oos_large_keys` in `CBRD-28582`: a `--reason collateral` note expires on the very next crash, and because PR `#8903` is still OPEN, `CBRD-28578` continues to recur across unrelated `develop` PRs.
   - `CBRD-28582` already has an outward/inward `Relates` link to `CBRD-28578` (no new `cubrid-jira link` needed; only update the `기존 이슈로 대응 중인 TC` table in `CBRD-28582` to include these 10 TCs and note `cbrd_26659_oos_read_relations.sql` as a second crash trigger alongside `cbrd_26659_oos_fk_actions.sql`).

## Per-TC Triage Table

| # | TC (`sql/_36_guava/cbrd_26659/cases/<id>.sql`) | 14d F / P (PRs) | Total Indexed Fails | Breakdown | Verdict | Target Issue |
|---|---|---|---|---|---|---|
| 1 | `cbrd_26659_oos_read_relations` | 13 / 624 (10) | 14 | 11 direct `CBRD-28578` core dumps + 3 after `fk_actions` | `existing` | `CBRD-28578` |
| 2 | `cbrd_26659_oos_schema` | 12 / 625 (9) | 13 | 11 `CBRD-28578` collateral + 1 PR `#8688` + 1 pre-merge PR `#8128` | `existing` | `CBRD-28578` |
| 3 | `cbrd_26659_oos_schema_materialize` | 10 / 627 (8) | 11 | 10 `CBRD-28578` collateral + 1 PR `#8688` | `existing` | `CBRD-28578` |
| 4 | `cbrd_26659_oos_record_boundaries` | 10 / 623 (7) | 11 | 11 `CBRD-28578` collateral (100%) | `existing` | `CBRD-28578` |
| 5 | `cbrd_26659_oos_representation` | 10 / 627 (7) | 11 | 11 `CBRD-28578` collateral (100%) | `existing` | `CBRD-28578` |
| 6 | `cbrd_26659_oos_schema_rewrites` | 8 / 629 (6) | 9 | 9 `CBRD-28578` collateral (100%) | `existing` | `CBRD-28578` |
| 7 | `cbrd_26659_oos_storage_policy` | 8 / 629 (6) | 9 | 8 `CBRD-28578` collateral + 1 pre-merge PR `#8128` | `existing` | `CBRD-28578` |
| 8 | `cbrd_26659_oos_string_compression` | 6 / 621 (4) | 6 | 6 `CBRD-28578` collateral (100%) | `existing` | `CBRD-28578` |
| 9 | `cbrd_26659_oos_transactions` | 6 / 620 (4) | 6 | 6 `CBRD-28578` collateral (100%) | `existing` | `CBRD-28578` |
| 10 | `cbrd_26659_oos_triggers` | 6 / 620 (4) | 6 | 6 `CBRD-28578` collateral (100%) | `existing` | `CBRD-28578` |

## Proposed Live Commands (for Step 7 after approval)

```bash
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_read_relations.sql --suite sql --issue CBRD-28578 --relation tracks
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_schema.sql --suite sql --issue CBRD-28578 --relation tracks
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_schema_materialize.sql --suite sql --issue CBRD-28578 --relation tracks
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_record_boundaries.sql --suite sql --issue CBRD-28578 --relation tracks
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_representation.sql --suite sql --issue CBRD-28578 --relation tracks
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_schema_rewrites.sql --suite sql --issue CBRD-28578 --relation tracks
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_storage_policy.sql --suite sql --issue CBRD-28578 --relation tracks
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_string_compression.sql --suite sql --issue CBRD-28578 --relation tracks
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_transactions.sql --suite sql --issue CBRD-28578 --relation tracks
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_triggers.sql --suite sql --issue CBRD-28578 --relation tracks
```

- **EPIC (`CBRD-28582`)**: `Relates` link to `CBRD-28578` already exists; add all 10 TCs to the `CBRD-28578` row under `기존 이슈로 대응 중인 TC`.
- **Evidence dir**: `triage-2026-12-08/evidence/oos_sql09/` (`core-stacks-all-runs.txt`, `diff-matrix-and-excerpts.txt`, `summary_info-timings.txt`, `tcr-show-all.txt`, `diagnose-*.json`, `failed.list-*.txt`, `summary_info-*.txt`, `pr-files-check.txt`, `jira-CBRD-28578.txt`, `jira-CBRD-28582.txt`).
- **Live writes performed**: None (0 JIRA, 0 TCR, 0 Git writes).

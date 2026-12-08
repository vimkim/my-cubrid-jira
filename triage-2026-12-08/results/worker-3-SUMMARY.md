# Worker 3 Triage Summary — CBRD-28582 (2026-12-08)

Assigned scope: **16 `suite=sql`, `bucket=flaky` items** (12 in `sql/_13_issues/_26_2h/cases/`, 4 in `sql/_36_guava/`).

## Verdict Breakdown

| Verdict | Count | TCs | Action |
|---|---|---|---|
| `draft_subtask` | **1** | `02_hash_join_mode` (`sql/_36_guava/cbrd_27379/cases/02_hash_join_mode.sql`) | Create `[TC][flaky]` Sub-task under `CBRD-28582` (`issues/flaky-2026-12-02_hash_join_mode.md`), `cubrid-tcr link --relation tracks` + `Relates` to `CBRD-28607` |
| `pr_caused` | **15** | Group A (all 12): `cbrd_28242`, `cbrd_28249`, `cbrd_28255`, `cbrd_28283`, `cbrd_28295`, `cbrd_28298`, `cbrd_28321`, `cbrd_28325`, `cbrd_28365`, `cbrd_28372`, `cbrd_28452`, `cbrd_28455`<br>Group B (3): `cbrd_28371`, `cbrd_28454`, `cbrd_28390` | No new JIRA issue; `cubrid-tcr note ... --reason collateral` |

---

## 1. Genuine Strict Flaky Finding: `02_hash_join_mode.sql` (`draft_subtask`)

- **Draft**: `issues/flaky-2026-12-02_hash_join_mode.md`
- **Checks**: `cubrid-jira-dup candidate-find` (0 duplicates; nearest `CBRD-28607` is `01_fetch_gate_probes.sql` session-variable exhaustion in `sql/00`), `check-shared-links.py` passed, portable-body scans clean, BMP-only, 1 TC path.
- **14-day stats**: 14 FAIL / 1,890 PASS across 11 PRs (72h: 5 FAIL / 181 PASS).
- **Separation of the 14 failing runs**:
  - **6 stale PR base (pre-`CBRD-28345` `19d436cc48`)**: `45979042835` (#8630), `47248861591` (#8052), `47269076442` (#8903), `47465847937` (#8878), `47500858425` (#8878), `47601115546` (#8878) — produced legacy `HASHJOIN` trace vs `cubrid-testcases#4605` (`548b7a3d26`) `SCAN hash_probe` answer.
  - **3 stale TC branch (pre-`#4605` `548b7a3d26`)**: `47110367164` (#8863), `47254158849` (#8525), `47340609604` (#8362) — `diff_lines=0` against current `develop` answer.
  - **1 PR-own change**: `47316871421` (#8948 s09) — `CBRD-28115` `ON` predicate simplification order only.
  - **4 genuine intermittent `TC 3-3-1` (`ta JOIN td`) failures** (all on `sql/00`, `split.meta`: `unit=case`, `par=1`, 2,414–3,706 sequential cases; all have `19d436cc48` and `548b7a3d26`):
    - `47468623816` (PR #8948, `d58e27f25d`), `47495176740` (PR #8960, `44a7729dd9`), `47499532362` (PR #8937, `783dfe29d2`, `tc=d6caf4fef7`), `47704500962` (PR #8990, `24f5232780`).
    - Exact same-SHA PASS/FAIL on PR #8937 (`783dfe29d2` + `d6caf4fef7`: `47499532362` s00 FAIL vs `47507045914` s09 PASS), plus same-engine PASS/FAIL on PR #8960 and #8990.
    - Exact 4-line diff in `TC 3-3-1`: `RUNTIME FILTER` drops `, off after ? rows` (stays active), and `(spill: ...)` gains `, reversed: true`. In `src/query/query_hash_join.c`, `hjoin_rtf_entry_sample()` shuts off the runtime filter at `HJOIN_RTF_PROBE_SAMPLE` (`4096`) only if `dropped * 8 < rows`. `td`'s first 7,500 inserted rows all match `ta`, so a fresh heap scan (`s09`) sees `dropped=0` and disables the filter; in `sql/00` sequential reruns after thousands of prior tests, heap page reuse can place non-matching `td` rows (`30004..80000`) into the first 4,096 scanned rows, keeping the runtime filter ON, dropping ~50K rows, and flipping `hjoin_p2_should_reverse()` to `reversed: true`.

---

## 2. `cbrd_28371.sql` Separation (`pr_caused`, no JIRA issue)

- **14-day stats**: 65 FAIL / 787 PASS (7.6%, 39 PRs; 72h: 2 FAIL / 184 PASS, 0 fails on Dec 7–8).
- **Breakdown**:
  - **1 pre-fix engine**: `45954484090` (PR #8251, `6d252932d5` lacks `446437aa63` `CBRD-28371` — duplicate range `sargs: term[?] AND term[?] AND term[?]`).
  - **59 stale TC branch (`2026-11-27T08:17Z..2026-11-30T14:01Z`)**: TC branches (and `2026-11-27` `develop` push runs `46024544024..46024608695`) lacked `c0c0ab9608` (`cubrid-testcases#4535`, merged `2026-11-27T12:37:12Z`, adding `(bitmap heap scan)` to `cbrd_28371.answer`). Verified `diff_lines=0` against current `develop` answer for `45958031654` (#8790), `46375429278` (#8802), `46386397986` (#8620), `46024608695` (`develop`), and `has_bitmap_heap_scan=False` on all Nov 30 failing `tc_sha`s.
  - **6 post-Nov-30 collateral server crashes (`2026-11-30T17:58Z..2026-12-06T03:35Z`)**:
    - `46430814766` s09 (#8848): `-581` after `cbrd_28232.err` core (`cubregex::std_count`)
    - `46566825271` s09 (#8677): `-677` after `cbrd_28206/28141/28143.err` cores (`pr_midxkey_add_prefix`)
    - `47248861591` s09 (#8052), `47269076442` s09 (#8903), `47601115546` s09 (#8878): `-581/-493` after `cbrd_28345_spill_exchange.err` core (`mspace_free`)
    - `47500858425` s00 (#8878): `-581/-493` after `cbrd_28237.err` + `cbrd_28345_spill_exchange.err` cores

---

## 3. Why `cbrd_28452` & `cbrd_28455` Returned After 2026-12-04 `collateral` Notes

Both returned because new stale-base PRs hit **different** `sql/03` crashers whose fixes are already on `develop`:
1. **`47465847937` s03 (2026-12-05, PR #8878 `eebc7244fa`, hit `cbrd_28452`)**: `cbrd_28426.err` (`eval_pred`, lacks `81da1ce21e` #8887) + `cbrd_28237.err` (`qexec_execute_query`, lacks `4f8ad702f2` #8904).
2. **`47601115546` s03 (2026-12-06, PR #8878 `eebc7244fa`, hit all 12 Group A TCs)**: `cbrd_28237.err` (`qexec_execute_query`, lacks `4f8ad702f2` #8904) killed `cub_server`, causing `-581/-493` across `sql/03`.
3. **`47969146800` s03 (2026-12-08, PR #9022 `9b6de9969c`, hit `cbrd_28452` and `cbrd_28455`)**: `cbrd_28451.err` (`domain_unresolved_error at src/query/domain_rules.c:2826`, PR #9022 lacks `d4b9862fef` `CBRD-28451` #8862) killed `cub_server`, causing `-581/-493/-494/-995` in `cbrd_28452` and `cbrd_28455` immediately afterward.

---

## 4. Major Multi-TC Crasher Runs & Recommended `cubrid-tcr blocker add`

All 12 Group A TCs + `cbrd_28454` + `cbrd_28390` + `cbrd_28371` had **zero** genuine flaky runs; every failure was either a stale PR lacking that TC's own fix (or PR-own change) or `-581/-493/-677` collateral from a stale-base crasher:

| Run (Shard) | PR (Engine) | Crasher `.err` (Fix Commit / PR) | Engine Has Fix? | Assigned Victim TCs |
|---|---|---|---|---|
| `47969146800` (s03) | #9022 (`9b6de9969c`) | `cbrd_28451.err` `domain_unresolved_error` (`d4b9862fef` / #8862) | **No** | `cbrd_28452`, `cbrd_28455` |
| `47601115546` (s03) | #8878 (`eebc7244fa`) | `cbrd_28237.err` `qexec_execute_query` (`4f8ad702f2` / #8904) | **No** | All 12 Group A TCs |
| `47601115546` (s09) | #8878 (`eebc7244fa`) | `cbrd_28345_spill_exchange.err` `mspace_free` (`19d436cc48` / #8863) | **No** | `cbrd_28371`, `cbrd_28454`, `cbrd_28390` (+ `02_hash_join_mode` pre-28345 diff) |
| `47500858425` (s00) | #8878 (`eebc7244fa`) | `cbrd_28237.err` (`4f8ad702f2`) + `cbrd_28345_spill_exchange.err` (`19d436cc48`) | **No** | 10 Group A + `cbrd_28371`, `cbrd_28454`, `cbrd_28390` (+ `02_hash_join_mode` pre-28345 diff) |
| `47465847937` (s03/09) | #8878 (`eebc7244fa`) | `cbrd_28426.err` + `cbrd_28237.err` (s03); `cbrd_28345_spill_exchange.err` (s09) | **No** | `cbrd_28452` (+ `02_hash_join_mode` pre-28345 diff) |
| `47269076442` (s03/09) | #8903 (`ca121b8a96`) | `cbrd_28426.err` + `cbrd_28237.err` (s03); `cbrd_28345_spill_exchange.err` (s09) | **No** | 9 Group A + `cbrd_28371`, `cbrd_28454`, `cbrd_28390` (+ `02_hash_join_mode` pre-28345 diff) |
| `47248861591` (s03/09) | #8052 (`efdeb6432d`) | `cbrd_28426.err` (s03); `cbrd_28345_spill_exchange.err` (s09) | **No** | `cbrd_28452`, `cbrd_28455`, `cbrd_28371`, `cbrd_28454`, `cbrd_28390` (+ `02_hash_join_mode` pre-28345 diff) |

### Suggested `cubrid-tcr blocker add` commands (none executed):
Neither `cbrd_28237.sql` nor `cbrd_28345_spill_exchange.sql` nor `cbrd_28451.sql` currently has a TCR blocker registered (`cubrid-tcr show` confirmed `blockers: none`):

```bash
cubrid-tcr blocker add CBRD-28237 --title 'cbrd_28237.sql qexec_execute_query core on stale bases lacking PR #8904' --fix-issue CBRD-28237 --pr engine#8904
cubrid-tcr blocker add CBRD-28345 --title 'cbrd_28345_spill_exchange.sql mspace_free/mspace_malloc core on stale bases lacking PR #8863' --fix-issue CBRD-28345 --pr engine#8863
cubrid-tcr blocker add CBRD-28451 --title 'cbrd_28451.sql domain_unresolved_error core on stale bases lacking PR #8862' --fix-issue CBRD-28451 --pr engine#8862
```

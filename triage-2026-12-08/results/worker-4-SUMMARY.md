# Worker 4 Triage Summary (`shell`, `flaky`, 4 items)

Target EPIC: `CBRD-28582` (`[관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)`)

## Verdict Overview

| ID | TC Path | 14d (72h) | Verdict | Draft / Existing | Notes |
|---|---|---|---|---|---|
| `bug_bts_12516` | `shell/_06_issues/_13_2h/bug_bts_12516/cases/bug_bts_12516.sh` | 1848P/13F (171P/11F) | `resolved` | `CBRD-28520` (`fixed_by`, TC PR #5513) | All 14 TCC fails ran pre-#5513 `testcase_sha`; 20/20 PASS on `develop` post-#5513 and 104/104 PASS after `2026-12-07T06:10:14Z`. |
| `cbrd_22509` | `shell/_06_issues/_18_2h/cbrd_22509/cases/cbrd_22509.sh` | 1860P/6F (176P/5F; TCC 8E) | `draft_subtask` | [flaky-2026-12-cbrd_22509.md](../../issues/flaky-2026-12-cbrd_22509.md) | All 8 failures (incl. `develop` `47853816735` and 2026-12-04 `47278129287`) hit `assert(false)` in `vacuum_finalize` (`src/query/vacuum.c:1512`) on `pkill cub_server` during online index build; spiked from 2026-12-07T12:52Z (7 fails in ~16h). |
| `view03` | `shell/_37_elderberry/cbrd_23842_cdc/ddl/view/view03/cases/view03.sh` | 1848P/4F (180P/2F) | `draft_subtask` | [flaky-2026-12-view03.md](../../issues/flaky-2026-12-view03.md) | `view03.c` exits 0 (`[SUCCESS]`) after 5 `cubrid_log_extract()` iterations before receiving all 19 DDL/DML items (13/19 in `275811`, 18/19 in `252891`, `248312`). `develop` `275811` (`d98e2cb888`) still failed after PR #8925 (`CBRD-28596`). |
| `02_rebuild_lib` | `shell/_30_banana_qa/issue_5765_timezone_support/01_backup_restore/02_rebuild_lib/cases/02_rebuild_lib.sh` | 1849P/3F (177P/3F) | `draft_subtask` | [flaky-2026-12-02_rebuild_lib.md](../../issues/flaky-2026-12-02_rebuild_lib.md) | Genuine TC wait-loop bug in PR #8938 (`259122`): `ps ux \| grep $pid \| grep -v grep \| wc -l` returned `2` (`[ "$cnt" -eq 1 ]` broke immediately), failing `backup2.log` diff & `restoredb` (`in use`). Sibling called out in `CBRD-28589`. Separate PR #8052 runs (`259342`, `259578`) hit `checkdb` core `vacuum_check_not_vacuumed_rec_header`. |

## Draft Quality & Duplicate Checks

All 3 drafted files (`flaky-2026-12-cbrd_22509.md`, `flaky-2026-12-view03.md`, `flaky-2026-12-02_rebuild_lib.md`) passed:
- `cubrid-jira-dup candidate-find`: no open duplicate tracking the same TC/symptom (`CBRD-28596` is `Resolved` and `view03` still fails post-PR #8925; `CBRD-28589` is `Resolved` and explicitly deferred `02_rebuild_lib`).
- `check-shared-links.py`: passed (`Shared link check passed (known personal hosts only).`)
- `rg -nP '\bjust\s+\w'`: 0 matches
- `rg -nP` personal tool names scan: 0 matches
- `Planned Version`: 0 matches
- BMP-only check: 0 non-BMP characters
- Full TC path in backticks on line 3 (immediately below H1), 1 TC path per draft (<= 5)

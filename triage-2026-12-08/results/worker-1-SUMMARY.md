# Worker 1 Triage Summary (`cbrd_28239`, `cbrd_28403`)

- **Monthly EPIC**: `CBRD-28582` (`[관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)`)
- **Sweep dir**: `triage-2026-12-08/`
- **Assigned TCs**: 2 P0 items (`cbrd_28239`, `cbrd_28403`)
- **Live writes performed**: None (0 JIRA, 0 TCR, 0 Git writes).

## Summary Table

| # | TC | Suite | Bucket | Verdict | Classification | Target / Draft |
|---|---|---|---|---|---|---|
| 1 | `sql/_13_issues/_26_2h/cases/cbrd_28239.sql` | `sql` | `untriaged_repeated` | `resolved` | TC 답지 수정 머지됨 (`#4755`) | `CBRD-28239` (`fixed_by` + `resolved` note; draft 없음) |
| 2 | `shell/_06_issues/_26_2h/cbrd_28403/cases/cbrd_28403.sh` | `shell` | `flaky` | `draft_subtask` | 경계 (TC 허용치/큐 깊이 vs 코어 선택) | [`issues/flaky-2026-12-cbrd_28403.md`](file:///home/vimkim/gh/my-cubrid-jira-triage-2026-12-08/issues/flaky-2026-12-cbrd_28403.md) |

## 1. `sql/_13_issues/_26_2h/cases/cbrd_28239.sql` -> `resolved`

- **Stats**: Snapshot 258F / 7P (97.4%, 129 PRs); `diagnose` 265F / 7P; `cubrid-tcc` 323F / 9P.
- **Root cause (confirmed, not an engine regression)**:
  - `CUBRID/cubrid#8863` (`CBRD-28345`, `19d436cc48`, merged `2026-12-04T00:25:45Z`) changed hash-join `show trace` output from `SCAN (temp ...) -> HASHJOIN -> BUILD/PROBE` to `SCAN (table: dba.t_hv_pk) -> SCAN (hash_probe: #?) + SUBQUERY (uncorrelated) -> HASH BUILD #?`.
  - Engine PR `#8911` (`CBRD-28239`, pre-merge head `ac281f1009`, `1 ahead / 8 behind` from `19d436cc48`) merged at `2026-12-04T07:14:25Z` (`9629301d02`) alongside TC PR `cubrid-testcases#4673` (`2d18e802e1`, merged `07:13:20Z`) with the pre-`#8863` answer (`fea5351ae1`).
  - Why 9 TCC runs passed: 2 were `#8911` pre-merge head `ac281f1009` (before `#8863`); 7 were PRs `#8978` (`12f99a7070`), `#8938` (`193fe205a0`), `#8960` (`6e69841261`) whose `tc/pr-*` branches already carried the updated answer blob (`647a387491`).
- **Resolution**:
  - `CUBRID/cubrid-testcases#4755` (`[CBRD-28239] Update the answer of cbrd_28239 to the hash join trace of CBRD-28345`, `0d5b10cb80`) **merged at `2026-12-08T04:53:41Z`** (7 minutes before snapshot `05:00:26Z`).
  - Verified `diff -u` between `origin/develop:sql/_13_issues/_26_2h/answers/cbrd_28239.answer` and retained `cbrd_28239.result` from run `47988959058` (EID `279246`, completed `04:59:05Z` on pre-`#4755` `tc/pr-8936` `06b1999543`) is **0 bytes (byte-identical)**.
  - `CBRD-28239` is already `Resolved`/`Fixed` and its 2026-12-07 comment explicitly tracks `#4673` and `#4755`. No new issue needed; link `CBRD-28239` (`fixed_by`) and add `resolved` note (noting stale pre-`#4755` `tc/pr-*` branches may fail until re-synced).

## 2. `shell/_06_issues/_26_2h/cbrd_28403/cases/cbrd_28403.sh` -> `draft_subtask` (`[TC][flaky]`, 경계)

- **Stats**: Added `2026-12-07T06:17:51Z` via `cubrid-testcases-private-ex#5448`; snapshot 27F / 39P (40.9%, 19 PRs + 6 direct develop runs, 3 strict flaky groups: PR `#8741` `2491b5fd88`, PR `#8741` `47dd7d2d66`, PR `#8996` `d27b01e064`).
- **Retained failure analysis (all 29 rows / 27 runs inspected)**:
  - **100%** of failures run with `C=8` cores, pass checks `cbrd_28403-1`..`22`, and fail solely on **`cbrd_28403-23`**: `NOK s2: N fallback runs came after the holder sent its rollback` (`N=3` in 21 rows, `N=4` in 5 rows, `N=6` in 3 rows).
  - Example (`EID 279161`, run `47966329215`): 6 `-674` fallbacks occurred before `mark_rollback`, then `holder_rollback` took ~34s with `n674=6` more fallbacks (`rows=16, timeouts=12, threads=12`).
- **Classification (`경계`)**:
  - In S2 on `C=8`, `max_request_worker=16` gives 12 regular workers (1–2 per core) while 28 waiters (`C+20`) are queued 0.2s apart before `holder_rollback`. `holder`'s `rollback;` enters its core FIFO queue behind already-queued waiters, so each fallback (~6s) frees a worker that consumes a queued waiter ahead of `rollback;` (`n674 <= 2` threshold vs 8-core queue depth). Additionally, `N=6` (~34s) raises an engine check question on `css_get_queued_transaction_request_core ()` (`src/connection/server_support.c`) selecting the first `conn->in_transaction && conn->has_pending_request ()` in `css_Active_conn_anchor`.
- **Draft & checks**:
  - Draft: [`issues/flaky-2026-12-cbrd_28403.md`](file:///home/vimkim/gh/my-cubrid-jira-triage-2026-12-08/issues/flaky-2026-12-cbrd_28403.md)
  - All 5 checks passed (`cubrid-jira-dup`: no duplicate tracking issue; `check-shared-links.py`: passed; `just`: 0; personal tools: 0; BMP-only, 1 TC path on line 3, no `Planned Version`; `cubrid-jira create` dry-run succeeded).

## Proposed Live Commands (for Step 7 after approval)

```bash
# 1. cbrd_28239 (resolved via cubrid-testcases#4755)
cubrid-tcr link sql/_13_issues/_26_2h/cases/cbrd_28239.sql --suite sql --issue CBRD-28239 --relation fixed_by
cubrid-tcr note sql/_13_issues/_26_2h/cases/cbrd_28239.sql --suite sql --body "Answer updated in cubrid-testcases#4755 (0d5b10cb80, merged 2026-12-08T04:53:41Z) to match CBRD-28345 (PR #8863) hash join trace. Retained result from run 47988959058 (EID 279246) matches 0d5b10cb80 answer byte-for-byte, and PRs #8960/#8938/#8978 already passed with identical answer blob 647a387491. Failure at 2026-12-08T04:59:05Z (run 47988959058) ran on pre-#4755 tc/pr-8936 (06b1999543); remaining un-synced tc/pr-* branches may fail until re-synced." --ref "https://github.com/CUBRID/cubrid-testcases/pull/4755" --reason resolved

# 2. cbrd_28403 (new [TC][flaky] Sub-task under CBRD-28582)
cubrid-jira create --project CBRD --type Sub-task --parent CBRD-28582 --priority Minor \
  --summary "[TC][flaky] cbrd_28403.sh: S2에서 holder 롤백 뒤 비상 경로가 3~6회 실행되어 cbrd_28403-23이 간헐적으로 실패한다" \
  --description-file issues/flaky-2026-12-cbrd_28403.md --yes --output json
cubrid-tcr link shell/_06_issues/_26_2h/cbrd_28403/cases/cbrd_28403.sh --suite shell --issue <NEW_KEY> --relation tracks
```

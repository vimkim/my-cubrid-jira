# [TC][flaky] 02_hash_join_mode.sql: 재실행 CI의 TC 3-3-1에서 런타임 필터 유지와 Phase 2 역할 반전이 간헐적으로 바뀐다

`sql/_36_guava/cbrd_27379/cases/02_hash_join_mode.sql`

**한 줄 요약**: 2026-12-04 해시 조인 개선(CBRD-28345)과 정답 갱신이 반영된 뒤, 증분 재실행 CI(shard 00)에서 `02_hash_join_mode.sql`의 TC 3-3-1이 런타임 필터 조기 종료 여부와 Phase 2 build/probe 역할 반전(`reversed: true`)이 뒤집혀 간헐적으로 실패하므로 실행 환경 의존인지 TC 설계 보완 대상인지 확인할 이슈다.

## Issue Triage

**이슈 수행 목적**: `02_hash_join_mode.sql`의 TC 3-3-1이 같은 엔진 커밋·같은 TC 커밋에서 실행 샤드(일반 샤드 09 vs 재실행 샤드 00)나 앞선 테스트의 힙 페이지 상태와 무관하게 일관된 trace 출력을 내도록 한다.

**이슈 수행 이유**: 최근 14일(2026-11-24 ~ 2026-12-08) 동안 develop 대상 CI에서 실패 14회 / 통과 1,890회(실패율 0.7%, 11개 PR)가 관측되었고, 최근 72시간 내에도 5회 실패했다. 14회 중 10회는 구버전 PR 베이스, 미동기화 TC 브랜치, 또는 PR 자체 변경(PR #8948)으로 설명되지만, 나머지 4회(PR #8948, #8960, #8937, #8990의 shard 00 재실행)는 모두 최신 CBRD-28345 구현과 최신 정답을 갖춘 상태에서 동일한 TC 3-3-1 trace diff로 실패했다. 특히 PR #8937에서는 완전히 같은 엔진 커밋(`783dfe29d2`)과 같은 TC 커밋(`d6caf4fef7`)에서 shard 09는 통과하고 shard 00은 실패한 strict flaky 사례가 확인되었다.

**영향**: 무관한 PR의 실패 케이스 재실행 CI(shard 00)에서 간헐 실패가 발생해 PR 작성자가 통과한 변경을 다시 확인하고 재실행하는 비용이 반복된다. 조인 결과 행 수(`count(*) = 30000`)는 정상이며, trace 상의 런타임 필터 유지 여부와 Phase 2 역할 반전 표시가 바뀐다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 TC의 데이터 분포·`SHOW TRACE` 기대치 조정 또는 힙 스캔 순서 의존성 해소 방안을 결정한다.

---

## AI-Generated Context

## Description

### 증상

실패한 재실행 4건(PR #8948 run 47468623816, PR #8960 run 47495176740, PR #8937 run 47499532362, PR #8990 run 47704500962)은 모두 TC 3-3-1(`ta JOIN td`, `NO_PARALLEL_HASH_JOIN`)의 `SHOW TRACE` 출력에서만 정확히 4줄 diff를 낸다. 기대 결과는 런타임 필터가 일정 행 수 뒤 꺼지고(`off after ? rows`) Phase 2 역할 반전이 일어나지 않는 것이지만, 실제 결과는 런타임 필터가 꺼지지 않고 Phase 2 역할 반전(`reversed: true`)이 발생한다.

```diff
--- 02_hash_join_mode.answer
+++ 02_hash_join_mode.result (run 47704500962, shard 00)
@@ -1604,8 +1604,8 @@
     SCAN (table: dba.td), (heap time: ?, fetch: ?, ioread: ?, readrows: ?, rows: ?)
       SCAN (hash_probe: #?), (time: ?, readrows: ?, readkeys: ?, rows: ?)
-           (spill: time: ?, fetch: ?, ioread: ?, readrows: ?, rows: ?)
-      SUBQUERY (uncorrelated)
-        HASH BUILD #? (time: ?, fetch: ?, fetch_time: ?, ioread: ?, rows: ?, method: hybrid)
-          RUNTIME FILTER (keys: ?, rows: ?, dropped: ?, off after ? rows)
+           (spill: time: ?, fetch: ?, ioread: ?, readrows: ?, rows: ?, reversed: true)
+      SUBQUERY (uncorrelated)
+        HASH BUILD #? (time: ?, fetch: ?, fetch_time: ?, ioread: ?, rows: ?, method: hybrid)
+          RUNTIME FILTER (keys: ?, rows: ?, dropped: ?)
           SCAN (table: dba.ta), (heap time: ?, fetch: ?, ioread: ?, readrows: ?, rows: ?)
```

### 원인 추정 (코드·데이터 구조 대조)

`02_hash_join_mode.sql`과 엔진 `src/query/query_hash_join.c`의 동작을 대조하면 두 diff 줄이 연동되는 이유가 설명된다.

1. TC 3-3-1은 `ta`(30,001행, 키 `1..30000` 각 1행 + NULL)를 build로 두고 `td`(80,001행, 키 `4, 8, ..., 80000` 각 4행 + NULL)를 probe로 스캔한다. `td`의 앞 7,500행(키 `4..30000`)은 모두 `ta`와 일치하고, 뒤 12,500행(키 `30004..80000`)은 모두 불일치한다(전체 4사이클 반복).
2. 엔진의 `hjoin_rtf_entry_sample()`(`src/query/query_hash_join.c`)는 probe 입력 처음 `HJOIN_RTF_PROBE_SAMPLE`(4,096행) 시점에 `entry->dropped * 8 < entry->rows`(드롭률 12.5% 미만)이면 런타임 필터를 비활성화하고 `off after ? rows`를 남긴다.
3. 일반 실행(shard 09)처럼 `td`가 새 힙 페이지에 삽입 순서대로 적재되면 처음 4,096행(키 `4..16384`)이 전부 `ta`와 일치하므로 `dropped == 0`이 되어 런타임 필터가 꺼진다. 그러면 `td`의 나머지 행들이 대부분 Phase 2 스필 파티션으로 넘어가 `probe_part > build_part` 상태가 유지되므로 `reversed: true`가 발생하지 않는다.
4. 반면 앞선 수천 개 테스트가 테이블 생성·삭제를 반복한 같은 서버 세션(shard 00 재실행, `split.meta`상 `unit=case`, `par=1`, 약 2,400~3,700케이스 순차 실행)에서는 `td` 삽입 시 앞쪽 빈 힙 페이지가 재사용되어 나중 삽입된 불일치 행(`30004..80000`)이 앞쪽 페이지에 배치될 수 있다. 이때 처음 4,096 스캔 행에서 드롭률이 12.5% 이상이 되면 런타임 필터가 끝까지 켜져 `td`의 불일치 약 50,000행을 걸러내고, 남은 `td` 파티션 크기가 `ta`(30,001행)보다 작아져 `hjoin_p2_should_reverse()`가 `reversed: true`를 선택하는 것으로 추정된다. 힙 페이지 실제 배치 여부는 ANALYSIS에서 확인이 필요하다.

### 발생 빈도 (2026-11-24 ~ 2026-12-08, develop 대상 CI)

- 14일 누적 실패 14회 / 통과 1,890회(실패율 0.7%, 11개 PR), 최근 72시간 실패 5회 / 통과 181회(실패율 2.7%).
- 이번 이슈 대상인 **TC 3-3-1 런타임 필터·반전 변동 실패는 4건**(모두 2026-12-05 이후 shard 00 재실행):
  - PR #8948: run 47468623816 (shard 00, 엔진 `d58e27f25d`, 2026-12-05; PR 자체 `ON` 조건 순서 diff와 함께 발생) vs 같은 엔진 `d58e27f25d`의 run 47316871421 (shard 09, 2026-12-04)에서는 TC 3-3-1 통과
  - PR #8960: run 47495176740 (shard 00, 엔진 `44a7729dd9`, 2026-12-05) FAIL vs 같은 엔진 `44a7729dd9`의 run 47335081404·47507039019 (shard 09) PASS
  - PR #8937: run 47499532362 (shard 00, 엔진 `783dfe29d2`, TC `d6caf4fef7`, 2026-12-05) FAIL vs **같은 엔진 `783dfe29d2`·같은 TC `d6caf4fef7`**의 run 47507045914 (shard 09, 2026-12-05) PASS
  - PR #8990: run 47704500962 (shard 00, 엔진 `24f5232780`, 2026-12-06) FAIL vs 같은 엔진 `24f5232780`의 run 47673045621 (shard 09) PASS
- 나머지 10건은 이 이슈와 별개 원인으로 확인되었다: 6건은 PR 베이스가 CBRD-28345(#8863) 이전 커밋이라 구형 `HASHJOIN` trace가 출력된 경우(PR #8630, #8052, #8903, #8878 3건), 3건은 PR의 TC 브랜치가 정답 갱신(cubrid-testcases#4605) 이전 커밋이었던 경우(PR #8863, #8525, #8362), 1건은 PR #8948 자체의 `ON` 절 조건 출력 순서 변경이다(run 47316871421).

### 실패 예시

- <https://github.com/CUBRID/cubrid/actions/runs/47704500962> (PR #8990, sql shard 00, 2026-12-06)
- <https://github.com/CUBRID/cubrid/actions/runs/47499532362> (PR #8937, sql shard 00, 2026-12-05)
- <https://github.com/CUBRID/cubrid/actions/runs/47495176740> (PR #8960, sql shard 00, 2026-12-05)
- <https://github.com/CUBRID/cubrid/actions/runs/47468623816> (PR #8948, sql shard 00, 2026-12-05)

### ANALYSIS 확인 사항

- 동일 서버 세션에서 선행 테이블 생성·삭제 뒤 `INSERT INTO td ... SELECT`가 실제로 앞쪽 빈 힙 페이지(bestspace)를 재사용해 `td`의 스캔 순서가 바뀌는지 확인한다.
- TC 3-3-1의 의도가 런타임 필터 조기 종료와 비반전(non-reversed) 스필을 검증하는 것이라면, 앞쪽 행 매칭 분포가 힙 페이지 순서에 좌우되지 않게 테스트 데이터를 고르게 섞거나(예: 4,096행 내 일정 비율 일치/불일치 또는 단일 페이지 할당 조건) `SHOW TRACE` 기대 범위를 조정할지 결정한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈)
- CBRD-27379: `02_hash_join_mode.sql` 원본 이슈
- CBRD-28345: 해시 조인 런타임 필터 샘플링과 Phase 2 역할 반전(`reversed: true`)을 도입한 이슈 (PR #8863, cubrid-testcases#4605)

# [TC][flaky] width_bucket_numeric_err.sql: ORDER BY 없는 SELECT가 heap scan 순서 변동으로 간헐 실패한다

`sql/_24_aprium_qa/_02_sql_extension/issue_4209_width_bucket/cases/width_bucket_numeric_err.sql`

**한 줄 요약**: `ORDER BY` 없이 `wb_num_err` 테이블을 조회하는 쿼리들이 간헐적으로 삽입 순서와 다른 행 순서(19·20번째 행 또는 15번째 행 뒤바뀜)를 반환해 `test_sql`과 `test_sql_by_cci`가 실패하므로 `ORDER BY`를 보강해야 한다.

## Issue Triage

**이슈 수행 목적**: `width_bucket_numeric_err.sql`의 `ORDER BY` 없는 조회 쿼리에 확정 정렬 조건을 추가해 heap scan 순서 변동과 무관하게 같은 결과를 내도록 한다.

**이슈 수행 이유**: 같은 PR #9305의 동일 head(`aba82601a7`)에서 실행한 CI 중 run `51248959969`(`shard 06`, `test_sql`)에서는 실패하고 직후 run `51259629693`(`shard 06`, `test_sql`)에서는 통과해 strict flaky 조건을 충족한다. 또한 2026-11-18(`44335124432`)과 2026-11-30(PR #8837 `46398041134`, `test_sql_by_cci`)에서도 같은 테스트의 행 순서 변동 실패가 관측됐다.

**영향**: 값과 `width_bucket` 계산 결과는 모두 정상인데도 행 순서 차이만으로 unrelated PR CI의 `test_sql` 및 `test_sql_by_cci`가 실패로 판정돼 PR 작성자와 리뷰어가 불필요한 원인 조사와 재실행을 수행하게 된다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### 증상

`width_bucket_numeric_err.sql`의 앞부분 테스트(38~59줄)는 `order by 1, 2` 등을 지정하지만, 63~84줄의 여러 `SELECT`문(`--TEST: marginal values ...`, `--TEST: big/marginal values to count`, `--TEST: [er] out-of-range ...`, `--TEST: null values`)에는 `ORDER BY`가 없다. heap scan 순서가 조금만 달라져도 19·20번째 행(`11111.112`/`11111.111`, `70000000`/`80000000`)이나 15번째 행(`11111.116`) 순서가 바뀌어 diff가 발생한다.

```text
[Query]
select col6, col1, width_bucket(col6, 11111.111, 11111.131, 10000000) wb from wb_num_err;

[Diff]
--- answer
+++ actual
@@ -17,6 +17,6 @@
 11111.115     50000     2000000
 11111.114     50000     1500000
 11111.113     50000     1000000
-11111.112     50000     500000
 11111.111     50000     1
+11111.112     50000     500000

[Query]
select col3, col4, width_bucket(3.402823466E+40, 10000000, 80000001, 3) wb from wb_num_err;

[Diff]
--- answer
+++ actual
@@ -17,6 +17,6 @@
 40000000     12345.56789     4
 50000000     12345.06789     4
 60000000     12345.56789     4
-70000000     12345.06789     4
 80000000     12345.56789     4
+70000000     12345.06789     4
```

### 발생 빈도 (2026-11-18 ~ 2026-12-23, develop 대상 CI)

- `test_sql` 기준 누적 2건 실패 / 4,272건 통과(PR #9305 동일 head `aba82601a7`에서 1실패·1통과로 strict flaky 확인).
- `test_sql_by_cci`에서도 동일 `ORDER BY` 누락 쿼리들의 15번째 행 순서 변동 실패가 별도 관측됨(PR #8837).

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/51248959969 (PR #9305, `test_sql` shard `06`, 2026-12-23)
- https://github.com/CUBRID/cubrid/actions/runs/46398041134 (PR #8837, `test_sql_by_cci` shard `06`, 2026-11-30)
- https://github.com/CUBRID/cubrid/actions/runs/44335124432 (`test_sql` shard `06`, 2026-11-18)

### ANALYSIS 확인 사항

- `width_bucket_numeric_err.sql` 63~84줄에서 `ORDER BY`가 빠진 `SELECT`문들에 정렬 키(예: `col6` PK 등 유일 키)를 추가하고, 필요 시 `width_bucket_numeric_err.answer` 및 CCI 답지를 함께 갱신해도 원 테스트 의도가 유지되는지 확인한다.
- 동일 디렉터리의 인접 `width_bucket` SQL 케이스들에도 `ORDER BY` 누락이 있는지 함께 점검한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (`Relates` 연결)
- 중복 검색: `CUBRIDQA` 및 `CBRD`에서 `width_bucket_numeric_err`로 열린 중복 이슈 없음 (`CUBRIDSUS-4209`, `CUBRIDSUS-7720`, `CUBRIDSUS-10623`은 2010~2013년 Closed).

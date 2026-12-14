# [TC][seems-broken] 13_sum_avg.sql, 1_cast.sql, 4_mod.sql, 3_select_into_param_insert.sql: CUBRID/cubrid-testcases#3208 머지 이후 DOUBLE·NUMERIC 출력이 답지와 달라 매번 실패한다

`sql/_36_guava/cbrd_26006_float_numeric/_07_built_in_functions/cases/13_sum_avg.sql`

**한 줄 요약**: 2026-12-14 CUBRID/cubrid-testcases#3208로 추가된 CBRD-26006 Float NUMERIC 후반부 TC 중 4개가 머지 직후 모든 PR의 `test_sql`·`test_sql_by_cci`에서 같은 DOUBLE·NUMERIC 반올림·표기 diff로 계속 실패한다.

## Issue Triage

**이슈 수행 목적**: 4개 TC가 현재 develop CI의 `test_sql`(JDBC)과 `test_sql_by_cci`(CCI)에서 왜 답지와 다른 값을 내는지(답지 생성 환경 차이인지 엔진/드라이버 출력 차이인지) 확인하고 일관되게 통과하도록 수정한다.

**이슈 수행 이유**: 2026-12-14 01:10Z에 CUBRID/cubrid-testcases#3208(`7d3d3fea23`)이 머지된 이후, 이 TC 커밋을 포함해 실행된 서로 다른 PR 3건(#9153, #9198, #9111)에서 4개 TC 모두 3회 실패, 통과 0회(실패율 100%)를 기록했다. `test_sql`(debug)뿐 아니라 `test_sql_by_cci`(release)에서도 동일한 diff로 실패해 재실행으로 우회할 수 없다.

**영향**: 최신 `cubrid-testcases` develop 위로 실행되는 모든 PR에서 `test_sql` shard 09와 `test_sql_by_cci` shard 09가 매번 실패한다. 또한 CBRD-26006의 부동소수점·NUMERIC 변환 경계 검증이 CI에서 통과되지 않은 상태로 남는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 대상 TC (4개, 같은 원인)

- `sql/_36_guava/cbrd_26006_float_numeric/_07_built_in_functions/cases/13_sum_avg.sql`
- `sql/_36_guava/cbrd_26006_float_numeric/_07_built_in_functions/cases/1_cast.sql`
- `sql/_36_guava/cbrd_26006_float_numeric/_07_built_in_functions/cases/4_mod.sql`
- `sql/_36_guava/cbrd_26006_float_numeric/_09_pl_csql/cases/3_select_into_param_insert.sql`

4개 TC는 모두 CUBRID/cubrid-testcases#3208(2026-12-14 01:10Z 머지)에서 추가되었고, PR 본문에 따르면 2026-12-11 `4a30650`(2026-12-10 커밋) 기준으로 답지를 갱신하며 기존 `.answer_cci` 6개를 삭제했다. 머지 이후 CI의 `test_sql`과 `test_sql_by_cci` 모두에서 같은 4개만 실패했다.

### 증상

4개 TC 모두 `DOUBLE` 정밀도 또는 `CAST(DOUBLE AS NUMERIC)`·`AVG`·`MOD` 결과의 끝자리 반올림이 답지와 다르다(PR #9111 run 49197581449 `sql` shard 09, PR #9198·#9153 동일).

1. `13_sum_avg.sql`:

```text
[Query]
SELECT SUM(v) AS s, COUNT(v) AS c, AVG(v) AS a FROM agg_fn;

[Diff]
--- answer
+++ actual
@@ -1,3 +1,3 @@
 s    c    a    
-6.140000000000000000000000000000000000000     5     1.2280000000000002     
+6.140000000000000000000000000000000000000     5     1.228     
```

2. `1_cast.sql`:

```text
[Query]
SELECT CAST(CAST(0.0000000000000000000000001 AS DOUBLE) AS NUMERIC);

[Diff]
--- answer
+++ actual
@@ -1,3 +1,3 @@
 cast( cast(0.0000000000000000000000001 as double) as numeric)    
-0.00000000000000000000000009999999999999999     
+0.0000000000000000000000001     

[Query]
SELECT CAST(CAST(0.9999999999999999 AS DOUBLE) AS NUMERIC); -- may become 1 due to DOUBLE rounding
SELECT CAST(CAST(0.090000000000000000000000000000000000000009 AS DOUBLE) AS NUMERIC);

[Diff]
--- answer
+++ actual
@@ -1,5 +1,5 @@
 cast( cast(0.9999999999999999 as double) as numeric)    
-1     
+0.9999999999999999     
```

3. `4_mod.sql`:

```text
[Query]
SELECT MOD(
99999999999999999999999999999999999999990000000000000000...0000,
1e-252
);

[Diff]
--- answer
+++ actual
@@ -1,3 +1,3 @@
 mod(..., 1e-252)    
-3.9870133455586E-253     
+2.4214903114490293E-253     
```
(음수 피제수 `MOD(-..., 1e-252)`도 `-3.9870133455586E-253` 대신 `-2.4214903114490293E-253`이 출력된다.)

4. `3_select_into_param_insert.sql`:

```text
[Query]
CALL plpc_print_param_1(CAST(123456789.9999999999999999 AS DOUBLE));
SELECT CAST(123456789.9999999999999999 AS DOUBLE) AS server_double;
SELECT CAST(CAST(123456789.9999999999999999 AS DOUBLE) AS NUMERIC) AS server_to_numeric;

[Diff 요약]
- answer: 123456789.9999999 / 1.2345678999999999E8 / 0.00000000000000000000000009999999999999999 / 9.999999999999999E-26
+ actual: 123456790 / 1.2345679E8 / 0.0000000000000000000000001 / 1.0E-25
```

### 발생 빈도 (2026-12-14 01:10Z 머지 이후, develop 대상 CI)

- 4개 TC 모두 3회 실패 / 0회 통과(실패율 100%, `test_sql` debug 및 `test_sql_by_cci` release 모두 실패).
- 실패 PR 3개: #9153(`87f9c0dd56`), #9198(`bcbf4f2530`), #9111(`ce9a9fc0b6`, 이후 develop `f1d3d6f9be`로 머지).
- 같은 PR의 `cbrd_26006_float_numeric/_07`~`_11`의 나머지 TC들은 모두 통과했다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/49197581449 (PR #9111, sql shard 09 및 sql_by_cci shard 09, 2026-12-14)
- https://github.com/CUBRID/cubrid/actions/runs/49197680392 (PR #9198, sql shard 09, 2026-12-14)
- https://github.com/CUBRID/cubrid/actions/runs/49195923686 (PR #9153, sql shard 09, 2026-12-14)

### ANALYSIS 확인 사항

- `SELECT CAST(123456789.9999999999999999 AS DOUBLE)` 등 단순 `DOUBLE` 리터럴 캐스트 결과까지 CI(`1.2345679E8`)와 PR #3208의 로컬 답지(`1.2345678999999999E8`)가 다르다. 로컬 실행과 CI 환경(CTP 버전, 드라이버/출력 포맷, 빌드 옵션, 혹은 `4a30650` 이후 머지된 엔진 변경) 중 무엇 때문에 차이가 나는지 확인한다.
- PR #3208에서 지운 `.answer_cci`를 포함한 6개 파일 중 `6_round.sql`, `7_trunc.sql`은 통과하고 위 4개만 실패했다. 4개 파일의 답지를 CI 출력에 맞게 갱신할지, 아니면 `DOUBLE`→`NUMERIC` 변환이나 출력 정밀도 처리에 의도치 않은 변화가 있었는지 판정한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈)
- CBRD-26006: Scale 범위 확장 및 Floating-Point NUMERIC 타입 지원 (원본 이슈)
- 중복 검색 결과 위 4개 TC의 머지 후 실패를 다루는 기존 이슈는 없다.

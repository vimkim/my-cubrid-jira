# [TC][seems-broken] cbrd_28680.sql: NATURAL JOIN 공통 컬럼 병합(CBRD-27980) 뒤 Case 10의 SELECT * ... ORDER BY 1, 4가 -494로 실패한다

`sql/_13_issues/_26_2h/cases/cbrd_28680.sql`

**한 줄 요약**: CBRD-28680 회귀 TC `cbrd_28680.sql`이 같은 날 develop에 들어간 CBRD-27980(NATURAL JOIN 공통 컬럼 병합)과 맞물려, CBRD-27980 수정을 포함한 모든 엔진에서 Case 10의 `SELECT * ... NATURAL JOIN ... ORDER BY 1, 4`가 Error:-494로 실패한다. 이 이슈는 이 TC를 병합 후 결과에 맞게 고친다.

## Issue Triage

**이슈 수행 목적**: `cbrd_28680.sql`이 CBRD-27980과 CBRD-28680 수정을 모두 포함한 develop 엔진에서 통과하게 하고, Case 10이 원래 확인하려던 것(NUMERIC 키 해시 조인에서 SELECT * 결과가 nested loop 조인과 같은지)을 계속 확인하게 한다.

**이슈 수행 이유**: 이 TC는 2026-12-09 18:39 KST(cubrid-testcases PR #4855, `9ce4629bd`)에 develop에 들어갔다. 다음 날 2026-12-10 09:12 KST에 CBRD-27980 엔진 수정(CUBRID/cubrid PR #8992, develop `8f9d0b64d7`)이 들어가 SELECT * NATURAL JOIN의 공통 컬럼이 결과에서 한 열로 병합되었다. 같은 시각 들어간 CBRD-27980 TC 수정(cubrid-testcases PR #4817, `765a89ca6`)은 NATURAL JOIN TC 14개의 정답과 ORDER BY 위치 목록을 병합 후 열 수에 맞췄지만, 하루 전에 추가된 `cbrd_28680.sql`은 포함하지 않았다. 그 뒤 `8f9d0b64d7`을 포함한 엔진에서 이 TC는 73회 모두 실패했고(서로 다른 PR 57개와 develop 기반 수동 실행 2회), 통과는 0회다.

**영향**: develop 기반 PR의 SQL 스위트(shard 03)가 이 TC 때문에 계속 실패한다. 실패는 결정적이라 재실행으로 해결되지 않고, PR 작성자와 리뷰어는 PR마다 이 실패가 자기 변경과 무관한지 직접 확인해야 한다. Case 1~9는 통과하므로 CBRD-28680 수정 자체가 깨진 것은 아니다. 다만 Case 10이 실패하는 동안 CBRD-28680이 보고한 쿼리 형태(SELECT * NATURAL JOIN의 해시 조인)는 CI에서 검증되지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 증상

Case 10의 두 문장만 정답과 다르다. 두 테이블 `nj_dept(id, dname)`와 `nj_budget(id, budget)`의 NATURAL JOIN에 `SELECT *`를 쓰고 `ORDER BY 1, 4`로 정렬한다. 정답 파일은 공통 컬럼 `id`가 양쪽에서 두 번 나오는 4열 결과(`id dname id budget`)를 기대한다. CBRD-27980 이후 결과는 `id`가 한 열로 병합된 3열이므로, 정렬 위치 4가 열 수를 넘어 의미 오류 -494(ER_PT_SEMANTIC)가 나는 것으로 보인다(CBRD-27980 TC 수정 `765a89ca6`의 커밋 메시지도 같은 이유로 ORDER BY 위치 목록을 줄였다고 적는다). 해시 조인과 nested loop 조인 모두 같다.

```text
[Query]
select /*+ use_hash */ * from nj_dept natural join nj_budget order by 1, 4;

[Diff]
--- answer
+++ actual
@@ -1,20 +1,1 @@
-id    dname    id    budget
-1     sales     1     100
-2     dev     2     200
-2     dev     2     250
-
-Query plan:
 ...
-select /*+ USE_HASH */ nj_dept.id, nj_dept.dname, nj_budget.id, nj_budget.budget from nj_dept nj_dept, nj_budget nj_budget where nj_dept.id=nj_budget.id order by ?, ?
+Error:-494

[Query]
select /*+ use_nl */ * from nj_dept natural join nj_budget order by 1, 4;

[Diff]
--- answer
+++ actual
@@ -1,5 +1,1 @@
-id    dname    id    budget
-1     sales     1     100
-2     dev     2     200
-2     dev     2     250
-
+Error:-494
```

확인한 실패 실행 4회(아래 실패 예시)의 diff는 모두 위와 같다. CBRD-27980 TC 수정(`765a89ca6`)도 다른 TC에서 같은 형태의 `SELECT * ... NATURAL JOIN ... ORDER BY` 위치 목록을 병합 후 열 수로 줄이고, 정답을 병합된 열로 바꿨다.

### 발생 빈도 (2026-12-09 ~ 2026-12-11, develop 대상 CI)

- 엔진에 CBRD-27980 수정 `8f9d0b64d7`이 있으면: 실패 73회, 통과 0회. PR 실행 71회(서로 다른 PR 57개)와 `8f9d0b64d7` 이후 develop 기반 수동 실행 2회다. 첫 실패 2026-12-10 14:30 KST, 마지막 확인한 실패 2026-12-11 06:54 KST.
- 엔진에 CBRD-28680 수정 `d106c50fa9`는 있고 `8f9d0b64d7`은 없으면: 통과 66회, 실패 0회. PR 실행 47회(서로 다른 PR 36개)와 develop 커밋 직접 실행 19회다.
- 엔진에 `d106c50fa9`도 없으면(2026-12-09, PR 실행 3회): Case 9에서 debug 서버가 `qdata_check_output_column` assert로 멈춰 실패했다. 이는 CBRD-28680이 수정한 결함이며 이 이슈의 대상이 아니다.
- 2026-12-10 22:40 KST 전후로 CI의 CTP 버전이 바뀌고 cubrid-testcases `bfe6a0dcd`(CUBRIDQA-1704)가 CCI 정답 파일을 정리했지만, 이 TC의 실패와는 관계없다. `8f9d0b64d7`을 포함한 엔진에서는 TC 리비전에 `bfe6a0dcd`가 있는 관측 31건과 없는 관측 53건이 같은 diff로 실패했다.

### 실패 예시

- <https://github.com/CUBRID/cubrid/actions/runs/48442884399> (PR #8886, sql shard 03, 2026-12-10, CTP 변경 전)
- <https://github.com/CUBRID/cubrid/actions/runs/48513700992> (develop 기반 수동 실행, sql shard 03, 2026-12-10)
- <https://github.com/CUBRID/cubrid/actions/runs/48554046852> (PR #9145, sql shard 03, 2026-12-11)
- <https://github.com/CUBRID/cubrid/actions/runs/48567965269> (PR #9090, sql shard 03, 2026-12-11)

### ANALYSIS 확인 사항

- Case 10을 병합 후 결과에 맞게 고치는 방법: ORDER BY 위치를 `1, 3`으로 줄이고 정답을 `id dname budget` 3열로 다시 만들지(`765a89ca6`과 같은 방식), 아니면 Case 10의 원래 의도(빌드 쪽 키 열의 값이 유지되는지)를 살리기 위해 `nj_budget.id` 같은 한정 컬럼을 select 목록에 명시할지. 병합된 `id`가 어느 쪽 값을 내는지에 따라 Case 10이 해시 조인 빌드 쪽 키를 여전히 확인하는지도 정한다.
- 정답의 Query stmt 줄(`select ... nj_dept.id, nj_dept.dname, nj_budget.id, nj_budget.budget ...`)도 병합 후 다시 쓰인 문장으로 바뀌므로 정답 재생성이 필요하다.
- `765a89ca6` 작성 시점 이후 develop에 추가된 다른 SQL TC에도 `SELECT *`와 NATURAL JOIN을 함께 쓴 문장이 남아 있는지.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈).
- CBRD-28680: 이 TC가 검증하는 NATURAL JOIN 키 타입 수정(Closed). 수정은 CUBRID/cubrid PR #9053, develop `d106c50fa9`.
- CBRD-27980: NATURAL JOIN 공통 컬럼 병합(Resolved). 이 변경 이후 Case 10의 기대 결과가 달라졌다. TC 수정은 cubrid-testcases PR #4817.
- 같은 실패를 다루는 다른 이슈는 찾지 못했다.

# [TC][seems-broken] cbrd_28114.sql: CBRD-28116 머지 후 Case 1 질의 계획의 IS NOT NULL 조건이 answer와 달라 상시 실패한다

`sql/_36_guava/cbrd_28114/cases/cbrd_28114.sql`

**한 줄 요약**: CBRD-28114 회귀 TC가 develop에 들어간 직후부터 모든 CI 실행에서 실패한다. answer가 CBRD-28116(#8941) 머지 이전 엔진의 질의 계획으로 만들어져, MIN/MAX와 ROWNUM이 함께 있는 Case 1 질의에서 더는 생기지 않는 `v.x is not null` 조건을 기대하기 때문이다.

## Issue Triage

**이슈 수행 목적**: cbrd_28114.sql이 현재 develop 엔진에서 통과하게 하여 CBRD-28114 수정을 CI에서 다시 검증한다.

**이슈 수행 이유**: TC가 머지된 2026-12-15 이후 CI 42회 실행이 모두 실패했다(서로 다른 PR 27개, develop 커밋 13개 포함). 통과 3회는 모두 머지 전 PR #9069 자체의 실행이다. CBRD-28114 수정 커밋(develop `514b6a775f`) 자체에서도 실패하므로 엔진 수정 누락이 아니라 answer 문제다.

**영향**: SQL 스위트를 실행하는 모든 PR이 이 TC 하나로 실패하고, 작성자와 리뷰어가 매번 자기 변경과 무관한지 확인해야 한다. 실패하는 동안 CBRD-28114 수정(ROWNUM 상한을 정렬된 파생 테이블로 복사)도 CI에서 검증되지 않는다. 질의 결과 행은 같고 출력되는 계획 문장만 다르므로 제품 결함 근거는 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### 증상

Case 1의 두 질의(`select max(v.x) from v_ord v where rownum = 1;`과 그 `NO_PUSH_PRED` 짝)에서 계획의 sargs와 재작성된 질의문만 answer와 다르다. 다른 Case와 질의 결과는 일치한다.

```text
[Query]
select max(v.x) from v_ord v where rownum = 1;

--- answer
+++ actual
@@ -13,7 +13,7 @@
 Query plan:
 sscan
     class: v node[?]
-    sargs: term[?] AND term[?]
+    sargs: term[?]
     cost:  ? card ?
 Query stmt:
-select max(v.x) from (select v.x from t_ord v order by ? for orderby_num()<= ?:? ) v (x) where v.x is not null  and (rownum= ?:? )
+select max(v.x) from (select v.x from t_ord v order by ? for orderby_num()<= ?:? ) v (x) where (rownum= ?:? )
```

`NO_PUSH_PRED` 질의도 같은 형태로 `v.x is not null  and` 조건 하나만 빠진다. develop 실행과 PR 실행의 diff가 같다.

### 원인 추정

- TC는 cubrid-testcases PR #4872(커밋 `30c8d66496`)로 2026-12-15T08:30Z에 develop에 들어갔고, 엔진 수정 PR #9069(develop `514b6a775f`)와 같은 시각에 머지되었다.
- PR #9069의 마지막 CI 실행(2026-12-15T05:19Z)은 develop `42aec94673`을 기준으로 했다. 그 11분 뒤인 05:30Z에 CBRD-28116(PR #8941, develop `bb02efa3e0`)이 머지되었다.
- `bb02efa3e0`은 `pt_add_null_filter_for_min_max_opt ()`가 WHERE에 ROWNUM이 있으면 MIN/MAX용 IS NOT NULL 조건을 추가하지 않도록 바꾸었다(ROWNUM 번호가 NULL 필터로 달라지는 문제 수정). answer는 이 변경 이전 엔진의 출력이라 `v.x is not null` 조건을 기대한다.
- 실패한 모든 엔진 커밋은 `bb02efa3e0`을 포함하고, 통과한 PR #9069 실행의 기준 커밋 `42aec94673`은 포함하지 않는다.

### 발생 빈도 (2026-12-15 ~ 2026-12-16, develop 대상 CI)

- TC 머지 이후 42회 실행, 42회 실패(서로 다른 PR 27개, develop 커밋 대상 실행 13회). 첫 실패 2026-12-15T12:09Z, 마지막 확인 2026-12-15T21:38Z.
- 통과 3회는 모두 머지 전 PR #9069의 실행이다(2026-12-09, 12-11, 12-15T05:19Z).
- 같은 엔진·TC 커밋에서 통과와 실패가 섞인 경우는 없다(flaky 아님).
- 실패한 실행에서 함께 실패한 다른 TC는 없다(같은 shard의 충돌로 인한 연쇄 실패가 아니다).

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/49576375552 (develop `514b6a775f` 실행, shard 09, 2026-12-15)
- https://github.com/CUBRID/cubrid/actions/runs/49531116092 (PR #9218, shard 09, 2026-12-15)
- https://github.com/CUBRID/cubrid/actions/runs/49501327002 (PR #9203, shard 09, 2026-12-15, 첫 실패)

### ANALYSIS 확인 사항

- `bb02efa3e0` 이후 develop에서 Case 1 출력이 의도된 동작인지 확인한다. 커밋 설명대로라면 ROWNUM이 있는 MIN/MAX 질의에 IS NOT NULL을 넣지 않는 것이 맞고, `t_ord.x`는 NOT NULL 컬럼이라 결과도 같다.
- 맞다면 현재 develop에서 cbrd_28114.answer의 Case 1 두 질의 부분을 갱신한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈)
- CBRD-28114: 이 TC가 검증하는 원 이슈 (Resolved, PR #9069)
- CBRD-28116: answer와 다른 출력을 만든 변경 (PR #8941)

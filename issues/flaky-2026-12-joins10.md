# [TC][flaky] joins10.sql, joins12.sql: ORDER BY 없는 조인 결과의 두 행 순서가 CI 케이스 단위 재실행에서 뒤바뀌어 NOK가 된다

`medium/_02_xtests/cases/joins10.sql`

**한 줄 요약**: medium `_02_xtests`의 joins10.sql과 joins12.sql은 ORDER BY 없이 두 행을 조회하는데, CI가 실패한 디렉터리를 케이스 단위로 다시 돌린 실행에서는 두 행의 순서가 답지와 반대로 나와 10회 모두 실패했고, 디렉터리 전체를 돌린 실행에서는 한 번도 실패하지 않았다.

## Issue Triage

**이슈 수행 목적**: 두 TC가 실행 순서나 앞선 TC가 남긴 데이터 상태와 관계없이 같은 결과를 내게 하고, 순서 차이가 TC 결함일 뿐 엔진 결함이 아닌지 확인한다.

**이슈 수행 이유**: 2026-11-30 ~ 2026-12-13 develop 대상 CI에서 두 TC는 각각 10회 실패, 1,439회 통과했다. 실패 10회는 모두 medium shard 00을 케이스 단위로 재실행한 실행(서로 다른 PR 9개, 2026-12-10 17:09Z ~ 12-11 09:30Z)이고, 같은 기간 케이스 단위 재실행 10회가 전부 실패했다. 디렉터리 단위로 실행한 493회(2026-12-09 이후)는 모두 통과했다. PR #9133에서는 같은 엔진·TC 커밋으로 케이스 단위 실행은 실패하고 디렉터리 단위 실행은 통과했다.

**영향**: CI가 medium `_02_xtests`의 실패를 케이스 단위로 재실행할 때마다 두 TC가 함께 실패하므로, 원래 실패를 고친 PR도 재실행에서 무관한 실패를 다시 확인해야 한다. 2026-12-11에는 CBRD-28828의 답지 수정을 반영한 PR 다수가 이 때문에 medium을 한 번 더 실행했다. 조회 결과의 행 집합은 같고 순서만 다르므로, 지금까지의 증거로는 제품 결함 가능성은 낮다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 대상 TC (2개, 같은 원인)

- `medium/_02_xtests/cases/joins10.sql` (답지 `medium/_02_xtests/answers/joins10.answer`)
- `medium/_02_xtests/cases/joins12.sql` (답지 `medium/_02_xtests/answers/joins12.answer`)

두 TC는 같은 질의와 같은 답지를 가지며, 모든 CI 실행에서 함께 실패하고 함께 통과했다. 그래서 이 이슈 하나에서 다룬다. 두 파일은 2022-04-07(`7f2bc71d5`) 이후 바뀌지 않았다.

### 증상

```text
[Query]
autocommit off;
select product_code, descr, d.location, name
from joe.surplus_stock_v d, joe.employees_v e
where d.location = e.location;

[Diff]
--- answer
+++ actual
@@ -1,4 +1,4 @@
 product_code    descr    location    name
-2     roue     marseilles     marcel marceau
 2     roue     marseilles     marcel proust
+2     roue     marseilles     marcel marceau
```

실패 10회 모두 diff가 같다. 두 행의 값은 답지와 같고 순서만 반대다. 질의에 ORDER BY가 없으므로 두 행의 순서는 질의 의미로 정해지지 않는다.

### 실행 방식에 따른 차이

CI medium shard는 두 가지 방식으로 실행된다.

| 실행 방식 | 실행 계획 | 기간 (2026-12-09 ~ 12-13) |
|---|---|---|
| 디렉터리 단위 (첫 실행) | medium 디렉터리 8개를 디렉터리 순서대로 실행 | 493회 모두 통과 |
| 케이스 단위 (같은 PR에서 실패한 TC가 있던 shard를 다시 실행) | `_02_xtests` 케이스 441~444개를 케이스 목록 순서로 실행. 목록은 `xseq.sql`, `xmother.sql`, ... 처럼 대체로 이름 역순이며, `joins9.sql` ... `joins1.sql`, `joins12.sql`, `joins10.sql` 순서다 | 10회 모두 실패 |

- 케이스 단위 실행 10회는 모두 직전 실행의 `_02_xtests` 실패 3건(CBRD-28828의 6670.sql, num_minmax.sql, test_to_number_QA.sql)을 다시 돌리려고 생긴 것이다. 2026-12-11 09:30Z 이후에는 이 shard의 케이스 단위 실행이 없었고, 두 TC의 실패도 없다. 원인이 없어진 것은 아니므로 `_02_xtests`의 다른 TC가 실패해 케이스 단위로 재실행되면 다시 실패할 것으로 본다.
- 실패한 케이스 단위 실행에서 두 TC 외에 medium에서 실패한 TC는 없다.
- 두 TC의 결과는 엔진 커밋(9개 모두 다름)이나 TC 브랜치의 CUBRIDQA-1704 답지 통합 커밋(`bfe6a0dcd`) 포함 여부와 관계가 없었다.

### 원인 추정 (확인 필요)

medium TC는 shard 안에서 같은 데이터베이스를 차례로 사용하는 것으로 보인다. 케이스 단위 실행에서는 `_02_xtests`의 다른 TC들이 joins10·joins12보다 먼저, 그리고 디렉터리 단위 실행과 다른 순서로 실행된다. 그 TC들(`joe.employees_v`, `joe.surplus_stock_v`를 갱신·삭제한 뒤 롤백하는 `updat*`, `del*`, `insert*` 등)이 남긴 힙의 레코드 위치나 통계가 달라지면, ORDER BY 없는 조인 결과의 행 순서도 달라질 수 있다.

### 발생 빈도 (2026-11-30 ~ 2026-12-13, develop 대상 CI)

- joins10.sql: 10회 실패 / 1,439회 통과, joins12.sql: 같음. 실패는 모두 medium shard 00, debug 빌드다.
- 실패 PR 9개: #9133, #9062, #9099(2회), #9093, #9123, #9036, #9034, #9071, #8941
- 같은 엔진·TC 커밋에서 통과와 실패가 섞인 묶음: PR #9133 1건 (run 48600396698 케이스 단위 실패, run 48603409660 디렉터리 단위 통과)

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/48600396698 (PR #9133, medium shard 00, 2026-12-10)
- https://github.com/CUBRID/cubrid/actions/runs/48722628242 (PR #9062, medium shard 00, 2026-12-11)
- https://github.com/CUBRID/cubrid/actions/runs/48751348370 (PR #9099, medium shard 00, 2026-12-11)

### ANALYSIS 확인 사항

- 케이스 단위 실행에서 두 행의 순서를 바꾸는 앞선 TC가 무엇인지, 또는 디렉터리 단위 실행과 케이스 단위 실행의 데이터베이스 준비 방식이 다른지 확인한다.
- 순서 차이가 힙 위치나 조인 방식처럼 질의 의미상 허용된 차이인지 확인한다. 허용된 차이라면 엔진 결함이 아니다.
- 비슷한 사례로, cubrid-testcases `64a6e7a32`(CBRD-27761)는 힙 페이지 순서를 따르는 medium 질의 두 개에 ORDER BY를 붙였다. 같은 방식이 이 두 TC에도 맞는지 정한다.
- 같은 `_02_xtests` 디렉터리에서 ORDER BY 없이 여러 행을 조회해 같은 문제가 생길 수 있는 다른 TC가 있는지 확인한다. 이번 케이스 단위 실행 10회에서는 두 TC만 실패했다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈)
- CBRD-28828: medium `_02_xtests` 답지 3개가 새 CTP 출력과 달라 실패한 문제. 그 실패가 이번 케이스 단위 재실행을 일으켰다. 원인은 다르다.
- CBRD-27761: 힙 페이지 순서를 따르는 medium 질의에 ORDER BY를 붙인 사례
- CBRD-28607: 재실행 CI에서 앞선 TC들이 남긴 상태 때문에 다른 sql TC(`01_fetch_gate_probes.sql`)가 실패한 사례. TC와 원인은 다르지만 실행 순서에 따라 결과가 달라지는 점이 같다.
- 중복 검색 결과 joins10.sql, joins12.sql의 실패를 다루는 기존 이슈는 없다.

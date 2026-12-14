# [TC][flaky] cbrd_23990_qcache_overflow.sh: 동시 질의 후 ;info qcache와 cubrid plandump의 캐시 목록이 달라 간헐적으로 NOK가 된다

`shell/_37_elderberry/cbrd_23990_qcache_overflow/cases/cbrd_23990_qcache_overflow.sh`

**한 줄 요약**: `max_query_cache_entries=3`, `max_plan_cache_entries=3` 설정에서 4개 백그라운드 세션이 반복 질의를 마친 뒤 `;info qcache`와 `cubrid plandump`의 SQL 텍스트 목록을 비교할 때 캐시에 남은 항목이 어긋나 간헐적으로 NOK가 된다.

## Issue Triage

**이슈 수행 목적**: 동시 질의 종료 후 query cache와 plan cache 항목이 간헐적으로 불일치하는 원인이 TC 검증 조건(비동기 캐시 축출·동기화 가정)의 문제인지 엔진 캐시 관리 결함인지 확인하고 일관되게 통과하도록 수정한다.

**이슈 수행 이유**: 2026-11-30 ~ 2026-12-14 develop 대상 CI에서 실패 7회, 통과 1,646회(실패율 0.4%, 서로 다른 PR 6개)가 관측되었고, 동일 엔진·TC 커밋·빌드 모드에서 성공과 실패가 함께 발생한 strict flaky다.

**영향**: query cache나 plan cache와 무관한 PR의 `test_shell`이 간헐적으로 실패해 PR 작성자가 재실행을 반복한다. `CBRD-23990`/`CBRD-24308`에서 의도한 query cache·plan cache overflow 동작과 관련된 엔진 회귀 가능성도 함께 점검해야 한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 증상

`cbrd_23990_qcache_overflow.sh`가 `qcache_result.log`(`;info qcache`의 `query_string` 정렬 목록)와 `plandump_result.log`(`cubrid plandump`의 `sql hash text` 정렬 목록)를 비교하는 단계에서 실패한다.

```text
cbrd_23990_qcache_overflow-1 : NOK
diff qcache_result.log plandump_result.log failed
 select /*+ QUERY_CACHE */ count(*) from [dba.tmp] [a], [dba. |	 select /*+ QUERY_CACHE */ count(*) from [dba.tmp] [a], [dba.
 select /*+ QUERY_CACHE */ count(*) from [dba.tmp] [a] where  |	 select /*+ QUERY_CACHE */ count(*) from [dba.tmp] [a], [dba.
 select /*+ QUERY_CACHE */ count(*) from [dba.tmp] [a] where  |	 select /*+ QUERY_CACHE */ count(*) from [dba.tmp] [a] where 
```

`qcache_result.log`에는 `tmp` 2-way 조인 1개 + `col1 = 1/2/3` 단건 질의 중 2개가 남은 반면, `plandump_result.log`에는 조인 질의 2개 + 단건 질의 1개가 남아 3개 중 1개 항목이 서로 다르다.

### 발생 빈도 (2026-11-30 ~ 2026-12-14, develop 대상 CI)

- 7회 실패 / 1,646회 통과 (실패율 0.4%), 최근 72시간 1회 실패 / 217회 통과.
- 실패 PR 6개: #9061, #9135, #9044(2회), #8855, #8404, #8858.
- 동일 엔진·TC 커밋 혼재 묶음: 1건(PR #9044).

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/49089175841 (PR #9061, shell shard 09, 2026-12-13)
- https://github.com/CUBRID/cubrid/actions/runs/48531277750 (PR #9135, shell shard 34, 2026-12-10)
- https://github.com/CUBRID/cubrid/actions/runs/47735179755 (PR #8855, shell shard 09, 2026-12-07)

### ANALYSIS 확인 사항

- TC는 `max_query_cache_entries=3`, `max_plan_cache_entries=3`, `max_plan_cache_clones=3`으로 설정하고 4개 프로세스가 `result_cache_test.sql`(서로 다른 5종류 `/*+ query_cache */` 질의 포함)을 각 100회 실행한다.
- 4개 `execute_sql.sh`가 끝난 뒤에도 query cache와 plan cache의 LRU/victim 축출 순서가 독립적이어서 서로 다른 3개 질의가 남을 수 있는 구조인지, 아니면 `CBRD-23990`/`CBRD-24308`에서 두 캐시가 항상 같은 집합을 유지해야 하는 불변식이 깨진 것인지 확인한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈)
- CBRD-23990: plan cache overflow 처리를 위한 query cache 관리 재설계 (원본 이슈, Closed)
- CBRD-24308: plan dump cache 문제 수정 (TC 마지막 개정 이슈, Closed)
- 중복 검색 결과 `cbrd_23990_qcache_overflow.sh`의 간헐 실패를 다루는 열린 이슈는 없다.

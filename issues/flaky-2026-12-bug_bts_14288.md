# [TC][flaky] bug_bts_14288.sh: kill 1,2 직후 tranlist에 1번 트랜잭션이 ACTIVE로 남아 간헐적으로 NOK가 된다

`shell/_06_issues/_14_2h/bug_bts_14288/cases/bug_bts_14288.sh`

**한 줄 요약**: 백그라운드 CCI 프로그램 2개를 5초간 돌린 뒤 `csql -i test.sql`에서 `kill 1,2;`를 실행할 때, `2 transactions killed.`가 출력된 뒤에도 후속 `;kill` 출력에 `1(ACTIVE) DBA myhostname broker1_cub_cas_`가 남아 간헐적으로 NOK가 된다.

## Issue Triage

**이슈 수행 목적**: `kill 1,2;` 이후 첫 번째 트랜잭션이 즉시 사라지지 않고 `ACTIVE` 상태로 남아 있는 원인이 TC의 대기 없는 즉시 검증 타이밍 문제인지, 최근 엔진의 롤백/트랜잭션 종료 지연인지 확인한다.

**이슈 수행 이유**: 2026-11-30 ~ 2026-12-14 develop 대상 CI에서 실패 7회, 통과 1,650회(실패율 0.4%, PR 5개 + develop 직접 실행 2회)가 관측되었고, 동일 커밋 혼재가 확인된 strict flaky다. 특히 최근 14일 실패 7회가 모두 2026-12-10 ~ 12-14에 집중되었다.

**영향**: 무관한 PR 및 develop 직접 실행의 `test_shell`이 간헐적으로 실패해 재실행 비용이 든다. 만약 2026-12-10 전후 머지된 엔진 변경으로 `killtran`/롤백 반영 시점이 늦어진 것이라면 관련 회귀 여부도 점검해야 한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 증상

`bug_bts_14288.sh`는 `test.c`(1천만 행 `INSERT` 등을 autocommit off로 실행)를 백그라운드 2개로 띄워 `sleep 5` 뒤 `csql -u dba --sysadm 14288 -i test.sql`을 실행한다. `test.sql`은 `;kill`, `kill 1,2;`, `;kill`, `kill 2;`, `;kill`을 연속 실행하며, 실패 시 `kill 1,2;`가 `2 transactions killed.`를 출력한 뒤에도 1번 트랜잭션이 `ACTIVE`로 두 번 더 출력된다.

```text
bug_bts_14288-1 : NOK
diff bug_bts_14288.output bug_bts_14288.answer failed
Tran index User Host						Tran index User Host
1(ACTIVE) DBA myhostname broker1_cub_cas_			1(ACTIVE) DBA myhostname broker1_cub_cas_
2(ACTIVE) DBA myhostname broker1_cub_cas_			2(ACTIVE) DBA myhostname broker1_cub_cas_
3(ACTIVE) DBA myhostname csql					3(ACTIVE) DBA myhostname csql
2 transactions killed. sec)					2 transactions killed. sec)
Tran index User Host						Tran index User Host
1(ACTIVE) DBA myhostname broker1_cub_cas_		      <
3(ACTIVE) DBA myhostname csql					3(ACTIVE) DBA myhostname csql
0 transaction killed. sec)					0 transaction killed. sec)
Tran index User Host						Tran index User Host
1(ACTIVE) DBA myhostname broker1_cub_cas_		      <
3(ACTIVE) DBA myhostname csql					3(ACTIVE) DBA myhostname csql
```

실패 표본 3건(run 49190443020, 49089175841, 48813987078) 모두 diff가 완전히 같다.

### 발생 빈도 (2026-11-30 ~ 2026-12-14, develop 대상 CI)

- 7회 실패 / 1,650회 통과 (실패율 0.4%), 최근 72시간 3회 실패.
- 실패 실행 7회 모두 2026-12-10 이후 발생(이전 2026-10-23 ~ 12-09 기간에는 실패 0회):
  - PR 5개: #9002(`fb52253e76`), #9061(`47bae9e4c9`), #9103(`01722a217c`), #8845(`86cd64b46c`), #8323(`b7fb68d7ad`)
  - develop 직접 실행 2회: `70247386d5`(run 48813987078), `84b3d7c497`(run 48580350764)

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/49190443020 (PR #9002, shell shard 42, 2026-12-14)
- https://github.com/CUBRID/cubrid/actions/runs/49089175841 (PR #9061, shell shard 14, 2026-12-13)
- https://github.com/CUBRID/cubrid/actions/runs/48813987078 (develop `70247386d5`, shell shard 35, 2026-12-12)

### ANALYSIS 확인 사항

- `test.c`는 `insert into t select rownum from db_root connect by level<=10000000`을 실행한다. `sleep 5` 동안 1번 트랜잭션이 대량 `INSERT`를 진행하다가 `kill 1,2;`로 인터럽트된 뒤, 같은 `csql` 세션의 다음 줄 `;kill` 시점까지 롤백이 끝나지 않아 `1(ACTIVE)`로 보이는 것인지 확인한다.
- 만약 정상적인 롤백 시간 때문이라면 `kill 1,2;` 직후 바로 `;kill`로 빈 목록을 기대하는 TC가 비결정적이다. 반대로 2026-12-10 이전에는 실패가 없었다가 이후 7회 연속 발생한 점에 대해 트랜잭션 kill/롤백 경로 변화(예: interrupt 체크 빈도, 롤백 속도, `tranlist` 표시 상태)가 있었는지도 함께 확인한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈)
- 중복 검색 결과 `bug_bts_14288.sh`의 간헐 실패를 다루는 기존 이슈는 없다.

# [TC][flaky] with_dml_2.sh: loaddb가 동시 DML보다 먼저 끝나면 기대한 트랜잭션 중단이 일어나지 않아 실패한다

`shell/_35_cherry/issue_21654_server_side_loaddb/with_dml_2/cases/with_dml_2.sh`

**한 줄 요약**: develop CI에서 `with_dml_2.sh`가 같은 엔진·같은 TC 커밋에서 통과와 실패를 오가는데, 실패한 두 실행은 이 TC의 실행 중 가장 빠른 두 건(약 22초)이고 둘 다 scenario 2의 `delete`가 중단되지 않고 성공했으므로, loaddb 진행 중에 DML을 보낸다는 가정이 실행 속도에 따라 깨지는 TC를 안정화할 이슈다.

## Issue Triage

**이슈 수행 목적**: `with_dml_2.sh`가 실행 속도와 관계없이 서버측 loaddb가 진행 중일 때 DML을 보내고, 같은 엔진·같은 TC 커밋에서 일관된 결과를 내게 한다.

**이슈 수행 이유**: 2026-12-03 ~ 2026-12-16 develop 대상 CI에서 실패 2회 / 통과 1,425회(PR 2개)다. PR #9210의 같은 엔진 `dba025e00e`·같은 TC 커밋 `872e2eaa98`에서 실패(run 49430176254, 22.2초)와 통과(run 49456564331, 24.0초)가 함께 나온 strict flaky 묶음이 1건 있다. 2026-11-20 이후 기록된 2,254회 실행 중 실패는 이 2회뿐이며, 둘 다 2026-12-15 이후다.

**영향**: PR 작성자와 리뷰어가 엔진 변경과 무관한 `test_shell` 실패를 확인하고 재실행해야 한다. 최근 이 TC의 실행 시간이 짧아지고 있어 실패가 늘어날 수 있다. 엔진 결함을 가리키는 근거는 아직 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### TC가 확인하는 내용

`cubrid loaddb -C`(서버측 loaddb)로 1,000,000행을 적재하는 동안 다른 csql 세션에서 `delete`, `select count(*)`, `update`, `insert`를 보내고 결과를 answer와 비교한다. scenario 2는 `-i tdb_indexes`로 인덱스까지 적재하며, answer는 첫 `delete from foo where id=1`이 시스템에 의해 중단되고 `count(*)`가 1,000,000인 결과를 기대한다. DML은 `wait_loaddb_start`가 2초 간격으로 `ps`에서 loaddb 프로세스를 찾은 직후에 보낸다.

### 증상

두 실패 모두 scenario 1(`with_dml_2-1`~`4`)은 통과하고 scenario 2의 두 판정(`with_dml_2-5`, `-6`)이 같은 diff로 실패했다(아래는 공백을 줄인 발췌). 첫 `delete`가 중단되지 않고 성공했으므로 loaddb가 적재를 마친 뒤 DML이 실행된 것으로 보인다.

```text
with_dml_2-5 : NOK
diff data3.answer data3.log failed
                                                              | 1 row affected. ( sec)
In the command from line ?,                                   <
ERROR: Your transaction (index , DBA@) has been unilaterally  <
              count(*)                                          count(*)
======================                                      ======================
               1000000                                      |          999999
with_dml_2-6 : NOK
diff data4.answer data4.log failed
               1000001                                      |         1000000
            1  'abc1'                                       <
```

| run | PR | shard | 완료(UTC) | 엔진 | TC 실행 시간 |
|---|---|---|---|---|---|
| 49430176254 | #9210 | 49 | 2026-12-15 01:15 | `dba025e00e` | 22.2초 |
| 49795178461 | #9283 | 20 | 2026-12-16 13:12 | `6c3041fd38` | 22.6초 |

통과한 2,252회의 실행 시간은 23.5~42.4초(중앙값 30.0초)이고, 실패한 두 실행이 기록 중 가장 짧다. 하루 단위 통과 실행 시간 중앙값은 2026-12-09 ~ 12-14에 29~31초였고 2026-12-15에 26.2초, 12-16에 27.1초로 줄었다.

### 발생 빈도 (2026-12-03 ~ 2026-12-16, develop 대상 CI)

- 실패 2회 / 통과 1,425회(실패율 약 0.14%), PR 2개, strict flaky 묶음 1건
- TC 파일은 2023-05-12(`dc5087b1fa`) 이후 바뀌지 않았다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/49430176254 (PR #9210, shard 49, 2026-12-15)
- https://github.com/CUBRID/cubrid/actions/runs/49795178461 (PR #9283, shard 20, 2026-12-16)

### ANALYSIS 확인 사항

1. 실패한 실행에서 scenario 2의 loaddb가 첫 `delete` 전에 이미 끝났는지 `load2.log`의 완료 시각과 csql 실행 시각으로 확인한다.
2. 기대 결과(첫 `delete` 중단)가 어떤 엔진 동작에 기대는지 확인한다. 잠금 대기 시간 초과나 교착 상태 해소로 중단되는 것이라면 적재 중임을 보장하는 대기 조건(적재 데이터 양 증가, 더 큰 입력 등)으로 TC를 고친다.
3. 2026-12-15부터 통과 실행 시간도 줄어든 원인이 서버측 loaddb 성능을 바꾼 엔진 변경인지 확인한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈)
- 중복 검색에서 이 TC의 loaddb·DML 경합 실패를 다루는 이슈는 찾지 못했다.

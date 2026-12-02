# [TC][flaky] bug_bts_5492.sh: CAS가 1개인 브로커에서 실행 중 CAS가 재시작된 뒤 요청이 시간 초과되고 60초 동안 CAS가 다시 뜨지 않는다

`shell/_06_issues/_11_1h/bug_bts_5492/cases/bug_bts_5492.sh`

**한 줄 요약**: develop CI의 bug_bts_5492 TC가 TC 변경 없이 약 1.2% 확률로 실패하며, 실패할 때마다 CAS를 하나만 쓰는 브로커에서 CAS가 재시작된 뒤 JDBC 요청이 시간 초과되고 60초 동안 브로커에 CAS가 없으므로, 그 원인을 확인할 이슈다.

## Issue Triage

**이슈 수행 목적**: 메모리 한도(`APPL_SERVER_MAX_SIZE`)로 CAS를 재시작하는 브로커가 재시작 뒤에도 요청을 처리하고 CAS를 다시 띄우는지 확인하고, bug_bts_5492가 같은 엔진·같은 TC에서 안정적으로 통과하게 한다.

**이슈 수행 이유**: TC 파일이 바뀌지 않은 14일 동안 814회 통과, 10회 실패했다. 실패는 PR 9개와 PR이 없는 실행 1회에 흩어져 있고, 같은 엔진 커밋·같은 TC 커밋에서 통과와 실패가 함께 나온 묶음이 4개다. 실패한 10회는 모두 같은 형태다.

**영향**: 무관한 PR의 CI가 이 TC로 실패해 작성자가 재실행이나 조사를 해야 한다. 브로커가 CAS를 재시작한 뒤 CAS가 오래 없는 상태가 실제로 생긴다면, 그동안 그 브로커로 들어오는 요청이 처리되지 않을 수 있다. 이 가능성은 아직 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC가 확인하는 내용

2단계에서 `MIN_NUM_APPL_SERVER=1`, `MAX_NUM_APPL_SERVER=1`, `APPL_SERVER_MAX_SIZE=1`로 브로커를 다시 시작하고 CAS pid(pid1)를 기록한다. 이어서 100 MB 바인드를 하는 `SessionTest.java`를 실행하고, 60초 안에 새 pid의 `broker1_cub_cas`가 정확히 하나 있는지 확인한다. 브로커가 CAS 메모리 크기를 RSS+SWAP으로 판단하게 바뀐 뒤(CBRD-26528) 재시작이 일어나도록 한도를 1 MB로 두었다.

### 증상

실패한 10회 모두 다음 순서를 보인다.

1. JDBC가 pid1이 아닌 CAS(실행 중에 이미 한 번 재시작된 CAS)로부터 `Request timed out`을 받는다. 2회는 이어서 `CAS INFO-localhost:13091,0,0` 시간 초과와 `NullPointerException`도 받는다.
2. `result2.log`가 중간에서 끝난다.
3. 실행이 끝난 뒤 60초 동안 `broker1_cub_cas` 프로세스가 하나도 없다.

```
cubrid.jdbc.driver.CUBRIDException: Request timed out[CAS INFO-localhost:13091,1,19962],[SESSION-6],[URL-jdbc:cubrid:localhost:13091:foo:dba:********:?charset=UTF-8].
bug_bts_5492-2 : NOK no single broker1 CAS within 60 s after the run, got pid2=[]
bug_bts_5492-3 : NOK
diff result2.answer result2.log failed
[DUMM] C1							[DUMM] C1
[L_ID] C1 - 4						      <
[L_ID] C1 - 4						      <
```

(위 예시의 pid1은 19920이다.)

### 발생 빈도 (2026-11-18 ~ 2026-12-02, develop 대상 CI)

- 실패 11회(실행 10개) / PR 9개 + PR 없는 실행 1회, 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음 4개
- TC 파일(blob `fa4bee9add`)은 기간 내내 같다: 814 PASS, 10 FAIL

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/46773653171 (PR 8856, shard 23, 2026-12-02)
- https://github.com/CUBRID/cubrid/actions/runs/45987968680 (PR 8750, shard 40, 2026-11-27, NPE 포함)
- https://github.com/CUBRID/cubrid/actions/runs/45425237401 (PR 없음, shard 45, 2026-11-24)

### ANALYSIS 확인 사항

- 시간 초과가 날 때 새 CAS는 어떤 상태인가(기동 중, 서버 연결 대기, 다시 재시작 중)? 브로커 로그와 CAS SQL 로그에서 재시작 시점과 사유를 확인해야 한다.
- 실행이 끝난 뒤 60초 동안 CAS가 없는 이유는 무엇인가? 브로커가 CAS를 다시 띄우지 못한 것인지, 재시작을 반복하는 중인지 확인해야 한다.
- 한도가 1 MB이면 새 CAS가 기동 직후 바로 한도를 넘는다. 이 상황에서 재시작이 반복되는 것이 의도한 동작인가, 아니면 TC가 기대하는 "재시작 한 번 뒤 새 CAS 하나"와 맞지 않는 설정인가?

### 관련 이슈

- CBRD-26528 (Tested): CAS 재시작 판단 기준을 가상 메모리에서 RSS+SWAP으로 바꾼 이슈. 이 TC의 `APPL_SERVER_MAX_SIZE=1` 설정의 배경이다.

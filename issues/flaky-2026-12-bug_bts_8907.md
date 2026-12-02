# [TC][flaky] bug_bts_8907.sh: 서버 재시작 뒤 10초 동안 CCI 클라이언트가 -224만 받고 다시 prepare하지 못한다

`shell/_06_issues/_12_2h/bug_bts_8907/cases/bug_bts_8907.sh`

**한 줄 요약**: develop CI의 bug_bts_8907 TC가 TC 변경 없이 약 1.5% 확률로 실패하는데, 실패할 때마다 서버 재시작 뒤 CCI 연결이 -224(`ER_OBJ_NO_CONNECT`)만 받고 재연결하지 못하므로, 재연결 지연이 엔진 문제인지 TC의 대기 시간 문제인지 확인할 이슈다.

## Issue Triage

**이슈 수행 목적**: 서버가 재시작된 뒤 CAS를 통한 CCI 연결이 정해진 시간 안에 다시 쓸 수 있게 되는지 확인하고, bug_bts_8907이 같은 엔진·같은 TC에서 안정적으로 통과하게 한다.

**이슈 수행 이유**: TC 파일이 바뀌지 않은 14일 동안 816회 통과, 12회 실패했다. 실패는 PR 9개와 PR이 없는 실행 1회에 흩어져 있고, 같은 엔진 커밋·같은 TC 커밋에서 통과와 실패가 함께 나온 묶음이 6개다. 실패한 실행 11개는 모두 재시작 뒤 prepare가 한 번도 성공하지 않았다.

**영향**: 무관한 PR의 CI가 이 TC로 실패해 작성자가 재실행이나 조사를 해야 한다. 재시작 뒤 CAS가 서버에 다시 붙는 데 걸리는 시간이 실제로 길어진 것이라면 애플리케이션의 재연결 지연으로 이어질 수 있지만, 이 가능성은 아직 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC가 확인하는 내용

CCI 클라이언트(`test.c`)가 1초마다 `insert into t1 values(1)`을 prepare한다. 스크립트는 10초 뒤 서버를 멈추고, 3초 뒤 서버와 브로커를 시작하고, 다시 10초 기다린 뒤 클라이언트를 종료한다. 결과 파일에 `cci_prepare fail: -677`(`ER_BO_CONNECT_FAILED`) 뒤에 prepare 성공이 한 번 이상 있으면 통과한다.

### 증상

실패한 실행에서는 서버가 정상적으로 다시 시작되지만(`cubrid server start: success`), 클라이언트는 남은 10초 동안 한 번도 prepare하지 못한다.

- 11회 중 10회: `cci_prepare fail: -224`(`ER_OBJ_NO_CONNECT`, "A database has not been restarted.")만 16번 나오고 -677은 나오지 않는다.
- 1회(PR 8803): `cci_prepare fail: -4`(`ER_INTERRUPTED`)만 17번 나온다.

```
+ cubrid server stop bug8907      ++ cubrid server stop: success
+ cubrid server start bug8907     ++ cubrid server start: success
+ num1=0
--------fail:-----
cci_prepare fail: -224
bug_bts_8907-2 : NOK
```

### 발생 빈도 (2026-11-18 ~ 2026-12-02, develop 대상 CI)

- 실패 12회 / PR 9개 + PR 없는 실행 1회, 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음 6개
- TC 파일(blob `6163ca090a`)은 기간 내내 같다: 816 PASS, 12 FAIL

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/46449898820 (PR 없음, shard 12, 2026-11-30)
- https://github.com/CUBRID/cubrid/actions/runs/46354158985 (PR 8739, shard 34, 2026-11-30)
- https://github.com/CUBRID/cubrid/actions/runs/46616973773 (PR 8803, shard 37, 2026-12-01, -4 변형)

### ANALYSIS 확인 사항

- 통과하는 실행에서는 -677 뒤 몇 초 만에 prepare가 성공하는가? 실패 실행에서 -677 없이 -224만 나오는 이유는 무엇인가(서버 중단을 CAS가 감지하는 시점의 차이인지)?
- -224를 받은 CAS가 서버에 다시 연결하지 않는 상태가 10초를 넘어 계속되는가, 아니면 TC의 10초 대기가 부족한 것뿐인가?
- -4(`ER_INTERRUPTED`) 실행은 같은 원인인가, 다른 원인인가?
- 엔진 결함이 아니라면, TC가 고정 sleep 대신 재연결 성공을 기다리게 바꿀 수 있는가?

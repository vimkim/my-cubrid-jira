# [TC][flaky] cbrd_23768.sh: PID 부분 문자열 grep이 다른 프로세스와 맞아 Test 1.2가 잠금 경합으로 오판한다

`shell/_39_fig_cake/cbrd_23768/cases/cbrd_23768.sh`

**한 줄 요약**: develop CI의 cbrd_23768 TC가 드물게 실패하며, 실패한 실행에서 Test 1.2가 "세션 2 프로세스가 남아 있다"고 보고했지만 보고된 PID는 세션 2의 어느 프로세스도 아니므로, TC의 프로세스 판정을 바로잡을 이슈다.

## Issue Triage

**이슈 수행 목적**: cbrd_23768이 같은 엔진, 같은 TC에서 안정적으로 통과하게 하고, Test 1.2가 실제 잠금 경합만 NOK로 판정하게 한다.

**이슈 수행 이유**: 최근 14일 동안 2회 실패했다(통과 810회). 실패는 PR 8817과 PR이 없는 develop 실행 1회(run 46449949638)에서 났고, PR 8817은 같은 엔진·TC 커밋의 재실행에서 통과했다. 2026-10-16에도 PR 8147에서 1회 실패했다. develop 실행의 추적 로그는 판정이 다른 프로세스를 세었음을 보여준다.

**영향**: 무관한 PR의 CI와 develop 실행이 드물게 실패한다. 이 TC는 불필요한 행 X 잠금(CBRD-23768)을 지키는 회귀 TC이므로, 거짓 NOK는 잠금 회귀로 오해될 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC가 확인하는 내용

Test 1에서 세션 1이 `for update` 조회 뒤 `sleep(30)`으로 잠금을 쥔다. 세션 2의 csql 3개가 겹치지 않는 행을 `for update`로 조회한다. 1초 뒤 세션 2 프로세스 3개가 모두 끝났으면 통과다(Test 1.2). 판정 함수는 다음과 같다.

```bash
active_pid_count=$(ps -ef | grep -v grep | grep -c -E "$pids")
```

PID 숫자가 `ps -ef` 줄의 어느 위치에 있든(다른 프로세스의 PPID, 인자 등) 맞으면 센다.

### 증상

run 46449949638(develop `0e1c852d54`)의 추적 로그:

```
+ t2_pid1=60766
+ t2_pid2=60767
+ t2_pid3=60768
+++ grep -c -E '60766|60767|60768'
++ active_pid_count=1
+++ grep -E '60766|60767|60768'
++ active_proc_list=259
cbrd_23768-2 : NOK Test 1.2 - Found active processes, lock contention occurred from the query in session 2. Active process(es): 259
```

맞은 줄은 PID 259의 줄이다. 세션 2의 PID(60766~60768)가 아니므로, 세션 2가 잠금을 기다린 것이 아니라 다른 프로세스 줄이 부분 문자열로 맞은 것이다. PID 259 줄의 어느 부분이 맞았는지는 로그에 남지 않았다.

### 발생 빈도 (2026-11-18 ~ 2026-12-02, develop 대상 CI)

- 실패 2회 / PR 1개 + PR 없는 develop 실행 1회, 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음 1개
- 그 밖에 2026-10-16 PR 8147에서 1회(보관 결과 없음)

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/46449949638 (PR 없음, shard 08, 2026-11-30)
- https://github.com/CUBRID/cubrid/actions/runs/46371016100 (PR 8817, shard 22, 2026-11-30)

### ANALYSIS 확인 사항

- PR 8817 실패(run 46371016100)도 같은 거짓 양성인가? 보관된 결과 파일에는 재실행(통과) 결과만 남아 있다.
- TC 수정 방향: PID 열을 정확히 비교하거나(`ps -o pid= -p`) `kill -0`으로 판정한다. 같은 방식의 판정이 이 TC의 Test 2~4와 다른 TC에도 있는지 확인한다.

### 관련 이슈

- CBRD-23768: 이 TC가 지키는 원 이슈(실행 계획에 따라 불필요한 행 X 잠금이 걸리는 문제).

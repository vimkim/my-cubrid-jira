# [TC][flaky] code_coverage/2.sh: 고정 sleep 뒤 두 번째 세션 csql이 아직 남아 있어 잠금 시나리오 하나가 Failed가 된다

`shell/_24_apricot/_06_key_locking/code_coverage/2/cases/2.sh`

**한 줄 요약**: develop CI의 key locking code_coverage/2 TC가 간헐적으로 실패하며, 실패할 때마다 17개 잠금 시나리오 중 하나(매번 다른 시나리오)에서 고정 시간 sleep 뒤에도 두 번째 세션의 csql이 끝나지 않은 것으로 판정되므로, 그 원인을 확인할 이슈다.

## Issue Triage

**이슈 수행 목적**: code_coverage/2가 같은 엔진, 같은 TC에서 안정적으로 통과하게 하고, 두 번째 세션이 실제로 잠금 대기에 걸린 것인지 TC 판정의 문제인지 가린다.

**이슈 수행 이유**: 최근 14일 동안 PR 4개에서 4회 실패했다(통과 816회). 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음이 1개이고, PR이 없는 develop 실행(run 44335161177)에서도 실패했다. 실패한 시나리오 번호가 매번 다르다(1, 3, 5, 12, 16, 17).

**영향**: 무관한 PR의 CI와 develop 실행이 이 TC로 실패해 재실행이나 조사가 필요하다. 두 번째 세션이 실제로 불필요한 잠금 대기에 걸린 것이라면 key locking 결함일 수 있으나, 실패 시나리오가 매번 달라 아직 판단할 수 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC가 확인하는 내용

`insert_execution_mode=31`로 서버를 띄운 뒤 `code_coverage2.sh`가 시나리오 17개를 실행한다. 시나리오마다 세션 1과 세션 2의 csql을 백그라운드로 띄운다. 고정 시간(시나리오에 따라 4~10초)을 sleep한 뒤 `get_process_status`로 세션 2 프로세스가 끝났는지 본다. 남아 있으면 `Code Coverage Locking Test N Failed, 1`을 출력하고, 정답 파일 `i1.a`와 다르므로 NOK다.

`get_process_status`는 `ps -u $USER x | grep -v grep | grep $1 | wc -l`로 판정한다. 즉 PID 숫자가 줄의 어느 위치에 있든 맞으면 프로세스가 남은 것으로 본다.

### 증상

```
2-1 : NOK
diff i1.r i1.a failed
Code Coverage Locking Test 12 Failed, 1			      |	Code Coverage Locking Test 12 Succeeded
```

| run | PR | 실패 시나리오 |
|---|---|---|
| 44213125505 | 8518 | 1 |
| 44335161177 | 없음(develop) | 16 |
| 45344705875 | 8609 | 5 |
| 45552536635 | 8706 | 17 |
| 45796960988 | 8730 | 3 |
| 45959035078 | 8782 | 12 |

### 발생 빈도 (2026-11-18 ~ 2026-12-02, develop 대상 CI)

- 실패 4회 / PR 4개, 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음 1개(표는 보관된 11월 18일 실패까지 포함)

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/45959035078 (PR 8782, shard 11, 2026-11-27)
- https://github.com/CUBRID/cubrid/actions/runs/45796960988 (PR 8730, shard 09, 2026-11-26)
- https://github.com/CUBRID/cubrid/actions/runs/44335161177 (PR 없음, shard 07, 2026-11-18)

### ANALYSIS 확인 사항

- 실패 시 세션 2는 실제로 잠금을 기다리고 있었는가, 단지 고정 sleep 안에 끝나지 못했는가(느린 러너)? TC가 시나리오별 `NULL` 출력과 `ps` 결과를 남기지 않아 CI 결과만으로는 알 수 없다.
- `grep $PID`가 PID가 아닌 다른 열이나 다른 프로세스의 인자와 맞아 거짓 양성이 나는 경우는 없는가?
- TC 쪽 해결 후보: 고정 sleep 대신 시간 제한이 있는 대기, `kill -0 $PID`로 판정, 실패 시 잠금 상태(`cubrid lockdb`) 출력.

# [TC][flaky] cbrd_21737.sh: statdump를 종료한 직후 확인한 stat.log가 비어 있다

`shell/_06_issues/_18_2h/cbrd_21737/cases/cbrd_21737.sh`

**한 줄 요약**: develop CI의 cbrd_21737 TC가 간헐적으로 실패하며, 실패할 때마다 `cubrid statdump | grep checkpoint > stat.log`를 종료한 직후 확인한 `stat.log`가 비어 있으므로, TC의 확인 시점 문제를 바로잡을 이슈다.

## Issue Triage

**이슈 수행 목적**: cbrd_21737이 같은 엔진, 같은 TC에서 안정적으로 통과하게 한다.

**이슈 수행 이유**: 최근 14일 집계로는 PR 1개(8632)만 실패한 것으로 보이지만(실패 4회, 통과 805회), 보관된 이력 전체에서 실패 8회는 PR 5개(8318, 8347, 8565, 8198, 8632)와 PR이 없는 develop 실행 3회에 흩어져 있다. 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음도 있다. 따라서 특정 PR이 원인이 아니다. 실패는 모두 같은 검사에서 난다.

**영향**: 무관한 PR의 CI와 develop 실행이 이 TC로 실패해 재실행이나 조사가 필요하다. 검사 대상인 checkpoint 동작(검사 2, 4)은 실패한 실행에서도 통과했다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC가 확인하는 내용

`checkpoint_interval=max`, `checkpoint_every_size=max`로 서버를 띄운다. `cubrid statdump $db -i 1 | grep checkpoint > stat.log &`를 백그라운드로 실행하면서 JDBC 삽입(`java Insert`)을 수행한다. 삽입이 끝나면 `xkill -f statdump`로 statdump를 종료하고 곧바로 다음을 확인한다.

- 검사 2: 서버 로그에 Checkpoint가 없다.
- 검사 3: `stat.log`가 비어 있지 않다.
- 검사 4: `stat.log`의 checkpoint 횟수가 모두 0이다.

### 증상

```
cbrd_21737-1 : OK
cbrd_21737-2 : OK
cbrd_21737-3 : NOK stat.log is empty
cbrd_21737-4 : OK
```

### 원인 후보 (스크립트 읽기, 미검증)

`grep`의 출력이 파일로 갈 때는 블록 단위로 버퍼링된다. 그래서 몇 줄 안 되는 결과는 `grep`이 끝날 때 파일에 쓰인다. TC는 statdump를 종료한 직후, 즉 `grep`이 입력 끝을 읽고 종료하기 전에 `stat.log`를 확인할 수 있다. 삽입이 statdump의 첫 출력(1초 간격)보다 먼저 끝나는 경우에도 파일이 빈다. 실패한 실행에서도 검사 1, 2, 4는 통과했다는 점이 이 가설과 맞는다.

### 발생 빈도

- 2026-11-18 ~ 2026-12-02: 실패 4회(실행 3개), 집계상 PR 1개, 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음 1개
- 2026-10-30 이후 보관 이력: 실패 8회, PR 5개 + PR 없는 develop 실행 3회

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/46679770629 (PR 없음, shard 29, 2026-12-01)
- https://github.com/CUBRID/cubrid/actions/runs/46358400165 (PR 8632, shard 47, 2026-11-30)
- https://github.com/CUBRID/cubrid/actions/runs/45644859497 (PR 없음, shard 43, 2026-11-25)

### ANALYSIS 확인 사항

- 위 원인 후보가 맞는가? statdump 종료 뒤 `wait`로 파이프라인 종료를 기다리면(또는 `grep --line-buffered`를 쓰면) 실패가 사라지는지 확인한다.

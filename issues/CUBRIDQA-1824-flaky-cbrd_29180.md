# [TC][flaky] cbrd_29180.sh: 강제 종료한 서버가 csql -S 시작 전에 잠금을 놓으면 경로를 검증하지 못했다며 실패한다

`shell/_06_issues/_26_2h/cbrd_29180/cases/cbrd_29180.sh`

**한 줄 요약**: CBRD-29180 회귀 TC인 `cbrd_29180.sh`는 강제 종료한 `cub_server`가 볼륨 잠금을 쥔 채 `csql -S`가 시작되는 순간이 한 번도 없으면 제품이 정상이어도 NOK를 내므로, 재현 여부에 따라 결과가 갈리는 판정을 안정화할 이슈다.

## Issue Triage

**이슈 수행 목적**: `cbrd_29180.sh`가 재현 조건에 닿지 못한 실행을 제품 결함으로 판정하지 않게 하거나, 재현 조건에 확실히 닿게 한다.

**이슈 수행 이유**: TC가 2026-12-22 13:05 UTC에 develop에 들어간 뒤 실행 2개가 실패하고 17개가 통과했다. 머지 전 PR #9392에서도 엔진 `aa82069f5e`가 같은 이유로 한 번 실패하고 두 번 통과했다. 실패한 3개 모두 "bug path not reached" 판정 하나만 NOK다.

**영향**: 새로 들어온 TC라 앞으로 모든 PR의 `test_shell`에서 실행된다. 지금 비율이면 관계없는 PR의 작성자가 실패를 확인하고 재실행하는 일이 반복된다. 재시작·마운트·복구·checkdb 검사는 모두 통과했으므로 CBRD-29180의 재발을 보여 주는 근거는 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### 증상

```text
standalone: the killed cub_server still held the lock after csql -S started in 0 of 3 rounds
concurrent: the killed cub_server still held the lock after both csql -S started in 0 of 2 rounds
cbrd_29180-7 : NOK bug path not reached: the killed cub_server never held the lock of db29180/db29180_lgat after csql -S started, in 3 standalone and 2 concurrent rounds
```

| 실행 | standalone 3회 | concurrent 2회 | 비고 |
|---|---|---|---|
| 51017183862 (PR #9392) | 2 | 0 | 머지 전 TC. concurrent만 따로 판정해 NOK |
| 51071085534 (PR #9419) | 0 | 0 | 머지된 TC |
| 51166668103 (PR #9120) | 0 | 0 | 머지된 TC |

숫자는 강제 종료한 서버가 아직 잠금을 쥐고 있던 회차 수다.

### 원인

- TC는 부하를 주는 중에 `cub_server`를 `kill -9`로 끄고 바로 `csql -S`를 시작한 뒤, `/proc/locks`에서 종료된 서버의 잠금이 남아 있는지 한 번 확인한다.
- 종료된 서버가 그 전에 정리를 마치면 회차가 재현 조건에 닿지 못한다. 5회 모두 그러면 NOK다.
- TC 주석에도 이 횟수가 장비에 따라 달라진다고 적혀 있다. 머지 전에 concurrent만 보던 판정을 standalone과 합친 판정으로 완화했지만, 그 뒤에도 두 번 실패했다.

### 발생 빈도 (2026-12-22, develop 대상 CI)

- 머지된 TC: 실패 2회 / 통과 17회
- 머지 전 PR #9392: 실패 1회 / 통과 2회

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/51166668103 (PR #9120, shard 36, 2026-12-22)
- https://github.com/CUBRID/cubrid/actions/runs/51071085534 (PR #9419, shard 37, 2026-12-22)
- https://github.com/CUBRID/cubrid/actions/runs/51017183862 (PR #9392, shard 00, 2026-12-22)

### ANALYSIS 확인 사항

1. 재현 조건에 닿지 못한 실행을 NOK로 둘지, 출력만 남기고 판정에서 뺄지 정한다.
2. NOK로 둔다면 고정된 회차 대신 조건에 닿을 때까지(상한 시간 안에서) 반복할 수 있는지 검토한다.
3. 종료된 서버가 잠금을 더 오래 쥐게 하는 방법(예: 버퍼 크기나 부하 조정)이 CI 장비에서도 효과가 있는지 확인한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (`Relates` 연결)
- CBRD-29180: 이 TC가 검증하는 원래 결함(Resolved). 이번 실패는 이 결함의 재발이 아니다.
- CUBRIDQA-1808: 재현 조건에 닿지 못하면 NOK를 내는 같은 유형의 TC(`cbrd_28171.sh`)
- 중복 검색(`CBRD`, `CUBRIDQA`)에서 이 TC의 간헐 실패를 다루는 이슈는 찾지 못했다.

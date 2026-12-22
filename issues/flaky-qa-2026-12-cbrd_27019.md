# [TC][flaky] cbrd_27019.sh: 값 추출이 빨리 끝나면 그동안 완료된 ALTER가 3회에 그쳐 하한 4회에 못 미쳐 실패한다

`shell/_06_issues/_26_2h/cbrd_27019/cases/cbrd_27019.sh`

**한 줄 요약**: `cbrd_27019.sh`의 시나리오 2는 세션들이 serial 값을 뽑는 동안 `ALTER SERIAL`이 4회 이상 끝나야 통과하는데, 이 횟수가 실행 속도에 따라 달라져 serial 동작이 정상이어도 간헐적으로 실패하므로, 판정 기준을 고칠 이슈다.

## Issue Triage

**이슈 수행 목적**: `cbrd_27019.sh`가 실행 속도와 관계없이 serial 값의 중복·누락과 오류만 결함으로 판정하게 한다.

**이슈 수행 이유**: 2026-12-08 ~ 2026-12-22 develop 대상 CI에서 실행 2개가 실패하고 1,360개가 통과했다. 두 실패 모두 시나리오 2(`s_desc`)에서 ALTER가 3회만 끝나 하한보다 1회 모자랐다. PR #9344의 엔진 `c6cfe50677`은 run 50617488661에서 실패하고 run 50696859959에서 통과했다.

**영향**: PR 작성자와 리뷰어가 엔진 변경과 무관한 `test_shell` 실패를 확인하고 재실행해야 한다. 시나리오 2의 나머지 검사(동시 추출, 오류 없음, 2,960,000개 값의 중복·누락 없음)는 모두 통과했으므로 serial 값의 결함을 보여 주는 근거는 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### 증상

```text
cbrd_27019-1 : OK  1. s_asc: 27 ALTERs returned while sessions drew
cbrd_27019-7 : NOK 2. s_desc: only 3 ALTERs returned while sessions drew, expected at least 4
cbrd_27019-13 : OK  3. s_cyc: 46 ALTERs returned while sessions drew
cbrd_27019-19 : OK  4. s_noc: 15 ALTERs returned while sessions drew
```

| 실행 | s_asc | s_desc | s_cyc | s_noc |
|---|---|---|---|---|
| 50617488661 (PR #9344) | 23 | **3** | 38 | 19 |
| 50936959340 (PR #9377) | 27 | **3** | 46 | 15 |

### 원인

- TC는 16개 세션이 값을 뽑는 동안 50ms 간격으로 ALTER를 반복하고, 세션이 남아 있을 때 끝난 ALTER를 센다. 하한 4는 두 가지 캐시 설정을 두 번씩 거치기 위한 값이다.
- `s_desc`는 `CACHE 1000`과 `CACHE 501`을 번갈아 쓴다. `CACHE 20` 이하를 쓰는 다른 시나리오보다 블록을 새로 잡는 일이 적어 추출이 빨리 끝나고, 그만큼 ALTER를 실행할 시간이 짧은 것으로 보인다.
- TC 주석에도 이 횟수가 장비 속도에 따라 달라진다고 적혀 있다.

실패한 두 실행의 TC 전체 시간은 53.3초와 57.6초로 통과 실행의 중앙값 70.0초보다 짧다. ALTER 한 번에 걸린 시간은 로그에 남지 않아, ALTER가 오래 기다린 경우인지는 확인하지 못했다.

### 발생 빈도 (2026-12-08 ~ 2026-12-22, develop 대상 CI)

- 실패 2회 / 통과 1,360회(실패율 약 0.15%), PR 2개

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/50936959340 (PR #9377, shard 25, 2026-12-22)
- https://github.com/CUBRID/cubrid/actions/runs/50617488661 (PR #9344, shard 35, 2026-12-20)
- 통과(PR #9344, 같은 엔진): https://github.com/CUBRID/cubrid/actions/runs/50696859959

### ANALYSIS 확인 사항

1. 추출 횟수를 고정하는 대신 ALTER가 정해진 횟수만큼 끝날 때까지 추출을 계속하는 방식이 가능한지 확인한다.
2. 추출 중에 ALTER가 오래 기다리는지 각 ALTER의 소요 시간을 남겨 확인한다. 오래 기다린다면 엔진 쪽 이슈로 따로 다룰지 정한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (`Relates` 연결)
- CBRD-27019: 이 TC가 검증하는 원래 변경
- 중복 검색(`CBRD`, `CUBRIDQA`)에서 이 TC의 간헐 실패를 다루는 이슈는 찾지 못했다.

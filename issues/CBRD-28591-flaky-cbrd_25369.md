# [TC][flaky] cbrd_25369.sh: 같은 NET_BUF_SIZE 값의 단위 표기 8개 중 하나에서 fetch 횟수가 0으로 집계된다

`shell/_06_issues/_24_1h/cbrd_25369/cases/cbrd_25369.sh`

**한 줄 요약**: develop CI의 cbrd_25369 TC가 TC 변경과 무관하게 간헐적으로 실패하며, 실패할 때마다 같은 `NET_BUF_SIZE` 값을 단위 표기만 바꿔 8번 측정한 fetch 횟수 중 하나가 0이 되므로, 그 원인을 확인할 이슈다.

## Issue Triage

**이슈 수행 목적**: cbrd_25369가 같은 엔진, 같은 TC에서 안정적으로 통과하게 하고, fetch 횟수 0이 TC 측 측정 문제인지 브로커/CCI 동작 문제인지 판정한다.

**이슈 수행 이유**: 최근 14일 동안 PR 8개의 CI에서 8회 실패했고(통과 804회), 같은 엔진 커밋과 같은 TC 커밋에서 통과와 실패가 함께 나온 묶음이 2개다. 실패한 8회는 모두 같은 형태다.

**영향**: 무관한 PR의 CI가 이 TC로 실패해 작성자가 재실행이나 조사를 해야 한다. 브로커 재시작 직후 첫 질의가 실제로 처리되지 않는 경우라면 사용자 연결에도 영향이 있을 수 있으나, 아직 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC가 확인하는 내용

`NET_BUF_SIZE` 값(16, 32, 48, 64)마다 단위 표기 8가지(`16`, `16K`, `16KB`, `16k`, ...)를 차례로 설정한다. 표기마다 `cubrid broker restart` 뒤 CCI 프로그램(`./test`)으로 `select * from t1`(100만 행)을 실행하고, SQL 로그의 fetch 줄 수를 센다. 같은 값이면 표기와 관계없이 fetch 횟수가 모두 같아야 한다.

### 증상

실패한 8회 모두 표기 8개 중 정확히 하나의 fetch 횟수가 0이다. 0이 나오는 위치(표기 순서)와 값(32/48/64)은 실행마다 다르다.

```
[FAIL] All fetch counts should be same.  setting value : 48,  fetch_counts : 407 0 407 407 407 407 407 407
cbrd_25369-1 : NOK
cbrd_25369-2 : OK
```

다른 실행: `setting value : 64, fetch_counts : 305 305 305 305 305 305 305 0`, `setting value : 32, fetch_counts : 610 610 610 610 610 610 610 0`.

### 발생 빈도 (2026-11-18 ~ 2026-12-02, develop 대상 CI)

- 실패 8회 / PR 8개, 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음 2개
- 예: 엔진 `0c9f39bd1c`, TC `374f027a43`이 run 46380411342에서 실패하고 run 46431672208에서 통과했다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/46879264308 (PR 8889, shard 16, 2026-12-02)
- https://github.com/CUBRID/cubrid/actions/runs/46582497408 (PR 8803, shard 16, 2026-12-01)
- https://github.com/CUBRID/cubrid/actions/runs/46380411342 (PR 8128, shard 15, 2026-11-30)

### ANALYSIS 확인 사항

- fetch 횟수가 0인 측정에서 `./test`가 브로커에 연결하고 질의를 실행했는가? TC가 `./test`의 출력과 종료 코드를 버리므로(`> /dev/null 2>&1`) CI 결과만으로는 알 수 없다.
- `cubrid broker restart`가 끝난 시점에 CAS가 연결을 받을 준비가 되어 있는가? 준비 전에 연결하면 이 측정만 실패할 수 있다.
- SQL 로그가 `grep` 시점에 파일에 기록되어 있는가(로그 기록 지연)?
- 원인이 TC 측정 방식이면 TC 수정(재시도, 연결 확인, 출력 보존)으로 충분한지, 브로커 동작이면 별도 결함으로 다룰지 결정해야 한다.

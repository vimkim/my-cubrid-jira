# [TC][flaky] cbrd_28307.sh: 첫 라운드에서 CDC 클라이언트가 4초 동안 로그 항목을 하나도 추출하지 못한다

`shell/_06_issues/_26_2h/cbrd_28307/cases/cbrd_28307.sh`

**한 줄 요약**: 2026-11-25에 추가된 cbrd_28307 TC가 develop CI에서 간헐적으로 실패하며, 실패할 때마다 첫 라운드에서 CDC 클라이언트가 연결에는 성공하고도 4초간의 DML 동안 추출한 항목이 0개이므로, 그 원인을 확인할 이슈다.

## Issue Triage

**이슈 수행 목적**: cbrd_28307이 같은 엔진, 같은 TC에서 안정적으로 통과하게 하고, 첫 라운드에서 CDC 추출이 비는 것이 TC 시점 문제인지 CDC 동작 문제인지 판정한다.

**이슈 수행 이유**: 최근 14일 동안 6회 실패했다(통과 579회). 실패는 PR 2개(8771, 8808)와 PR이 없는 develop 실행 2회(run 46449926847, 46679852088)에서 났다. 두 PR 모두 같은 엔진·TC 커밋의 재실행에서 통과해, PR 변경이 원인이라고 볼 근거가 없다. 보관된 실패 3회는 모두 첫 라운드의 같은 메시지다.

**영향**: 무관한 PR의 CI와 develop 실행이 이 TC로 실패해 재실행이나 조사가 필요하다. CDC 세션이 시작 직후 일정 시간 변경을 내보내지 않는 것이라면 CDC 사용자에게 지연으로 보일 수 있으나, 아직 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC가 확인하는 내용

`supplemental_log = 1`로 서버를 띄우고, 5라운드 동안 다음을 반복한다.

1. CDC 클라이언트(`test.c`)가 연결하고 백그라운드에서 추출을 계속한다.
2. insert/update/commit 루프를 4초 동안 실행한다.
3. CDC 세션과 DML이 살아 있는 채로 `cubrid server stop`을 실행한다.

라운드마다 서버가 정상 종료하고, CDC 클라이언트가 항목을 1개 이상 추출해야 통과다. 첫 라운드에서만 테이블을 만든다.

### 증상

```
cbrd_28307-1 : NOK [round 1] CDC client extracted nothing: RESULT=OK connected lsa=709316941310853295 END rc=-10 ITEMS=0
```

`RESULT=OK`는 연결과 시작 LSA 찾기가 성공했다는 뜻이다. `END rc=-10`(`CUBRID_LOG_FAILED_CONNECT`)은 서버 종료 뒤 추출이 끝날 때 기대되는 값이다. 문제는 그 사이에 추출 항목이 0개라는 것이다. 서버 정지 실패나 core는 없었다.

### 발생 빈도 (2026-11-18 ~ 2026-12-02, develop 대상 CI)

- 실패 6회(실행 4개) / PR 2개 + PR 없는 develop 실행 2회, 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음 2개

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/46679852088 (PR 없음, shard 17, 2026-12-01)
- https://github.com/CUBRID/cubrid/actions/runs/46449926847 (PR 없음, shard 02, 2026-11-30)
- https://github.com/CUBRID/cubrid/actions/runs/46177307621 (PR 8808, shard 35, 2026-11-28)

### ANALYSIS 확인 사항

- 실패한 라운드에서 DML이 실제로 실행되었는가? TC가 `dml.1.log`와 `cdc.1.out` 전체를 남기지 않아 CI 결과만으로는 알 수 없다.
- 첫 라운드에서만 나는 이유는 무엇인가? 테이블 생성 직후라 CDC producer가 클래스 정보를 처음 읽는 비용, 또는 첫 추출 대기(추출 시간 제한 2초)와 4초 DML 창의 시점 차이를 확인해야 한다.
- `END rc=-10`은 서버 정지 때 나온 것인가, 그 전에 추출이 실패해서 나온 것인가? CBRD-28461에 따르면 서버 측 추출 실패도 클라이언트에는 -10으로만 보인다. 실패 라운드의 서버 오류 로그에서 CDC producer 오류를 확인해야 한다.
- 원인이 시점 문제이면 TC 수정(DML 창 연장, 항목 수신 대기)으로 충분한지, CDC가 세션 시작 직후 항목을 늦게 내보내는 문제이면 별도 결함으로 다룰지 정한다.

### 관련 이슈

- CBRD-28307 (Resolved): 이 TC가 지키는 원 이슈(CDC 세션이 남은 채 서버를 종료할 때의 크래시).
- CBRD-28461 (Open): CDC 추출 실패가 클라이언트에 접속 실패(-10)로만 보이는 문제. 이 TC의 `END rc=-10 ITEMS=0`이 같은 경우인지 가려야 한다.

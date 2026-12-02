# [TC][flaky] cbrd_26896_b.sh: TC 전용 브로커 포트(474xx)에 연결하지 못해 질의 대체 검사가 모두 NOK가 된다

`shell/_40_guava/cbrd_26896/cbrd_26896_b/cases/cbrd_26896_b.sh`

**한 줄 요약**: develop CI의 cbrd_26896_b(CAS 질의 대체 B 그룹) TC가 간헐적으로 실패하며, 실패할 때마다 TC가 띄운 전용 브로커 포트에 JDBC가 연결하지 못하거나 그 포트가 이미 사용 중이므로, TC 포트 할당과 브로커 기동의 문제를 확인할 이슈다.

## Issue Triage

**이슈 수행 목적**: cbrd_26896_b가 같은 엔진, 같은 TC에서 안정적으로 통과하게 하고, 전용 브로커에 연결하지 못하는 원인이 TC 환경인지 브로커 기동 문제인지 판정한다.

**이슈 수행 이유**: 최근 14일 동안 4회 실패했다(실행 3개, 통과 803회). 실패는 PR 2개(8572, 8728)와 PR이 없는 develop 실행 1회(run 46449915302)에서 났다. PR 8728은 같은 엔진·TC 커밋의 재실행에서 통과해, PR 변경이 원인이라고 볼 근거가 없다.

**영향**: 한 번 실패하면 이 TC의 검사 수십 개가 한꺼번에 NOK가 되어, 무관한 PR의 CI 결과를 읽기 어렵게 만든다. 질의 대체 기능 자체의 결함인지는 알 수 없다. 실패한 실행에서는 기능 검사가 시작되기 전에 연결부터 실패했기 때문이다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC가 확인하는 내용

`common/ctp_run.sh`가 CTP 브로커 포트에서 전용 포트 대역을 계산한다. 계산식은 `QR_PORT_BASE = 40000 + (broker_port * 7 % 100) * 200`이다. `run_group.sh`가 그 대역(qr_on 47401, qr_small 47404 등)에 브로커를 띄우고 B1~B4 질의 대체 검사를 실행한다. 주석에 따르면 이 식은 CTP 작업자마다 브로커 포트가 다르다는 가정에서 대역을 나눈다. GitHub CI의 실행들은 모두 브로커 포트 13091을 써서 언제나 `QR_PORT_BASE=47400`이다.

### 증상

두 가지 형태다.

1. 모든 검사가 전용 브로커에 연결하지 못한다(run 46449915302, 45348636129).

   ```
   cbrd_26896_b-1 : NOK QR-B1-01 qrtester exit=3 (0=ok 1=expect-fail 2=input-error 3=connect) | QRT connect-error reason="Cannot connect to a broker[CAS INFO-localhost:47401,0,0],[SESSION-0],[URL-jdbc:cubrid:localhost:47401:qrtestdb:dba:********:?charset=utf-8]."
   cbrd_26896_b-18 : NOK QR-B1-09-rule rule 'dba@qrtestdb/b1_literal_dash.rule' is not listed by 'qr status qr_on'
   ```

2. 시작 전 점검에서 포트가 이미 사용 중이다(run 45583701305).

   ```
   cbrd_26896_b-1 : NOK port-band port 47404 (qr_small) is already in use (QR_PORT_BASE=47400)
   ```

`run_group.sh` 안의 브로커 기동 과정은 추적 로그에 나오지 않아, 1번에서 브로커가 왜 연결을 받지 못했는지는 CI 결과만으로 알 수 없다.

### 발생 빈도 (2026-11-18 ~ 2026-12-02, develop 대상 CI)

- 실패 4회(실행 3개) / PR 2개 + PR 없는 develop 실행 1회, 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음 1개

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/46449915302 (PR 없음, shard 21, 2026-11-30, 연결 실패)
- https://github.com/CUBRID/cubrid/actions/runs/45583701305 (PR 8728, shard 18, 2026-11-25, 포트 사용 중)
- https://github.com/CUBRID/cubrid/actions/runs/45348636129 (PR 8572, shard 17, 2026-11-24, 연결 실패)

### ANALYSIS 확인 사항

- 47401/47404를 이미 쓰던 것은 무엇인가? 같은 shard에서 앞서 실행된 cbrd_26896 형제 TC(a, c, d, e)의 브로커가 남았거나, 같은 호스트의 다른 실행이 같은 대역을 썼을 가능성을 확인해야 한다.
- 연결 실패 실행에서 전용 브로커는 시작되었는가? 실패 시 브로커 기동 출력과 `cubrid broker status`를 남기도록 TC를 보강해야 판단할 수 있다.
- 모든 실행이 같은 대역을 쓰는 지금의 포트 계산이 GitHub CI 환경에 맞는가?

### 관련 이슈

- CBRD-26896 (Test): CAS 질의 대체 기능. 이 TC가 검증하는 기능이다.

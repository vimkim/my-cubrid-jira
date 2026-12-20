# [TC][flaky] cbrd_25817.sh: cub_pl을 강제 종료하고 2초 뒤 보낸 프로시저 호출의 결과가 20초 안에 나오지 않아 간헐 실패한다

`shell/_10_plcsql/cbrd_25817/cases/cbrd_25817.sh`

**한 줄 요약**: `cbrd_25817.sh`는 `cub_pl`을 `kill -9`로 끈 뒤 고정 2초만 기다리고 같은 csql 세션에서 `call session_test_1();`을 보내는데, 가끔 20초 안에 `Result`가 나오지 않아 NOK가 된다. 실패 시 csql 출력이 지워져 PL 서버 재시작 전에 호출한 TC의 시간 문제인지, 재시작이나 호출 처리가 멈춘 엔진 문제인지 아직 가릴 수 없다. 이를 가릴 이슈다.

## Issue Triage

**이슈 수행 목적**: `cbrd_25817.sh`가 같은 엔진·같은 TC에서 일관된 결과를 내게 하거나, `cub_pl` 강제 종료 뒤 호출이 응답하지 않는 것이 엔진 결함인지 판정한다.

**이슈 수행 이유**: 2026-12-07 ~ 2026-12-20 develop 대상 CI에서 실패 2회 / 통과 1,292회다. 두 실패 모두 같은 엔진의 다른 실행이 통과한 strict flaky 묶음이다(PR #9290 엔진 `cff9cd7cec`, PR #7837 엔진 `dd3d720d56`). 두 실패의 로그는 PID와 시각을 빼면 같다. PR #9290은 `max_connection_worker` 상한만 바꾼 PR이라 이 시나리오와 관계가 없다.

**영향**: PR 작성자와 리뷰어가 엔진 변경과 무관한 `test_shell` 실패를 확인하고 재실행해야 한다. `cub_pl`이 비정상 종료된 뒤 PL 호출이 오래 응답하지 않는 것이라면 실제 사용자에게도 영향이 있을 수 있다. 현재 보존된 근거로는 어느 쪽인지 판정할 수 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### TC가 확인하는 내용

TC는 csql 세션 하나를 열어 둔 채 다음 순서로 진행한다.

1. `SERVER OUTPUT IS ON` 표시가 나올 때까지 기다린다.
2. `cub_pl` 프로세스를 `kill -9`로 끈다.
3. 고정으로 `sleep 2`를 한다.
4. 같은 세션에 `call session_test_1();`을 보낸다.
5. `dba_out.log`에서 `Result`를 0.2초 간격으로 100번(20초) 찾는다. 찾지 못하면 NOK를 내고, 정리 단계에서 `*.log`를 지운다.

### 증상

두 실패 모두 첫 판정에서 같은 순서로 실패했다.

```text
Killing PL server process with PID: 52673
+ sleep 2
+ send_sql 'call session_test_1();'
Waiting for marker 'Result' in dba_out.log...
cbrd_25817-1 : NOK Timeout waiting for marker 'Result'
```

엔진 소스의 설명에 따르면 PL 모니터는 1초마다 `cub_pl`을 확인해 다시 띄운다. 모니터가 종료를 알아채기 전의 호출은 연결 단계에서 오류로 끝나 `Result`가 나오지 않는다. 그 뒤의 호출은 새 `cub_pl`이 뜰 때까지 제한 시간 없이 기다린다. 고정 2초 대기는 새 `cub_pl`이 떴는지 확인하지 않는다. 다만 실패 시 `dba_out.log`가 지워져, 호출이 오류로 끝났는지 응답 없이 멈췄는지는 확인할 수 없다.

### 발생 빈도 (2026-12-07 ~ 2026-12-20, develop 대상 CI)

- 실패 2회 / 통과 1,292회(실패율 약 0.15%), PR 2개
- strict flaky 묶음 2건:
  - PR #9290, 엔진 `cff9cd7cec`: run 50264714557 실패 / run 50285419322 통과
  - PR #7837, 엔진 `dd3d720d56`: run 50516893731 실패 / run 50523634770 통과
- PR #7837은 서버 구조를 크게 바꾸는 draft PoC라 그 실패만으로는 판단하기 어렵다. 다만 PR #9290 실패도 같은 모양이다.
- TC 파일은 2025-12-04(`9f68cc393`) 이후 바뀌지 않았다.
- 두 실패 모두 CBRD-29147(#9332, `cubrid` 유틸리티의 마스터·서버 대기 주기를 1초에서 100ms로 줄임)이 develop에 머지된 2026-12-18 07:03 UTC 이후의 실행이다. 이 TC는 서버 시작·종료 대기를 거치지 않으므로 관련 여부는 확인하지 못했다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/50264714557 (PR #9290, shard 25, 2026-12-18)
- https://github.com/CUBRID/cubrid/actions/runs/50516893731 (PR #7837, shard 22, 2026-12-19)

### ANALYSIS 확인 사항

1. 실패 시 `dba_out.log`와 `cub_pl` 로그를 남겨 호출이 오류로 끝났는지, 응답 없이 기다렸는지 확인한다.
2. 오류로 끝났다면 TC가 고정 2초 대신 새 `cub_pl` PID가 뜰 때까지 기다리거나 호출을 재시도하도록 고친다.
3. 응답 없이 기다렸다면 `cub_pl` 재시작이나 연결 대기가 20초를 넘는 원인을 엔진 쪽에서 분석하고 `QA Scenario`를 `Required`로 바꾼다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (`Relates` 연결)
- CBRD-25817: 이 TC가 검증하는 원래 기능(Closed)
- CBRD-29180: CBRD-29147 이후 강제 종료한 서버를 바로 다시 시작하지 못하는 간헐 실패(`bug_bts_15330.sh`). 이 TC는 `cub_server`가 아니라 `cub_pl`을 강제 종료하므로 같은 증상으로 보지 않았다.
- 중복 검색(`CBRD`, `CUBRIDQA`)에서 이 TC의 간헐 실패를 다루는 이슈는 찾지 못했다.

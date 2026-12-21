# [TC][flaky] cbrd_28802.sh: z0와 z1k serial의 부분 redo 레코드 최대 길이가 16과 24바이트로 엇갈려 간헐 실패한다

`shell/_40_guava/cbrd_28802/cases/cbrd_28802.sh`

**한 줄 요약**: CBRD-28802 TC의 `log` 시나리오 판정 3은 주석 없는 serial `z0`와 1000자 주석이 있는 serial `z1k`에 각각 NEXT VALUE 1000번을 실행한 로그 구간에서 `RVHF_SERIAL_UPDATE_PARTIAL` 레코드의 최대 redo 길이가 같은지 확인한다. 두 값이 16바이트와 24바이트로 엇갈려 간헐적으로 NOK가 된다. 어느 쪽이 24바이트인지도 실행마다 바뀐다. TC의 로그 구간 잡기 문제인지 엔진의 부분 redo 길이가 실행마다 달라지는 문제인지 가리는 이슈다.

## Issue Triage

**이슈 수행 목적**: `cbrd_28802.sh` 판정 3이 같은 엔진·같은 TC에서 일관된 결과를 내게 하거나, 같은 serial 쓰기의 부분 redo 레코드 길이가 실행마다 달라지는 것이 엔진 결함인지 판정한다.

**이슈 수행 이유**: TC가 추가된 2026-12-16 이후 develop 대상 CI에서 같은 판정 3 실패가 9회 나왔다(PR 6개, develop 수동 실행 1회). 같은 기간 이 TC의 전체 기록은 통과 493회 / 실패 14회 / 오류 3회다. 실패 9회 중 7회는 `expected '16', got '24'`(`z1k`가 더 김), 2회는 `expected '24', got '16'`(`z0`가 더 김)이라 결과가 한쪽으로 고정되지 않는다. PR #9364 엔진 `d3d7c96eec`에서는 두 실행이 모두 같은 판정으로 실패했다.

**영향**: PR 작성자와 리뷰어가 엔진 변경과 무관한 `test_shell` 실패를 확인하고 재실행해야 한다. 같은 serial 쓰기의 부분 redo 길이가 실행마다 달라지는 것이라면, CBRD-28802가 줄이려던 로그 크기가 예상보다 큰 경우가 생기는지도 확인해야 한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### TC가 확인하는 내용

TC는 `csql -S`로 `z0`(주석 없음)와 `z1k`(1000자 주석)를 만들고 둘 다 값 하나를 먼저 받아 `started`를 세운다. 그 뒤 각 serial마다 다음을 실행한다.

1. `SHOW LOG HEADER`의 `Current_append`를 읽는다.
2. `select max(<serial>.next_value) from t1000;`으로 값 1000개를 받는다.
3. `Current_append`를 다시 읽는다.
4. `cubrid diagdb -d 8`로 두 위치 사이 로그를 덤프하고, `RVHF_SERIAL_UPDATE_PARTIAL` 레코드 수와 그 레코드 중 가장 긴 `Redo (After) length`를 센다.

판정 3이 실패한 실행에서도 판정 1과 2(레코드 수 1000, `RVHF_UPDATE`·`LOG_SYSOP_END` 0)는 통과했다. 판정 3은 `z0` 구간의 최대 길이와 `z1k` 구간의 최대 길이가 같은지 비교한다. TC 설명에는 release 빌드에서 첫 쓰기 레코드만 `z0` 32바이트, `z1k` 24바이트로 달라 값을 하나 먼저 받는다고 적혀 있다. CI는 `optdebug` 빌드로 실행한다.

### 증상

```text
cbrd_28802-1 : OK
cbrd_28802-2 : OK
cbrd_28802-3 : NOK log: the partial record of z1k is as long as that of z0: expected '16', got '24'
cbrd_28802-4 : OK
...
cbrd_28802-20 : OK
```

반대 방향 실패(PR #9364 run 50646753952, PR #9322 run 50704487067):

```text
cbrd_28802-3 : NOK log: the partial record of z1k is as long as that of z0: expected '24', got '16'
```

통과한 실행에서는 두 구간의 최대 길이가 같다. 실패 실행에서는 판정 3 외의 판정이 모두 통과했다.

### 발생 빈도 (2026-12-16 ~ 2026-12-21, develop 대상 CI)

- 판정 3 실패 9회: PR #9306, #9364(2회), #9334, #9322, #9363(2회), #9283, develop 수동 실행(workflow_dispatch) 1회
- 같은 엔진에서 두 번 실행해 두 번 실패한 묶음: PR #9364 엔진 `d3d7c96eec`, PR #9363 엔진 `5e5b4d7a18`
- 이 TC의 전체 기록(2026-12-16 추가 이후): 통과 493회 / 실패 14회 / 오류 3회. PR이 없는 develop 실행은 통과 97회 / 실패 1회
- 판정 3과 다른 실패도 있다. 이 이슈의 대상은 아니지만 ANALYSIS에서 함께 확인한다.
  - 판정 17(`sa_crash`) + `vacuum_data::set_last_blockid`(`src/query/vacuum.c:9421`) core 2회(2026-12-18, PR #9213, #9332)
  - 판정 15(`crash_run`의 checkpoint 확인) 2회(PR #7837, 서버 구조를 크게 바꾸는 draft PR)
  - CBRD-28802 엔진 수정이 없는 PR 기반 1회(2026-12-17, 판정 1~14 전체 실패)

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/50764580477 (PR #9283, shard 07, 2026-12-21)
- https://github.com/CUBRID/cubrid/actions/runs/50643487321 (develop 수동 실행, shard 05, 2026-12-20)
- https://github.com/CUBRID/cubrid/actions/runs/50646753952 (PR #9364, shard 05, 2026-12-20, 반대 방향)

### ANALYSIS 확인 사항

1. 실패 시 `logdump.out`을 남겨 24바이트 레코드가 어느 serial 행의 어떤 바이트 범위를 기록했는지 확인한다. 구간에 들어온 다른 레코드(예: 첫 쓰기, 다른 serial)인지, 같은 serial 쓰기의 바뀐 바이트 범위가 실행마다 달라진 것인지 가린다.
2. 같은 serial 쓰기의 부분 redo 길이가 달라진다면 원인(CHN이나 레코드 헤더 값, 범위 병합 기준)을 엔진 쪽에서 분석하고 `QA Scenario`를 `Required`로 바꾼다.
3. 길이 차이가 예상 범위의 동작이라면 TC가 정확한 길이 대신 상한이나 레코드 수로 판정하도록 고친다.
4. 판정 17에서 나온 `vacuum_data::set_last_blockid` core가 이 TC의 `csql -S` 강제 종료 뒤 복구에서 재현되는지 확인한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (`Relates` 연결)
- CBRD-28802: 이 TC가 검증하는 원래 기능(Resolved)
- CBRD-28801: serial 행 NUMERIC 열을 선언 크기로 쓰는 선행 변경
- 중복 검색(`CBRD`, `CUBRIDQA`)에서 이 TC의 간헐 실패를 다루는 이슈는 찾지 못했다.

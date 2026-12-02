# [TC][flaky] bug_bts_7452.sh: CBRD-27581 이후 checkdb를 SIGINT로 중단하면 서버 로그에 인덱스 OID 개수 불일치 Internal error가 남는다

`shell/_06_issues/_13_1h/bug_bts_7452/cases/bug_bts_7452.sh`

**한 줄 요약**: checkdb 인덱스 검사를 바꾼 CBRD-27581(PR #8512)부터 develop CI의 bug_bts_7452 TC가 간헐적으로 실패하며, 실패할 때마다 실행 중인 `cubrid checkdb`를 SIGINT로 중단한 뒤 서버 오류 로그에 `Internal error: INDEX i ON CLASS dba.foo ... Expecting 200100 OID entry values, but N were found`가 남으므로, 중단된 검사가 거짓 불일치를 보고하는지 확인할 이슈다.

## Issue Triage

**이슈 수행 목적**: checkdb를 중단했을 때 서버가 실제로 없는 인덱스 불일치를 Internal error로 기록하지 않게 하거나, 기록이 맞다면 그 불일치의 원인을 찾는다. bug_bts_7452가 안정적으로 통과하게 한다.

**이슈 수행 이유**: 최근 14일 동안 5회 실패했다(통과 803회). 실패는 PR 4개와 PR이 없는 develop 실행 1회(run 46679812828)에 흩어져 있고, 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음이 1개다. 5회 모두 같은 Internal error 메시지다. 보관된 이력(2026-10-14부터)에서 첫 실패는 CBRD-27581의 PR #8512 CI(2026-11-19)이고, 그 전에는 902회 모두 통과했다. #8512가 develop에 머지된 2026-11-23 이후 721회 중 4회 실패했다.

**영향**: 무관한 PR의 CI와 develop 실행이 실패한다. 운영자가 checkdb를 Ctrl-C로 중단했을 때 서버 로그에 인덱스 손상처럼 보이는 Internal error가 남는다면 잘못된 장애 대응을 부를 수 있다. 실제 인덱스가 손상된 것인지는 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC가 확인하는 내용

`foo` 테이블(인덱스 `i`)에 데이터를 넣은 뒤 서버 로그를 지우고, CS 모드 `cubrid checkdb`를 실행한다. 10초 뒤 별도 스크립트(`kill.sh`)가 checkdb 프로세스에 `kill -2`(SIGINT)를 보낸다. 이후 checkdb 프로세스가 없고, `cubrid killtran` 결과가 "There are no transactions"이고, 서버 로그에 `Internal error`가 없으면 통과다.

### 증상

5회 모두 checkdb 종료와 killtran 조건은 맞고(`pid1`, `pid2` 비어 있음, `r1=1`), 서버 오류 로그의 Internal error 때문에 실패한다(`r2=1`). 찾은 OID 개수 N은 실행마다 다르다(104949 ~ 185210).

```
+ kill -2 30792
+ r1=1
+ r2=1
/home/CUBRID/log/server/7452_20261202_1750.err:Internal error: INDEX i ON CLASS dba.foo (CLASS_OID: 0|198|2). Expecting 200100 OID entry values, but 161899 were found on B+tree: 0|4736|4737.
bug_bts_7452-1 : NOK
```

### 발생 빈도 (2026-11-18 ~ 2026-12-02, develop 대상 CI)

- 실패 5회 / PR 4개 + PR 없는 develop 실행 1회, 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음 1개

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/46834775648 (PR 8741, shard 35, 2026-12-02)
- https://github.com/CUBRID/cubrid/actions/runs/46679812828 (PR 없음, shard 17, 2026-12-01)
- https://github.com/CUBRID/cubrid/actions/runs/46649733680 (PR 8672, shard 01, 2026-12-01)

### 실패 시작 시점

| 기간 | 통과 | 실패 |
|---|---|---|
| 2026-10-14 ~ 2026-11-19 (#8512 CI 전) | 902 | 0 |
| #8512 CI (2026-11-19, run 44464707394) | 0 | 1 |
| #8512 머지(2026-11-23, `1bdecddb89`) 이후 | 717 | 4 |

CBRD-27581은 checkdb가 키-OID 쌍마다 객체를 찾아 검사하고, 판정할 수 없는 경우(DISK_ERROR)를 정합으로 보고하지 않도록 바꿨다. 머지 뒤 실패한 엔진 커밋 4개는 모두 `1bdecddb89`를 포함하고, 나머지 1개(`cedd35f955`)는 #8512 자신의 커밋이다. 실패 비율이 낮아(약 0.6%) 시점이 우연히 겹쳤을 가능성은 남아 있다.

### ANALYSIS 확인 사항

- CBRD-27581 이후 인터럽트로 중단된 인덱스 검사가 Internal error를 기록하게 되었는가? 바뀐 검사 경로에서 인터럽트 오류를 불일치로 취급하는지 확인해야 한다.
- 서버의 인덱스-힙 일치 검사가 인터럽트로 중간에 멈출 때, 일부만 센 OID 개수로 비교해 Internal error를 기록하는가? N이 실행마다 다르고 기대값보다 항상 작은 것은 이 가설과 맞지만, 코드로 확인하지 않았다.
- 인터럽트가 검사의 어느 단계에서 들어올 때만 나는가? 통과한 실행은 인터럽트가 다른 단계(또는 검사 종료 뒤)에 들어간 것인지 확인해야 한다.
- 중단 뒤 다시 checkdb를 끝까지 돌리면 인덱스가 일치하는가? 실제 손상 여부를 가르는 확인이다.

### 관련 이슈

- CBRD-27581 (Resolved): checkdb 인덱스 엔트리 검사 방식 변경(PR #8512). 실패가 처음 나온 PR이다.

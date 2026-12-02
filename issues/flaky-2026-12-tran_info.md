# [TC][flaky] tran_info.sh: loaddb 실행 중 트랜잭션 목록에 loaddb가 아닌 행이 섞여 판정이 실패한다

`shell/_35_cherry/issue_21654_server_side_loaddb/tran_info/cases/tran_info.sh`

**한 줄 요약**: develop CI의 tran_info TC가 간헐적으로 실패하며, 실패할 때마다 `cubrid tranlist` 또는 `show transaction tables` 결과 중 한 행이 loaddb 클라이언트 형식과 맞지 않으므로, 그 행이 무엇이고 TC 판정이 맞는지 확인할 이슈다.

## Issue Triage

**이슈 수행 목적**: tran_info가 같은 엔진, 같은 TC에서 안정적으로 통과하게 하고, loaddb 중 보이는 다른 트랜잭션 행이 정상 동작인지 판정한다.

**이슈 수행 이유**: 최근 14일 동안 13회 실패했다(통과 805회). 실패는 PR 7개와 PR이 없는 develop 실행 5회에 흩어져 있고, 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음이 1개다. 실패한 모든 실행에서 두 검사 중 하나만 NOK이다.

**영향**: 무관한 PR의 CI와 develop 실행이 이 TC로 실패해 재실행이나 조사가 필요하다. 트랜잭션 목록이 loaddb 실행 중 잘못된 클라이언트 정보를 보여주는 것이라면 운영자 도구에도 영향이 있으나, 아직 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC가 확인하는 내용

100만 행을 서버 측 loaddb(`cubrid loaddb -C`)로 적재하는 동안 최대 5번 폴링한다. 폴링마다 다음 두 가지를 본다. 둘 중 하나라도 false가 되면 폴링을 멈춘다.

1. `cubrid tranlist` 결과의 모든 트랜잭션 행이 `DBA <host> <loaddb pid> loaddb` 형식인가(검사 1).
2. `show transaction tables` 결과에서 `SYSTEM_INTERNAL`, `CSQL` 행을 뺀 모든 행이 `'DBA' 'loaddb' '<user>' '<host>' <loaddb pid>` 형식인가(검사 2).

### 증상

실패는 검사 1 또는 검사 2 중 하나에서 난다. 같은 PR에서도 실행마다 다르다.

```
tran_info-1 : OK
tran_info-2 : NOK
```

run 46847984677(PR 8754)의 추적 로그: 첫 폴링에서 `tranlist`의 9행은 모두 loaddb 형식이었고, `table.log`의 4~8행도 맞았으나 9행에서 `cnt1=0`이 되어 검사 2가 실패했다. run 46886614642(PR 8754)에서는 두 번째 폴링의 `tranlist` 마지막 행에서 `cnt0=0`이 되어 검사 1이 실패했다. TC가 `tranlist.log`와 `table.log` 내용을 남기지 않아 맞지 않은 행의 내용은 알 수 없다.

### 발생 빈도 (2026-11-18 ~ 2026-12-02, develop 대상 CI)

- 실패 13회 / PR 7개 + PR 없는 develop 실행 5회, 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음 1개

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/46847984677 (PR 8754, shard 19, 2026-12-02, 검사 2)
- https://github.com/CUBRID/cubrid/actions/runs/46886614642 (PR 8754, shard 22, 2026-12-02, 검사 1)
- https://github.com/CUBRID/cubrid/actions/runs/46449909853 (PR 없음, shard 08, 2026-11-30, 검사 1)

### ANALYSIS 확인 사항

- loaddb 실행 중 목록에 나타난, loaddb 형식이 아닌 행은 무엇인가(다른 프로세스의 트랜잭션, loaddb 작업 스레드의 시스템 트랜잭션, 끝나는 중인 트랜잭션의 빈 클라이언트 정보 등)? TC가 실패 시 두 로그를 출력하도록 해야 확인할 수 있다.
- 그 행이 정상이라면 TC 판정(모든 행이 loaddb여야 함)을 고쳐야 하고, 비정상이라면 트랜잭션 목록 표시의 결함으로 다뤄야 한다.

# Fetching CBRD-27240 from https://jira.cubrid.org ...
Fetching CBRD-27240 (depth 0)...
  Saved -> /home/vimkim/.local/share/cubrid-jira/issues/CBRD-27240.md
# [CBRD-27240] [Transaction] 미결 2PC 브랜치가 참가자의 트랜잭션 자리를 모두 채우면 참가자 DB가 접속 불가 상태로 고착된다

<https://jira.cubrid.org/browse/CBRD-27240>

## Metadata

| Field | Value |
|---|---|
| Status | Confirmed |
| Priority | Minor |
| Type | Correct Error |
| Assignee | Byungwook Kim |
| Reporter | Kwang Soo Chae |
| Resolution | Unresolved |
| Components | DBLINK, Transaction |
| Affects Version | guava |
| Planned Version | guava |
| Created | 2026-08-14 |
| Updated | 2026-12-04 |

## Description

## Description

CBRD-27099 조사 중 관측한 상태다. 다만 결정 전달이 밀리는 원인과 무관하게 남는 구조이므로\
27099 와는 독립된 결함이다.

DBLink 2PC 에서 결정을 받지 못한 브랜치는 참가자에 prepared 로 남는다. 커밋을 보장해야 하므로\
클라이언트 접속이 끊겨도 트랜잭션 자리를 반환하지 않는다. 그 자리가 모두 차면 참가자는 새 접속을\
거절한다.

문제는 그 상태에서 빠져나올 방법이 서버 안에 없다는 것이다. 자리를 비우려면 코디네이터가 결정을\
전달해야 하는데, 전달하려면 참가자에 새로 접속해야 하고, 그 접속에 쓸 자리가 없다. 자리를 비우는\
유일한 수단이 그 자리를 필요로 한다. 코디네이터는 관측 구간에서 약 5 초에 한 번꼴로 재시도했고\
참가자는 그때마다 접속을 거절했다. 90 초 관측에서 자연 회복은 없었다.

관리자 접속도 함께 막힌다. 잠금 상태를 보는 진단 유틸리티도 같은 이유로 거절되므로 운영자가\
상태를 들여다볼 수단이 없다.

발생 조건은 참가자에 남은 prepared 브랜치 수다. `max_clients` 값보다 1 많아지면 참가자가 새 접속을\
거절한다. 동시 접속도 부하도 필요 없고 트랜잭션은 한 건이면 된다. 아래는 `max_clients` 값을 10 으로\
두고 사전 브랜치 수만 하나 바꾼 결과다.

| 사전 prepared 브랜치 | dblink 2PC 트랜잭션 | 결과           |
|----------------------|---------------------|----------------|
| 9                    | 1 건                | 정상 종결      |
| 10                   | 1 건                | 결정 전달 불가 |

운영자에게 남는 조치는 참가자 재기동인데, 그 경로에는 CBRD-27223 이 있다. 실제로 위 상태에서\
참가자를 정상 정지하고 재기동하면 복구 중 죽어 기동에 실패한다.

------------------------------------------------------------------------

## Test Build

-   **버전**: `11.5.0.2435-156ab0b`

-   **브랜치**: `develop`

-   **commit**: `156ab0b42`

------------------------------------------------------------------------

## Repro

첨부한 스크립트가 재현에 필요한 것을 한 번에 만든다. 참가자와 코디네이터 DB 생성, `max_clients` 값을\
낮춰 경계를 브랜치 10 개로 끌어내리기, 자리 사전 점유, dblink 2PC 트랜잭션 한 건까지 한다. 두 파일은\
같은 디렉토리에 둔다.

-   `CBRD-27240_repro_decision_delivery_slot_deadlock.sh`

-   `CBRD-27240_mkprep_prepared_branch.c`

### 1) 스크립트 실행

`KEEP` 값을 1 로 주면 재현 뒤 정리하지 않고 DB 와 브로커를 띄운 채로 둔다.

``` bash
KEEP=1 MAXCLI=10 FILL=10 ./CBRD-27240_repro_decision_delivery_slot_deadlock.sh
```

### 2) 상태 확인

세 가지를 확인한다.

``` bash
# 참가자 DB 접속 - 자리가 차 거절되면 재현된 것이다
csql -u dba zdl_p@localhost -c "SELECT 1;"

# 참가자 트랜잭션 목록 - 진단 유틸리티도 같은 이유로 거절된다
cubrid tranlist zdl_p

# 코디네이터 DB - 별개 서버라 정상 접속되며, 전달되지 못한 결정이 남아 있다
csql -u dba zdl_c@localhost -c "SELECT gtrid, state FROM _db_global_tran;"
```

확인이 끝나면 스크립트가 출력한 정리 명령으로 DB 를 지우고 `cubrid.conf` 를 되돌린다.

------------------------------------------------------------------------

## Expected Result

결정이 전달되고 나면 자리가 회수되어 참가자에 정상적으로 접속되고, 진단 유틸리티도 동작하며,\
코디네이터에도 남은 결정이 없다. (자리가 하나 더 남는 `FILL` 값 9 구성이 이 상태다. 사전 브랜치\
10 개에서도 이와 같아야 한다.) 실행 시간과 host, pid 같은 환경값은 지웠다.

    $ csql -u dba zdl_p@localhost -c "SELECT 1;"

    === <Result of SELECT Command in Line 1> ===

                1
    =============
                1

    1 row selected.

    $ cubrid tranlist zdl_p
    Tran index   User name   Program name          ...
    ------------------------------------------------------
       1(2PC1)   DBA         broker1_cub_cas_1     ...
       ...                                                  (사전 점유 브랜치 9 개, 자리 2 개 여유)
       9(2PC1)   DBA         broker1_cub_cas_1     ...
    ------------------------------------------------------

    $ csql -u dba zdl_c@localhost -c "SELECT gtrid, state FROM _db_global_tran;"

    === <Result of SELECT Command in Line 1> ===

    There are no results.
    0 row selected.

------------------------------------------------------------------------

## Actual Result

자리가 모두 차 참가자에 접속되지 않는다. 재현 스크립트를 `KEEP` 모드로 띄워 둔 상태에서 확인한\
결과다. 참가자 접속과 진단 유틸리티가 모두 거절되고, 코디네이터에는 전달되지 못한 결정이 확정\
상태로 남아 있다.

    $ csql -u dba zdl_p@localhost -c "SELECT 1;"

    ERROR: Failed to connect to database server, 'zdl_p', on the following host(s): localhost

    $ cubrid tranlist zdl_p
    tranlist: All transaction descriptors(11) are in use. Raise up max_clients parameter.

    $ csql -u dba zdl_c@localhost -c "SELECT gtrid, state FROM _db_global_tran;"

    === <Result of SELECT Command in Line 1> ===

            gtrid  state
    ===================================
          3146162  'C'

    1 row selected.

이 상태에서 참가자를 정상 정지하고 재기동하면 기동에 실패한다. CBRD-27223 의 경로다.

    $ cubrid server start zdl_p
    @ cubrid server start: zdl_p

    This may take a long time depending on the amount of recovery works to do.
    cub_server: ../nptl/pthread_mutex_lock.c:86: __pthread_mutex_lock: Assertion `mutex->__data.__owner == 0' failed.
    ++ cubrid server start: fail

------------------------------------------------------------------------

## Additional Information

prepared 브랜치가 자리를 유지하는 것 자체는 올바른 동작이다. 트랜잭션을 정리하는 자리에서 prepared\
만 예외로 갈려 자리를 지킨다. 코디네이터의 결정 없이는 끝낼 수 없는 브랜치이기 때문이다.

결정 전달이 매번 새 접속을 여는 것도 의도된 것이다. 원래 핸들은 그 시점에 남아 있지 않다. 정상\
경로는 prepare 직후 끊고, 복구 경로에는 카탈로그에서 읽은 값만 있다. 두 동작이 겹치는 자리에서\
순환이 생긴다.

예약 접속분은 도움이 되지 않는다. CUBRID 는 일반 접속이 고갈돼도 관리자가 들어올 수 있도록 admin\
몫 1 개를 예약해 두지만, 그 예약은 접속 계층의 정원일 뿐 트랜잭션 자리에는 예약이 없다. 실측에서\
관리자 접속도 같은 오류로 거절됐다.

관련 이슈는 둘이다. CBRD-27099 는 결정 전달이 밀리는 원인 쪽이고, 그 수정은 이 상태에 이를 확률을\
낮추지만 구조를 없애지는 않는다. CBRD-27223 은 이 상태에서 재기동할 때의 크래시다. 두 결함이\
이어지면 자리 고갈에서 접속 불가로, 다시 기동 불가로 가는 경로가 된다.

## Related Issues

- **Duplicate (inward)**: [CBRD-28623](https://jira.cubrid.org/browse/CBRD-28623)
- **Relates (inward)**: [CBRD-27099](https://jira.cubrid.org/browse/CBRD-27099)

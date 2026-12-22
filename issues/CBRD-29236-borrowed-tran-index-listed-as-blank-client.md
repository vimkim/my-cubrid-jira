# tranlist, killtran, csql ;k 목록에 로그인 중인 접속이 사용자와 호스트가 빈 행으로 나온다

**한 줄 요약**: CBRD-28869에서 TC `_enhance_csql03`의 간헐 실패를 분석하다 발견한 문제로, 클라이언트가 로그인하는 동안 서버가 잠깐 빌린 트랜잭션 인덱스가 트랜잭션 목록에 빈 행으로 나오지 않게 해야 한다.

## Issue Triage

**이슈 수행 목적**: `cubrid tranlist`, `cubrid killtran`, csql `;k` 목록에 클라이언트가 없는 내부용 트랜잭션 인덱스가 빈 행으로 나오지 않게 한다.

**이슈 수행 이유**: CBRD-27445(2026-11-17) 이후 서버는 로그인할 때 비밀번호를 검증하려고 트랜잭션 인덱스를 잠깐 빌린다. 이때 목록을 조회하면 사용자와 호스트가 비어 있고 프로세스 번호가 0인 행이 나온다. 그 행을 종료하려 하면 `Wrong interface has been used to kill a client.` 오류로 실패한다.

**영향**: 목록을 보고 종료 대상을 고르는 DBA나 스크립트가 주인을 알 수 없는 트랜잭션을 보게 되고, 그 인덱스를 종료하려 하면 실패한다. 서버가 종료 요청을 거부하므로 접속이 잘못 끊기지는 않는다. 노출 시간은 짧다. 로컬에서 로그인 시점에 맞춰 7,148번 조회와 종료를 시도했을 때 종료 거부가 10번 발생했다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

서버는 클라이언트의 접속을 등록하기 전에 `cdc_find_user_info ()`에서 계정 정보를 읽는다. 이 시점에는 접속에 트랜잭션 인덱스가 없으므로 `logtb_assign_tran_index ()`에 클라이언트 정보를 `NULL`로 넘겨 하나를 빌리고, 읽기가 끝나면 반납한다.

`xlogtb_get_pack_tran_table ()`은 할당되지 않은 인덱스와 시스템 트랜잭션만 목록에서 뺀다. 코드 주석은 시스템 트랜잭션을 빼는 이유를 클라이언트가 없기 때문(`no-client`)이라고 설명하지만, 빌린 인덱스는 클라이언트가 없는데도 목록에 들어간다.

| 위치 | 하는 일 |
|---|---|
| `src/transaction/log_manager.c` `cdc_find_user_info ()` | 클라이언트 정보 없이 트랜잭션 인덱스를 빌린다 |
| `src/transaction/log_tran_table.c` `xlogtb_get_pack_tran_table ()` | 빌린 인덱스도 목록에 넣는다 |
| `src/transaction/log_tran_table.c` `xlogtb_kill_tran_index ()` | 사용자나 호스트가 비면 `ER_CSS_KILL_BAD_INTERFACE`(-695)로 거부한다 |

## Test Build

CUBRID 11.5.0.3663-ef1c2b9 (64bit debug build for Linux)

## Repro

노출 시간이 짧아 디버거로 로그인 처리 스레드 하나만 멈추고 확인했다.

1. 데이터베이스 `testdb`의 서버를 시작하고 `csql -udba testdb --sysadm` 세션을 하나 열어 둔다.
2. gdb를 non-stop 모드로 `cub_server`에 붙이고 `cdc_find_user_oid`에 중단점을 건 뒤 모든 스레드를 계속 실행한다.
3. 다른 터미널에서 `csql -udba testdb`를 실행한다. 이 접속을 처리하는 스레드가 중단점에서 멈춘다.
4. 또 다른 터미널에서 아래 명령을 실행한다.

```bash
cubrid tranlist -s testdb
cubrid killtran -i 2 -f testdb
```

## Expected Result

클라이언트가 없는 내부용 트랜잭션 인덱스는 목록에 나오지 않는다.

## Actual Result

인덱스 2가 빈 행으로 나온다. `cubrid tranlist`, `cubrid killtran`, csql `;k`에서 모두 같다.

```none
Tran index            User name      Host name      Process id      Program name
---------------------------------------------------------------------------------
   1(ACTIVE)                DBA           dev2          407504              csql
   2(ACTIVE)                                                 0                 .
---------------------------------------------------------------------------------
```

이 인덱스를 종료하면 실패한다.

```none
Wrong interface has been used to kill a client.
Killing transaction associated with transaction index 2
Killing of the following transactions has failed
```

## Additional Information

ANALYSIS에서 확인할 사항은 다음과 같다.

- 클라이언트 정보 없이 인덱스를 빌리는 다른 경로도 같은 행으로 나오는지 확인한다. 코드에는 DBLink 2PC 데몬(`dblink_2pc_daemon.c`)과 시리얼 캐시 기록(`serial.c`)에도 같은 호출이 있으나 실행해 보지는 않았다.
- 목록에서 빼는 조건이 계속 보여야 하는 트랜잭션까지 숨기지 않아야 한다. 예를 들어 클라이언트가 떠난 2PC prepared 트랜잭션은 관리자가 확인하고 정리할 수 있어야 한다.

관련 이슈는 다음과 같다.

- [CBRD-28869](https://jira.cubrid.org/browse/CBRD-28869): 이 문제를 발견한 TC 간헐 실패 이슈다. TC는 그 이슈에서 따로 고친다.
- [CBRD-28598](https://jira.cubrid.org/browse/CBRD-28598): 서버 측 loaddb 작업 스레드의 트랜잭션이 같은 형태의 빈 행으로 나오던 문제이며 이미 수정되었다. 이번 문제는 로그인 검증 경로에서 생기고, 그 수정이 포함된 빌드에서도 재현된다.
- [CBRD-27445](https://jira.cubrid.org/browse/CBRD-27445): 로그인 비밀번호를 서버에서 검증하도록 바꾼 이슈다.

# [OOS] OOS 단위 테스트 종료 후 cub_master 프로세스가 남아 후속 설치와 재실행을 방해한다

**한 줄 요약**: OOS 동시 삽입 단위 테스트 드라이버가 서버 시작 시 함께 띄운 `cub_master`를 종료하지 않고 빠져나가, 테스트 종료 뒤에도 `$CUBRID/bin/cub_master`가 남아 후속 설치와 테스트 재실행을 방해하는 문제를 정리하는 `CBRD-28508` 하위 Sub-task다.

## Issue Triage

**이슈 수행 목적**: OOS CTest 실행 과정에서 테스트가 직접 기동한 `cub_master`를 정리 단계에서 종료하되, 테스트 실행 전부터 살아 있었거나 다른 DB 서버가 사용 중인 `cub_master`는 보존한다.

**이슈 수행 이유**: `unit_tests/oos/scripts/test_oos_concurrent_insert.py`가 CS 모드 서버를 기동하기 위해 `cubrid server start`를 호출할 때 `cub_master`가 없으면 함께 시작되지만, `finally` 정리 블록은 `cubrid server stop`만 실행하고 `cub_master`를 종료하지 않는다.

**영향**: OOS CTest를 한 번 실행한 뒤 해당 설치 경로의 `cub_master`가 유휴 프로세스로 남아, 이후 `cmake --install` 기반 재설치 시 실행 중인 환경과 충돌하거나 구 설치본 바이너리 상태에서 테스트가 재실행될 위험이 있다. 상위 Epic은 `CBRD-28508`이다.

**이슈 수행 방안**: `unit_tests/oos/scripts/test_oos_concurrent_insert.py`가 서버 기동 전 `cubrid server status` 출력으로 `cub_master` 기존 실행 여부를 기록하고, 테스트가 `cub_master`를 띄웠고 정리 시점에도 실행 중인 다른 서버가 없을 때만 `cubrid master stop`을 호출하도록 보완한다.

---

## Description

`unit_tests/oos/CMakeLists.txt`의 `test_oos_concurrent_insert_1..3`는 `unit_tests/oos/scripts/test_oos_concurrent_insert.py`를 실행한다. 이 스크립트는 CS 모드 서버(`oosconcurdb`)로 동시 삽입을 검증하기 위해 `cubrid server start`를 호출하고, 종료 시 `finally` 블록에서 `cubrid server stop`을 수행한 뒤 `ctest` fixture(`cleanup_isolated_db.sh`)가 DB를 삭제한다.

`cubrid server start`는 같은 `$CUBRID` 환경의 `cub_master`가 떠 있지 않으면 `cub_master`를 자동으로 기동한다. 반면 `cubrid server stop`과 `cleanup_isolated_db.sh`, `cleanup_unittestdb.sh`는 `cub_server`만 종료할 뿐 `cub_master`는 내리지 않는다. 그 결과 OOS 전체 `ctest`를 실행하면 `cub_master` 프로세스가 설치 경로(`$CUBRID/bin/cub_master`)를 점유한 채 잔존한다.

```text
ctest 실행 흐름:
  1. cubrid server start oosconcurdb  -> cub_master 자동 기동 + cub_server 기동
  2. finally: cubrid server stop     -> cub_server만 종료 (cub_master 잔존)
  3. cleanup_isolated_db.sh          -> DB 삭제 (cub_master 잔존)
  4. 후속 cmake --install / 재테스트 -> 실행 중인 cub_master와 충돌 또는 구 바이너리 환경 잔류
```

## Expected Result

- 테스트 시작 전 `cub_master`가 꺼져 있었다면, 테스트 종료 시점(`cubrid server stop` 완료 및 다른 실행 중 서버 부재 확인 후)에 `cubrid master stop`을 호출해 테스트가 기동한 `cub_master`가 남지 않는다.
- 테스트 시작 전부터 `cub_master`가 이미 실행 중이었거나, 정리 시점에 다른 DB 서버가 실행 중이면 `cub_master`를 종료하지 않고 유지한다.
- `cubrid server start` 도중 실패하더라도 테스트가 기동한 `cub_master`가 확인되면 `finally`에서 정리한다.

## Actual Result

- `test_oos_concurrent_insert_1..3` 실행이 끝난 뒤에도 `cub_master` 프로세스가 종료되지 않고 남아, 동일 설치 경로(`$CUBRID`)에 대한 후속 재설치와 반복 CTest 실행 시 수동으로 `cubrid master stop` 또는 프로세스 종료를 해야 한다.

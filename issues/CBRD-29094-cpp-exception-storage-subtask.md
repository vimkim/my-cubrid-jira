# [storage] file tracker 와 백업/복원 경로에서 할당 실패가 C++ 예외로 새어 나가지 않게 하고 공통 변환 helper 를 둔다

**한 줄 요약**: C++ 예외 전수조사 Epic(CBRD-29093)의 storage 첫 Sub-task 다. 다음 다른 Sub-task 들이 함께 쓸 공통 helper 를 먼저 마련한다. 이 helper 는 할당 실패를 `er_set` 과 에러코드로 바꾼다. 같은 Sub-task 에서 file tracker 순회와 백업/복원 경로의 할당 실패 4곳을 정비한다. 이 4곳은 래치를 쥐거나 백업이 진행 중인 상태에서 예외가 새어 나가는 곳이다.

## Issue Triage

**이슈 수행 목적**: 할당 실패 처리를 공통 helper 로 통일하고, 다음 경로가 메모리 부족 시 서버 abort 나 래치 누수 대신 `ER_OUT_OF_VIRTUAL_MEMORY` 로 끝나게 한다.

- `cleanfiledb` 의 file tracker 순회
- `backupdb` 의 reader task 생성
- `restoredb` 의 볼륨 정보 기록

**이슈 수행 이유**: 서버에는 예외를 받는 상위 처리가 없다(CBRD-29093). 그런데 아래 함수들이 할당 실패를 C++ 예외로 던질 수 있는 상태로 있다.

- `file_tracker_item_collect_invalid_file` 과 `file_tracker_item_dump_file`: file tracker 페이지에 WRITE/READ 래치를 쥔 채 `std::unordered_set` 과 `std::unordered_map` 에 삽입한다.
- `fileio_start_backup_thread`: 데이터 볼륨 백업 중에 `std::bind` 를 `std::function` 에 담아 reader task 를 만든다. 이때 noexcept `new` 의 NULL 반환을 검사하지 않는다. (LOG_CS 는 쥐지 않는다. LOG_CS 구간에서는 reader 수가 0 이라 task 를 만들지 않는다.)
- `fileio_restore_volume`: `std::map` 과 `std::string` 을 할당한다.

또한 이 처리를 각 지점에서 따로 쓰지 않도록 공통 helper 가 필요하다. 서버 모드에서는 `new` 가 NULL 을 반환하고 다른 모드에서는 예외를 던지기 때문이다.

**영향**: tracker WRITE 래치가 누수되면 이후 모든 파일 생성과 삭제가 멈춘다. 백업 경로에서는 NULL 역참조나 예외로 서버가 abort 되고, 이미 시작한 reader 는 write 쪽 없이 기다린다. 두 경우 모두 모든 세션이 끊긴다. 메모리 부족이 아닌 정상 상황의 동작은 바뀌지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 구현 후보는 Description 에 적었고, 로컬 브랜치에 검증까지 마친 상태다.

---

## Description

Epic [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093) 의 storage 첫 Sub-task 다. storage 의 다른 R1/R2 지점은 Epic 아래 별도 Sub-task 에서 다룬다: heap [CBRD-29116](https://jira.cubrid.org/browse/CBRD-29116), bestspace [CBRD-29117](https://jira.cubrid.org/browse/CBRD-29117), 병렬 dispatch [CBRD-29118](https://jira.cubrid.org/browse/CBRD-29118), 잔여 항목 [CBRD-29119](https://jira.cubrid.org/browse/CBRD-29119). 라인은 develop `b5d51de261` 기준이다.

### 대상

| # | 모듈 | 대상 함수 | 소스 위치 | 근거 |
|---|---|---|---|---|
| 1 | file manager | `file_tracker_item_collect_invalid_file` | `file_manager.c:11981,11985,11994` | tracker 페이지 WRITE 래치(`file_tracker_map`) 아래에서 `unordered_set::insert` 와 `unordered_map::emplace` 를 호출한다. |
| 2 | file manager | `file_tracker_item_dump_file` | `file_manager.c:11804,11808` | tracker 페이지 READ 래치와 file header fix 아래에서 `unordered_set::insert` 를 호출한다. |
| 3 | backup | `fileio_start_backup_thread` | `file_io_backup.c:2080-2081` | 데이터 볼륨 백업(`backup_in_progress`) 중에 `std::bind` → `std::function` 으로 task 를 만든다. `new` 의 NULL 은 검사하지 않는다. reader 일부가 이미 시작되었다면 write 쪽 없이 고립된다. |
| 4 | restore | `fileio_restore_volume` | `file_io_backup.c:4405-4407` | `std::map` 과 `std::string` 을 할당한다. 실패하면 restoredb 가 일부만 복원된 볼륨을 남기고 abort 된다. |

### 공통 helper (구현 후보)

- `cubmem::catch_alloc_error (f)`: `f` 가 던진 `std::bad_alloc`, `cubmem::bad_block_alloc`, `std::length_error` 를 `er_set` 과 `ER_OUT_OF_VIRTUAL_MEMORY` 로 바꾼다. 할당이 아닌 예외는 잡지 않는다.
- `cubmem::new_nothrow<T> (...)`: 빌드 모드와 관계없이 실패하면 NULL 을 반환하고 에러를 설정한다.
- `src/AGENTS.md` 의 예외 경계 규칙에 helper 사용법과 "래치 구간에서는 할당하지 않는다"를 추가한다.

### 구현과 검증 현황

PR [CUBRID/cubrid#9305](https://github.com/CUBRID/cubrid/pull/9305) (Draft) 에 구현이 있다.

**구현 내용**

- **1, 2:** helper 로 감싸 에러코드를 반환한다. 그러면 `file_tracker_map` 의 종료 경로가 tracker 페이지를 해제한다.
- **3:** reader task 를 모두 먼저 만들고 NULL 을 검사한 뒤에 시작한다. task 는 포인터 하나를 캡처한 lambda 로 만들어 `std::function` 이 별도로 할당하지 않게 한다.
- **4:** 실패하면 기존 `error` 경로로 정리한다.
- **목록 조회 에러 전달:** 2번이 에러를 반환해도 `cleanfiledb` 기본 모드와 `-l` 은 그 에러를 버리고 잘린 목록을 출력한 뒤 종료 코드 0 으로 끝났다(서버 `sfile_tracker_dump_file_list`, 유틸리티 `util_cs.c`). 서버는 이제 잘린 목록 대신 에러를 보내고, 유틸리티는 에러를 출력하고 실패로 끝난다(PR 리뷰 반영).
- **장애 주입 코드(debug 빌드 전용):** 200005 는 tracker 순회의 set 삽입에서 `std::bad_alloc` 을 던지고, 100103 은 마지막 백업 reader task 할당을 실패시킨다.

**검증 결과**

- debug 빌드에서 server/SA/CS 를 빌드하고 설치했다. 바뀐 소스 파일은 release 플래그(`-O2 -DNDEBUG -Werror`)로 해당 모드(SERVER/SA/CS) 컴파일 검사를 통과했다.
- helper 단위 테스트(Catch2 `unit_tests/alloc_error`)는 12개 케이스가 모두 통과했다.
- 장애 주입 결과는 다음과 같다.
  - 200005 를 켜고 `cleanfiledb` 기본 모드를 실행하면 `Out of virtual memory` 를 출력하고 실패한다.
  - 200005 를 켜고 `cleanfiledb -c` 를 실행하면 `Out of virtual memory` 로 실패한다. 서버는 유지되고, 직후 테이블과 인덱스 생성이 바로 성공한다(tracker 래치가 해제됨).
  - 100103 을 켜고 `backupdb -t 3` 을 실행하면 같은 오류로 실패한다. 서버는 유지되고, 이후 백업과 `restoredb` 가 모두 정상이다.
  - core 는 생기지 않았다.

### 범위 밖

- 백업 task 를 넣을 때(`push_task`) worker pool 내부의 `std::deque` 가 할당할 수 있다. 이는 cubthread 소관이라 [CBRD-29121](https://jira.cubrid.org/browse/CBRD-29121) 에서 다룬다.
- tracker 순회 중 `file_is_valid_heap_file` → `heap_get_class_record` 가 class 레코드에 따라 scan cache 영역을 할당할 수 있다. heap 경로의 문제라 [CBRD-29116](https://jira.cubrid.org/browse/CBRD-29116) 에서 다룬다.
- TDE 키 파일 백업 오류를 무시하는 기존 결함(`log_page_buffer.c`)은 이 변경으로 메모리 부족에서도 드러난다. [CBRD-29131](https://jira.cubrid.org/browse/CBRD-29131) 에서 다룬다.

### Acceptance Criteria

- 위 4곳에서 할당이 실패하면 서버가 abort 하지 않고 `ER_OUT_OF_VIRTUAL_MEMORY` 를 반환한다. 쥐고 있던 래치는 해제되고, 시작된 reader 는 남지 않는다.
- SERVER_MODE 와 SA_MODE 빌드에서 동작이 같다.
- 장애 주입 테스트와 helper 단위 테스트가 통과한다.
- CUBRID GitHub Actions CI 가 통과한다.

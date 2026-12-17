# [log] postpone 기록, 수정 class 목록, system worker 할당이 페이지 fix 와 sysop 안에서 예외를 던지지 않게 한다

**한 줄 요약**: C++ 예외 전수조사 Epic(CBRD-29093)의 log 모듈 Sub-task 다. storage 는 페이지를 fix 하거나 sysop 을 연 상태에서 log 함수 3개를 호출하는데, 이 함수들이 내부에서 C++ 컨테이너나 `new` 로 할당한다. 할당이 실패하면 예외가 storage 호출자를 거쳐 새어 나간다.

## Issue Triage

**이슈 수행 목적**: 아래 log 함수들이 메모리 부족을 만나면 예외 대신 에러코드를 반환하게 한다. 그러면 storage 호출자가 페이지와 sysop 을 정상 경로로 정리할 수 있다.

**이슈 수행 이유**:

- `log_append_postpone` 은 `log_postpone_cache::add_redo_data` 에서 버퍼를 키운다(`log_manager.c:3151` → `log_postpone_cache.cpp:110`). storage 호출자는 보통 페이지를 fix 하고 sysop 안에 있다.
- `log_add_to_modified_class_list` 는 트랜잭션의 수정 class 목록에 `emplace_front` 로 node 를 추가한다(`log_manager.c:5537` → `transaction_transient.cpp:71`).
- `entry::claim_system_worker` 는 `new log_system_tdes` 와 `systb_System_tdes` 삽입을 한다. 삽입은 `systb_Mutex` 아래에서 한다(`thread_entry.cpp:467-470`, `log_system_tran.cpp:44, 81-99`).

storage 쪽 catch 로는 해결할 수 없다. log 레코드 기록의 원자성은 log 모듈이 보장해야 하기 때문이다.

**영향**: 메모리 부족이 생기면 서버가 abort 한다. postpone 기록 도중에 실패하면 sysop 과 페이지 fix 가 정리되지 않은 채 끝난다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

Epic [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093) 의 공급원 모듈 Sub-task 다. 라인은 develop `b5d51de261` 기준이다.

### 대상

| # | 모듈 | 대상 함수 | 소스 위치 | storage 호출 상황 |
|---|---|---|---|---|
| 1 | log | `log_append_postpone` → `log_postpone_cache::add_redo_data` | `log_manager.c:3151`, `log_postpone_cache.cpp:110` | 페이지 fix, 대개 sysop 안. 로그 레코드 기록과 캐시 갱신 사이에서 실패할 수 있다. |
| 2 | transaction | `log_add_to_modified_class_list` | `log_manager.c:5537`, `transaction_transient.cpp:71` | heap 호출 `heap_file.c:30377` |
| 3 | thread/log | `entry::claim_system_worker` | `thread_entry.cpp:467-470`, `log_system_tran.cpp:44, 99` | heap `heap_file.c:25889`, btree `btree_load.c:8163`, vacuum `vacuum.c:805, 6392, 8965, 8992, 9290`, `dblink_2pc_daemon.c:398` |

### 확인할 점

- 1번: postpone cache 는 최적화다. 캐시 갱신에 실패해도 로그 레코드만 남기면 정확성이 유지되는지 확인한다. 유지된다면 캐시를 끄는 방식으로 처리할 수 있다.
- 3번: system worker 를 만들지 못했을 때 vacuum, dblink 2PC 호출자의 처리 경로를 확인한다.

### Acceptance Criteria

- 위 3개 함수가 할당 실패 시 예외 대신 에러코드를 반환하거나, 할당하지 않게 바뀐다. 호출자는 그 결과를 처리한다.
- 1번이 실패해도 로그와 복구의 정확성이 유지된다.
- 장애 주입 테스트가 있다.
- CUBRID GitHub Actions CI 가 통과한다.

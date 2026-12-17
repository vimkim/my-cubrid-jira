# [storage] 부트 경로와 잔여 지점에서 검사하지 않는 할당과 예외 경계를 정리한다

**한 줄 요약**: C++ 예외 전수조사 Epic(CBRD-29093)의 storage 잔여 Sub-task 다. 다른 storage Sub-task 에 묶이지 않은 지점을 정리한다. 부트 경로의 검사하지 않는 `new`, `multi_index_unique_stats` 의 에러 채널, debug 빌드의 resource tracker, 아직 조사하지 않은 internal LOB 파일이 대상이다.

## Issue Triage

**이슈 수행 목적**: storage 에서 남은 할당 실패 지점을 처리하거나, 처리하지 않는 근거를 남긴다. 그러면 1차 storage 범위를 닫을 수 있다.

**이슈 수행 이유**: 아래 지점은 우선순위가 낮다. 대부분 부트 경로이거나, 실제로 도달하기 어렵거나, debug 빌드에만 있다. 그래도 Epic 의 완료 조건(R1/R2 는 처리, 나머지는 근거 기록)을 채우려면 정리가 필요하다.

- 부트 경로의 `new` 는 서버 모드에서 NULL 을 반환하는데 검사하지 않는다. 그러면 SIGSEGV 로 이어진다.
- debug 빌드의 resource tracker 는 페이지 래치를 잡은 뒤 `std::map` 에 삽입한다. 그래서 debug 빌드에서 하는 OOM 테스트 결과를 왜곡할 수 있다.

**영향**: 메모리가 부족한 상태에서 서버를 시작하면 원인을 알 수 없는 SIGSEGV 로 끝날 수 있다. debug 빌드의 장애 주입 테스트가 실제 결함이 아닌 tracker 에서 실패할 수 있다. 운영 중 정상 상황의 동작은 바뀌지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

Epic [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093) 의 storage Sub-task 중 잔여 항목을 맡는다. 라인은 develop `b5d51de261` 기준이다.

### 대상

| # | 모듈 | 대상 함수 | 소스 위치 | 근거 |
|---|---|---|---|---|
| 1 | page buffer | `pgbuf_initialize` | `page_buffer.c:1856-1912` | NULL 분기에서 `ASSERT_ERROR ()` 를 부르는데 `cub_alloc` 이 에러를 세우지 않는다. 그래서 debug 빌드에서 assert 가 실패한다. |
| 2 | page buffer | `pgbuf_*_daemon_init` 4곳 | `page_buffer.c:18619, 18637, 18661, 18678-18687` | 부트 경로의 `new` 결과를 검사하지 않는다. |
| 3 | DWB | `dwb_flush_block_daemon_init`, `dwb_file_sync_helper_daemon_init` | `double_write_buffer.cpp:4113, 4127` | 2번과 같다. |
| 4 | btree | `multi_index_unique_stats` | `btree_unique.cpp:171, 178, 203, 236, 243` (heap 호출 `heap_file.c:8079`) | `std::map::operator[]` 에 에러를 전할 API 가 없다. 다른 호출자(`locator_sr.c`, `query_executor.c`, `log_tran_table.c`)가 페이지나 락을 쥐고 있는지는 아직 확인하지 않았다. |
| 5 | page buffer | debug resource tracker | `page_buffer.c:2592-2594`, `resource_tracker.hpp:235-236` | `!NDEBUG` 빌드에서만 있는 코드다. `pgbuf_fix` 가 래치를 잡은 뒤 `std::map::emplace` 를 호출한다. |
| 6 | heap OOS | `heap_oos_expand_record_with` | `heap_oos.cpp:999-1056` | `std::bad_alloc` 만 catch 하고, fetch 결과가 비었는지 검사하지 않는다. 할당 실패가 아닌 논리 예외(R4)다. |
| 7 | internal LOB | `src/storage/internal_lob_*` 5개 파일 | 약 3.3k 줄 | 1차 조사 뒤에 추가된 파일이다. try/catch 가 7곳, 할당 지점이 약 18곳 있다. 아직 조사하지 않았다. |
| 8 | page buffer | `pgbuf_get_victim_from_lru_list` | `page_buffer.c:10422` | `lru_list->mutex` 를 쥔 채 `wakeup` 을 호출한다. 실제로는 도달하기 어렵다. 처리하지 않는다면 그 근거를 남긴다. |

### Acceptance Criteria

- 1-3번: 메모리가 부족하면 부트가 에러와 함께 실패하고, SIGSEGV 나 assert 실패는 나지 않는다.
- 4번: 페이지나 락을 쥔 호출자가 있는지 확인하고, 있다면 에러를 반환하는 진입점을 둔다.
- 5번: debug 빌드에서 tracker 할당이 실패해도 래치가 누수되지 않는다.
- 6-8번: 처리하거나, 처리하지 않는 근거를 이 이슈에 기록한다. 7번은 조사 결과를 첨부한다.
- CUBRID GitHub Actions CI 가 통과한다.

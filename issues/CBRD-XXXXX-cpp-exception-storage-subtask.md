# [storage] 페이지 래치와 복구 경로에서 C++ 예외가 C 에러코드 경계를 넘는 지점을 정비한다 (1차)

**한 줄 요약**: C++ 예외 전수조사 Epic(CBRD-29093)의 1차 Sub-task 다. `src/storage` 조사에서 확인한 R1 16건과 R2 7건을 정비한다. R1 은 페이지 래치, mutex, LOG_CS, 복구 postpone, worker task 진입점에서 예외가 날 수 있는 지점이고, R2 는 catch 없이 C 경계로 새어 나가는 지점이다. 공통 변환 helper 와 할당 실패 주입 테스트도 함께 마련한다.

## Issue Triage

**이슈 수행 목적**: `src/storage` 에서 `std::bad_alloc` 등 C++ 예외가 에러코드 계약 함수 밖으로 나가지 않게 한다. 메모리 부족 시 서버 abort, 래치 누수, use-after-free 대신 해당 요청이 `ER_OUT_OF_VIRTUAL_MEMORY` 로 끝나게 한다.

**이슈 수행 이유**: develop `ee957d8b63` 의 `src/storage` 80개 파일을 조사한 결과, 예외를 받는 상위 처리가 없는 상태에서 R1 16건과 R2 7건이 확인되었다. R1 은 래치, fix, 락, mutex, 시스템 오퍼레이션, 복구 경로, worker 진입점을 쥔 채 예외가 날 수 있는 지점이고, R2 는 catch 없이 C 경계로 새어 나가는 지점이다. 그중 file tracker 는 WRITE 래치가 누수되면 이후 파일 생성과 삭제가 모두 멈춘다. 백업 경로는 LOG_CS 를 쥔 상태다.

**영향**: 메모리 부족이 발생하면 서버가 abort 되어 모든 세션이 끊기고 crash recovery 를 거친다. 커밋 postpone 이나 restart recovery 중이면 복구가 중간에 실패한다. 예외가 C 프레임을 통과하면서 래치나 mutex 를 풀지 않으면 abort 전에 다른 스레드가 영구히 대기할 수 있다. 메모리 부족이 아닌 정상 상황의 동작은 바뀌지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 조사에서 제안한 방향은 다음과 같다(ANALYSIS 후보). 래치 구간에서는 할당을 구간 밖으로 옮기거나 없앤다. 에러코드 경계에서는 공통 helper 로 변환한다. `new` 는 NULL 검사와 catch 를 함께 적용한다. 병렬 dispatch 는 할당하지 않는 lambda, NULL 검사, 실패 시 대기로 바꾼다.

---

## Description

C++ 예외 전수조사 Epic [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093) 의 1차 범위로 `src/storage` 만 다룬다. 서버의 예외 처리 현황과 단계 구성은 Epic 을 따른다. 판정 기준은 다음과 같다.

- **R1**: 페이지 fix/래치, 락, critical section, mutex, 시스템 오퍼레이션을 쥔 채, 또는 복구/postpone/vacuum/worker task 진입점에서 예외가 날 수 있다.
- **R2**: 자원은 쥐지 않았지만 catch 없이 에러코드 계약 함수 밖으로 예외가 나간다.

라인은 develop `ee957d8b63` 기준이다.

### R1 (16건)

| # | 모듈 | 대상 함수 | 소스 위치 | 근거 |
|---|---|---|---|---|
| 1 | file manager | `file_tracker_item_collect_invalid_file` | `file_manager.c:11972,11976,11985` | `unordered_set::insert` 와 `unordered_map::emplace` 를 file tracker 페이지 WRITE 래치(12116) 아래에서 호출한다. |
| 2 | file manager | `file_tracker_item_dump_file` | `file_manager.c:11796,11800` | `unordered_set::insert` 를 tracker 페이지 READ 래치와 file header fix 아래에서 호출한다. |
| 3 | backup | `fileio_start_backup_thread` | `file_io_backup.c:2080-2081` | LOG_CS 를 쥔 채 `std::bind` → `std::function`, `push_task` 를 호출한다. `new` 의 NULL 은 검사하지 않는다. |
| 4 | heap | `heap_scancache::alloc_area` | `heap_file.c:36207-36234` | 페이지를 fix 한 상태에서 lazy 할당하고, allocator 생성자가 `std::function` 을 할당한다. |
| 5 | heap | `heap_get_capacity_parallel` | `heap_file.c:11654-11716` | worker 예약 뒤 vector 할당과 `push_task` 를 한다. 일부 task 가 이미 실행 중이다. |
| 6 | heap (recovery) | `heap_unpack_append_pages_log_data` | `heap_file.c:36579,36586` | 복구 postpone 함수(`heap_rv_postpone_*`)에서 `std::vector` 를 할당한다. |
| 7 | bestspace | `bestspace` 생성자 (`bestspace_registry::create`) | `bestspace.cpp:1452,1487` | heap header 페이지 WRITE 래치 아래에서 `std::deque<shard>` 의 aligned 할당을 한다. |
| 8 | bestspace | `bestspace_registry::find_from_global` | `bestspace.cpp:2455` | 래치나 vacuum 시스템 오퍼레이션 아래에서 `new registry_entry` 를 한다(SA 에서는 throw, 서버에서는 NULL 역참조). |
| 9 | external sort | `sort_merge_queue_try_dispatch` | `external_sort.c:7949` | `qctx->mtx` 를 쥔 채 `new callable_task(std::bind(...))` 를 한다. worker 콜백에서도 호출된다. |
| 10 | btree sort | `BTSORT_EXECUTE_PARALLEL` (`btree_sort`, `btsort_px_construct_index_leaf`) | `btree_sort.c:119-127`, 사용 1215/4732 | 일부 task 를 이미 띄운 뒤 할당이 실패하면 대기 없이 unwind 해 use-after-free 나 무한 대기가 된다. |
| 11 | external sort | `SORT_EXECUTE_PARALLEL` (`sort_listfile`, `sort_merge_run_for_parallel`) | `external_sort.c:4147,8063` | 10번과 같은 패턴이다. 매크로는 `src/query/parallel/px_sort.h` 에 있다. |
| 12 | btree load | `online_index_builder` | `btree_load.c:7982-8101`, `btree.c:42403` | `new` 의 NULL 을 검사하지 않고, 예외가 나면 반드시 해야 하는 SCH_M 승격을 건너뛴다. |
| 13 | btree load | `index_builder_loader_task::execute` (`btree_insert_list::prepare_list`) | `btree.c:42488-42491` | worker task 진입점에서 `push_back` 을 한다. 예외가 나면 `std::terminate` 다. |
| 14 | btree load | `bt_load_log_page` | `btree_load.c:2802` | 페이지 WRITE 래치 아래에서 `er_stack_push()` 를 호출한다(매 push 마다 할당). |
| 15 | btree load | `xbtree_load_online_index` | `btree_load.c:7844` | `er_stack_push()` 가 실패하면 SCH_M 승격과 대기 설정 복구를 건너뛴다. |
| 16 | btree | `btree_capacity_run_workers` | `btree.c:10447` | root 페이지 READ 래치 아래에서 `push_task` 를 호출한다(deque 할당). |

### R2 (7건)

| # | 모듈 | 대상 함수 | 소스 위치 | 근거 |
|---|---|---|---|---|
| 17 | heap | `heap_scancache_start_modify` | `heap_file.c:7975-7981` | delete 직후 `new` 해서, 실패하면 dangling 포인터(이중 delete)가 남는다. `std::map` insert 가 throw 하면 classrepr 이 누수된다. |
| 18 | heap | `heap_attrinfo_transform_to_disk` 외 2개 래퍼 | `heap_file.c:16341,16361,16379` | catch 는 `heap_attrinfo_prepare_record` 경로에만 있다. |
| 19 | heap | `record_descriptor` resize 계열 | `record_descriptor.cpp:46-343` | void 반환이라 C 호출자에게 에러를 전할 수 없다. |
| 20 | btree sort | `btsort_start_parallelism` | `btree_sort.c:2050-2114` | `ftab_set` 과 vector 를 할당한다. 실패하면 예약 worker 와 backup gate 가 누수된다. |
| 21 | btree sort | `btsort_get_num_data_sectors` | `btree_sort.c:5098` | `er_stack_push()` 를 호출한다. |
| 22 | btree | `multi_index_unique_stats` | `btree_unique.cpp:171-243` | `std::map::operator[]` 에 에러 API 가 없다. |
| 23 | restore | `fileio_restore_volume` | `file_io_backup.c:4385-4407` | `std::map` 과 `std::string` 을 할당한다. 실패하면 restoredb 가 일부만 복구된 볼륨을 남긴다. |

### 함께 정리할 메모리 부족 결함 (예외 아님)

noexcept `new` 의 NULL 반환을 검사하지 않는 곳이 있다. 이 NULL 역참조는 catch 로 막을 수 없으므로 같은 PR 단위에서 함께 고친다.

- `page_buffer.c` 데몬 init 4곳, `double_write_buffer.cpp` 2곳
- `file_io_backup.c:2081`, `btree_load.c:8071`
- `heap_file.c:7976, 36211, 24976-24977`, `bestspace.cpp:2455`
- 병렬 dispatch 매크로 사용처

### 범위 밖 (Epic 의 다른 Sub-task 에 의존)

- 14, 15, 21번의 근본 원인은 error manager 의 `er_stack_push` 가 할당하는 데 있다. 따라서 base 모듈 수정에 의존한다.
- 9~13, 16번은 cubthread `push_task` 의 할당과 worker `execute()` 의 catch 부재에 영향을 받는다. 11번 매크로는 `src/query/parallel` 에 있다. storage 쪽 dispatch 를 고치고, 공급원 수정은 별도 Sub-task 와 조율한다.
- 22번 `multi_index_unique_stats` 의 호출자(`locator_sr.c`, `query_executor.c`, `log_tran_table.c`)가 쥔 자원 판단은 2차 범위다.

### PR 분할 제안 (ANALYSIS 후보)

| PR | 범위 | 포함 항목 |
|---|---|---|
| P0 | 공통 변환 helper(`bad_alloc` → `er_set` 과 에러코드), dual-mode `new` helper, 할당 실패 주입 seam | - |
| P1 | file tracker, backup/restore | 1, 2, 3, 23 |
| P2 | heap | 4, 5, 6, 17, 18, 19 |
| P3 | bestspace | 7, 8 |
| P4 | 병렬 정렬과 index build dispatch | 9~13, 16, 20 |
| P5 | 남은 R2/R3, NULL 미검사 `new`, 부트 경로 | 22 외 |

### Acceptance Criteria

- R1 16건과 R2 7건이 각각 처리되거나, 범위 밖으로 넘긴 근거가 기록된다.
- 처리한 경계마다 할당 실패를 주입하는 테스트가 있고, 서버가 abort 없이 해당 요청을 `ER_OUT_OF_VIRTUAL_MEMORY` 로 끝낸다. 래치와 mutex 는 정상적으로 해제된다.
- SERVER_MODE 와 SA_MODE 빌드 모두에서 위 동작이 같다.
- CUBRID GitHub Actions CI 가 통과한다.

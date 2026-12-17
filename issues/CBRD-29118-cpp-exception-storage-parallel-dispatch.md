# [storage][parallel] 병렬 정렬, 인덱스 빌드, heap 용량 조회의 task 생성이 할당 실패로 worker 와 mutex 를 남기지 않게 한다

**한 줄 요약**: C++ 예외 전수조사 Epic(CBRD-29093)의 병렬 dispatch Sub-task 다. storage 의 병렬 경로 8곳은 worker 를 예약한 뒤에 task 를 만들고 push 하는데, 이때 할당이 실패할 수 있다. 실패해도 이미 시작한 task 를 기다리고 에러를 반환하게 한다.

## Issue Triage

**이슈 수행 목적**: 병렬 external sort, 병렬 인덱스 생성(btree_sort, online index builder), btree/heap 용량 조회가 task 할당에 실패해도 다음 상태가 되게 한다.

- 이미 시작한 worker 가 끝날 때까지 기다린 뒤 `ER_OUT_OF_VIRTUAL_MEMORY` 를 반환한다.
- 예약한 worker, mutex, 백업 gate, 반드시 해야 하는 SCH_M 승격이 정상 경로대로 처리된다.

**이슈 수행 이유**: 다음 경로들이 `new callable_task (std::bind (...))` 로 task 를 만든다. 이 호출은 `std::bind` 의 heap 할당 때문에 throw 할 수 있고, NULL 은 검사하지 않는다. 그 뒤의 `push_task` 와 `std::vector`/`ftab_set` 할당도 throw 할 수 있다.

- 실패 시점에 이미 실행 중인 worker 가 호출자 stack 의 변수(mutex, cond, context, atomic)를 쓰고 있다.
- 예외가 나면 호출자 frame 이 사라지므로 use-after-free 가 생긴다.
- 예약한 worker 는 반납되지 않는다.

**영향**:

- 서버 abort 나 hang 이 생긴다.
- external sort 경로에서는 `qctx->mtx` 를 쥔 채 실패하면 mutex 가 누수되어 데드락이 난다.
- online index 경로에서는 SCH_M 승격을 건너뛰어 인덱스 상태가 불일치할 수 있다.
- 정상 상황의 동작은 바뀌지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 공통 dispatch helper 를 두는 후보를 Description 에 적었다.

---

## Description

Epic [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093) 의 storage Sub-task 중 병렬 task dispatch 를 맡는다. 라인은 develop `b5d51de261` 기준이다.

worker pool 자체의 enqueue 할당과 worker 진입점의 catch 부재는 cubthread Sub-task [CBRD-29121](https://jira.cubrid.org/browse/CBRD-29121) 에서 다룬다. 이 Sub-task 는 storage 호출자 쪽 정리를 맡는다. `px_sort.h` 의 매크로는 `src/query/parallel` 소유지만 3번 경로를 고치려면 필요하므로 여기 포함한다.

[CBRD-28999](https://jira.cubrid.org/browse/CBRD-28999) (Open) 가 병렬 CREATE INDEX, 병렬 외부 정렬, heap 용량 조회의 worker 예약 API 를 통합한다. 이 Sub-task 의 대상 코드와 겹치므로 순서와 범위를 조율한다.

### 대상

| # | 모듈 | 대상 함수 | 소스 위치 | 근거 |
|---|---|---|---|---|
| 1 | external sort | `sort_merge_queue_try_dispatch` | `external_sort.c:7949-7952` | `qctx->mtx` 를 쥐고 `in_flight` 를 올린 뒤 task 를 `new` 한다. |
| 2 | btree sort | `btree_sort.c` dispatch 매크로 | `btree_sort.c:119-127` (사용 1215, 4732) | 이미 시작한 worker 가 stack 의 mutex/cond 와 `px_sort_param` 을 쓴다. 4732 경로에서는 shard worker 가 `btree_load.c:3303` 에서 영원히 기다린다. |
| 3 | external sort | `SORT_EXECUTE_PARALLEL` | `px_sort.h:41-49`, `external_sort.c:4147, 8063` | 1번과 같은 생성 방식이다. 예약 worker 와 임시 파일이 누수된다. |
| 4 | online index | `online_index_builder` | `btree_load.c:7985, 8074-8080, 8104`, `btree.c:42465, 42468` | `new index_builder_loader_task` 의 NULL 을 검사하지 않는다. 예외가 나면 SCH_M 승격(7835-7883)을 건너뛴다. |
| 5 | online index | `index_builder_loader_task::execute` | `btree_load.c:8256`, `btree.c:42555` | worker 진입점 안의 `push_back` 이다. catch 가 없어 `std::terminate` 가 난다. |
| 6 | btree | `btree_capacity_run_workers` | `btree.c:10498, 10508` (wait 10516) | root 페이지 READ 래치(10642-10773)를 쥔 채 `push_task` 를 부른다. |
| 7 | btree sort | `btsort_start_parallelism` | `btree_sort.c:2050, 2095, 2097, 2114` | worker 를 예약한(2026) 뒤에 `ftab_set` 과 vector 를 할당한다. |
| 8 | heap | `heap_get_capacity_parallel` | `heap_file.c:11753, 11782, 11785-11786, 11815` | worker 를 예약한(11722) 뒤에 할당한다. 이미 push 한 task 가 stack vector 를 쓴다. |

### 처리 후보 (ANALYSIS 에서 확정)

- 공통 dispatch helper 를 둔다.
  - task 는 포인터 하나를 캡처한 lambda 로 만든다. 그러면 `std::function` 이 별도로 할당하지 않는다.
  - NULL 을 검사한다.
  - push 가 실패하면 이미 push 한 task 를 기다린 뒤 에러를 반환한다.
- 참조 구현으로는 `btree_capacity_run_workers` 의 NULL 검사 구조와 CBRD-29094 의 백업 reader task 처리(모두 만든 뒤 push)가 있다.
- vector 와 `ftab_set` 은 worker 를 예약하기 전에 할당한다.
- 5번 worker 진입점은 main 쪽에서 미리 reserve 하거나, catch 한 뒤 에러 플래그를 세우고 완료 카운트를 올린다.

### Acceptance Criteria

- 각 경로에서 task 생성이나 push 가 실패해도 다음이 지켜진다.
  - 이미 시작한 worker 를 기다린다.
  - mutex, 예약 worker, 백업 gate 를 반납한다.
  - `ER_OUT_OF_VIRTUAL_MEMORY` 를 반환한다.
- online index 빌드가 실패해도 SCH_M 승격과 정리 경로를 탄다.
- 처리한 경계마다 장애 주입 테스트가 있다.
- CUBRID GitHub Actions CI 가 통과한다.

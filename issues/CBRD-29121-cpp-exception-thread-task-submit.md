# [thread] worker pool 의 task 제출과 실행이 할당 실패를 예외로 내보내지 않게 한다

**한 줄 요약**: C++ 예외 전수조사 Epic(CBRD-29093)의 cubthread Sub-task 다. 문제는 세 가지다. `push_task` 가 내부 `std::deque` 를 키울 때 throw 할 수 있다. px worker manager 가 push 실패를 되돌리지 않는다. worker 의 task 실행에는 catch 가 없다. 그래서 모든 병렬 경로가 공통으로 위험하다. 공급원인 thread 모듈에서 이 문제를 정리한다.

## Issue Triage

**이슈 수행 목적**: 다음 두 가지를 보장한다.

- task 를 제출하다 실패하면 호출자가 에러코드로 알 수 있다.
- task 안에서 빠져나온 예외가 worker thread 를 `std::terminate` 로 끝내지 않는다.

**이슈 수행 이유**:

- `core_impl::execute_task` 는 `m_core_mutex` 를 쥔 채 `m_task_queue.push_back` 를 호출한다(`thread_worker_pool_impl.hpp:1127-1165`). deque 가 커지면 할당하는데, 이 함수는 `void` 를 반환하므로 실패를 알릴 방법이 없다.
- px `worker_manager::push_task` 는 `m_active_tasks` 를 먼저 올린 뒤 push 한다(`px_worker_manager.cpp:116-122`). push 가 throw 하면 이 카운트가 내려가지 않는다. 그러면 `wait_workers` (107-113)가 영원히 돈다.
- worker 의 `execute_current_task` (`thread_worker_pool_impl.hpp:1853-1873`)에는 catch 가 없다.

storage 의 병렬 경로([CBRD-29118](https://jira.cubrid.org/browse/CBRD-29118))를 호출자 쪽에서 정리해도, 이 공급원이 남으면 완전히 막을 수 없다.

**영향**: 병렬 정렬, 병렬 인덱스 빌드, 백업, 용량 조회 등 모든 병렬 경로에서, 메모리가 부족하면 서버 abort 나 hang 이 생긴다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

Epic [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093) 의 공급원 모듈 Sub-task 다. 라인은 develop `b5d51de261` 기준이다. 관련 storage Sub-task 는 병렬 dispatch [CBRD-29118](https://jira.cubrid.org/browse/CBRD-29118) 와 [CBRD-29094](https://jira.cubrid.org/browse/CBRD-29094) (백업 reader task)다.

### 대상

| # | 모듈 | 대상 함수 | 소스 위치 | 근거 |
|---|---|---|---|---|
| 1 | cubthread | `core_impl::execute_task` | `thread_worker_pool_impl.hpp:1127-1165` (`push_back` 1134, 1145, 1165) | mutex 는 `unique_lock` 이라 해제된다. 하지만 제출 실패를 반환할 채널이 없고, task 의 소유권이 정해지지 않는다. |
| 2 | px | `worker_manager::push_task` | `px_worker_manager.cpp:116-122` | 카운트를 올린 뒤 push 하고, 실패하면 되돌리지 않는다. |
| 3 | cubthread | `worker_impl::execute_current_task` | `thread_worker_pool_impl.hpp:1853-1873` | task 실행 중 빠져나온 예외를 받는 곳이 없다. |

### 관련 이슈

- [CBRD-26412](https://jira.cubrid.org/browse/CBRD-26412) (Closed): worker pool 의 `new` 를 `std::nothrow` 와 NULL 검사로 바꾼 작업이다. 이 Sub-task 의 대상인 queue 할당, 카운트, 진입점 catch 는 다루지 않았다.
- [CBRD-28999](https://jira.cubrid.org/browse/CBRD-28999) (Open): 공용 병렬 런타임(`px_worker_manager`, `px_task_manager`, MPMC queue)을 재구성하는 작업이다. 2번 대상 코드가 바뀔 수 있으므로 순서와 범위를 조율한다.

### 처리 후보 (ANALYSIS 에서 확정)

- `push_task` 가 실패를 반환하는 API 를 추가한다(실패 시 task 소유권은 호출자에게 남긴다). 또는 queue 를 미리 확보한다.
- px `push_task` 는 실패하면 카운트를 되돌린다.
- worker 진입점에서는 예외를 catch 하고 server error log 에 기록한 뒤 task 를 retire 한다. 이 catch 는 진단용 안전망이다. 각 task 는 여전히 자기 예외를 처리해야 한다.

### Acceptance Criteria

- task 제출 실패를 호출자가 에러코드로 받는다. 이때 이미 올린 카운트나 예약은 되돌려진다.
- task 에서 빠져나온 예외가 worker thread 를 `std::terminate` 로 끝내지 않는다.
- 장애 주입 테스트로 제출 실패와 task 예외를 재현할 수 있다.
- CUBRID GitHub Actions CI 가 통과한다.

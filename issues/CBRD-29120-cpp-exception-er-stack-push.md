# [error manager] er_stack_push 가 래치를 쥔 호출자에게 std::bad_alloc 을 던지지 않게 한다

**한 줄 요약**: C++ 예외 전수조사 Epic(CBRD-29093)의 error manager Sub-task 다. `er_stack_push` 는 호출될 때마다 `std::stack` 에 node 를 할당하므로 할당 실패가 예외로 나갈 수 있다. 엔진 전체 123곳에서 호출되므로 호출자마다 catch 를 두는 대신, 공급원인 이 함수 자체가 예외를 던지지 않게 한다.

## Issue Triage

**이슈 수행 목적**: `er_stack_push` 와 `er_stack_pop` 이 메모리 부족 상황에서도 예외를 던지지 않게 한다. 그래서 래치를 쥔 호출자가 안전하게 에러 스택을 쓸 수 있게 한다.

**이슈 수행 이유**: 다음 이유로 호출자 쪽 catch 로는 해결할 수 없다.

- `er_stack_push` 는 `context::push_error_stack` 에서 `std::stack<er_message>::emplace` 를 호출한다(`error_context.cpp:278-281`). 기본 container 가 `std::deque` 라서 push 할 때 node 를 할당할 수 있다.
- 이 함수는 C 함수처럼 보이므로 호출자 누구도 예외를 예상하지 않는다.
- storage 에서는 페이지 WRITE 래치를 쥔 채 호출하는 곳(`bt_load_log_page`)과 반드시 이어서 해야 하는 처리 앞에서 호출하는 곳(`xbtree_load_online_index`)이 있다.

**영향**: 메모리가 부족할 때 에러를 보고하는 경로 자체가 서버를 abort 시킨다. 래치나 락을 쥔 채 abort 하므로 모든 세션이 끊긴다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

Epic [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093) 의 공급원 모듈 Sub-task 다. 라인은 develop `b5d51de261` 기준이다.

### 현재 구조

- `er_stack_push` (`error_manager.c:2407-2413`) → `context::push_error_stack` (`error_context.cpp:278-281`) → `m_stack.emplace ()`
- `m_stack` 은 `std::stack<er_message>` 다(`error_context.hpp:111`).
- 호출 지점은 `src/` 전체에서 123곳(주석, error_manager 자체 제외)이고, 그중 `src/storage` 가 35곳이다.

### storage 에서 확인한 위험 지점

이 지점들은 이 Sub-task 가 해결한다. 1번과 2번은 [CBRD-29118](https://jira.cubrid.org/browse/CBRD-29118) 의 online index 경로와 같은 함수 안에 있다.

| # | 대상 함수 | 소스 위치 | 쥔 자원 |
|---|---|---|---|
| 1 | `bt_load_log_page` | `btree_load.c:2802` | 페이지 WRITE 래치 |
| 2 | `xbtree_load_online_index` | `btree_load.c:7847` | wait/interrupt 설정을 바꾼 상태. 이어서 반드시 해야 하는 SCH_M 승격(7835-7883)을 건너뛴다. |
| 3 | `btsort_get_num_data_sectors` | `btree_sort.c:5098` | 병렬 인덱스 빌드 중 |

### 처리 후보 (ANALYSIS 에서 확정)

- 에러 스택의 깊이를 고정한 배열로 바꾸거나, 필요한 깊이를 미리 확보한다.
- push 할 node 를 할당하지 못하면 push 를 생략한다. 그리고 pop 이 짝을 맞출 수 있게 표시한다.

### Acceptance Criteria

- `er_stack_push` 와 `er_stack_pop` 은 어떤 상황에서도 예외를 던지지 않는다. push 하지 못한 경우에도 짝을 맞춘 pop 이 안전하다.
- 장애 주입 테스트로 push 할당 실패를 재현했을 때 호출자가 에러 상태를 잃지 않는다.
- CUBRID GitHub Actions CI 가 통과한다.

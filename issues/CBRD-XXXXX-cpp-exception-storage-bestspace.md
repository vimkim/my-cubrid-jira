# [storage][bestspace] heap 헤더 래치와 vacuum sysop 아래의 bestspace 할당이 C++ 예외로 새어 나가지 않게 한다

**한 줄 요약**: C++ 예외 전수조사 Epic(CBRD-29093)의 bestspace Sub-task 다. bestspace 는 래치를 쥔 상태에서 할당하는데, 실패하면 래치와 자료구조가 누수된다. 이 할당을 래치 밖으로 옮기거나, 실패를 에러코드로 바꾼다.

## Issue Triage

**이슈 수행 목적**: insert, update, delete 의 빈 공간 탐색과 vacuum 이 메모리 부족을 만나도 서버가 abort 하지 않게 한다. 래치도 남기지 않게 한다.

**이슈 수행 이유**: `bestspace_registry::create` 는 heap header 페이지에 WRITE 래치를 쥔 채 `std::deque` 를 할당한다. `find_from_global` 은 데이터 페이지 래치나 vacuum sysop 안에서 `new` 를 부른다. 이 `new` 는 SA/ASan 에서는 throw 하고, 서버에서는 NULL 을 반환하지만 아무도 검사하지 않는다. 서버에는 예외를 받는 상위 처리가 없다(CBRD-29093).

**영향**: 메모리 부족이 생기면 서버가 abort 하거나(예외), NULL 역참조로 SIGSEGV 가 난다(서버 모드). 결국 모든 세션이 끊긴다. vacuum sysop 안에서 실패하면 sysop 이 정리되지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 처리 후보는 Description 에 적었다.

---

## Description

Epic [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093) 의 storage Sub-task 중 heap 의 빈 공간 관리(bestspace)를 맡는다. 라인은 develop `b5d51de261` 기준이다. 공통 helper 는 CBRD-29094 에서 추가한다.

### 대상

| # | 모듈 | 대상 함수 | 소스 위치 | 근거 |
|---|---|---|---|---|
| 1 | bestspace | `bestspace_registry::create` → `bestspace::bestspace` | `bestspace.cpp:1452, 1487, 2061`, `bestspace.hpp:459` (호출 `heap_build_bestspace`, `heap_file.c:5103`) | `std::deque<shard>` 의 정렬 node 를 할당한다(모든 빌드에서 throw). 이때 heap header 페이지 WRITE 래치를 쥐고 있다(`heap_find_bestspace` 5134-5205, 통계 동기화 11155). update/relocation 경로에서는 home/forward 페이지도 쥐고 있다. |
| 2 | bestspace | `bestspace_registry::find_from_global` | `bestspace.cpp:2455, 2462-2463` | TLS 캐시용 `new registry_entry` 다. 호출자는 `heap_file.c:5144, 5187` (header 래치), `5397` (stripe mutex 와 페이지 래치), `6019, 6069` (페이지 래치), `6162` (vacuum sysop 4622-4769 안) 이다. |
| 3 | heap | `heap_bestspace_daemon_init` | `heap_file.c:26085-26086` | 부트 경로의 `new` 결과를 검사하지 않는다. 우선순위는 낮다. |

### 처리 후보 (ANALYSIS 에서 확정)

- **1:** deque 를 malloc 배열과 placement new 로 바꾼다. 최소안은 `create ()` 에서 catch 하고 `nullptr` 를 반환해, 호출자가 bestspace 없이 진행하게 하는 것이다.
- **2:** malloc 으로 할당하고, 실패하면 캐시 없이 반환한다. 이 캐시는 최적화일 뿐이다.
- **3:** NULL 을 검사하고 부트를 실패시킨다.

### Acceptance Criteria

- 1, 2번에서 할당이 실패해도 서버가 abort 하거나 SIGSEGV 로 죽지 않는다. 래치와 sysop 은 정상 경로대로 해제된다.
- 같은 실패가 SERVER_MODE 와 SA_MODE 에서 같은 결과를 낸다.
- 처리한 경계마다 장애 주입 테스트가 있다.
- CUBRID GitHub Actions CI 가 통과한다.

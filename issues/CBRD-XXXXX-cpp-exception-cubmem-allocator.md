# [cubmem] block allocator 가 할당 실패를 조용히 넘기지 않게 하고 record_descriptor 에 에러 채널을 둔다

**한 줄 요약**: C++ 예외 전수조사 Epic(CBRD-29093)의 메모리 allocator Sub-task 다. `cubmem` block allocator 3종은 할당에 실패해도 호출자에게 알리지 않는다. 그래서 `record_descriptor` 가 요청보다 작거나 NULL 인 블록 위에 memcpy 한다. 이런 실패는 catch 로 막을 수 없으므로, 실패를 알리는 채널을 만든다.

## Issue Triage

**이슈 수행 목적**: block allocator 의 할당 실패가 호출자에게 전달되게 한다. `record_descriptor` 를 쓰는 C 호출자가 그 실패를 에러코드로 받을 수 있게 한다.

**이슈 수행 이유**: 다음 allocator 는 실패를 호출자에게 알리지 않는다. 첫 할당이 실패하면 포인터는 NULL 인데 크기만 요청값으로 기록된다. 확장이 실패하면 예전 블록을 그대로 둔다. release 빌드에는 `assert` 가 없으므로, 이어지는 memcpy 가 NULL 에 쓰거나 블록 경계를 넘는다.

- `PRIVATE_BLOCK_ALLOCATOR` (`memory_private_allocator.cpp:34-61`)
- `CSTYLE_BLOCK_ALLOCATOR` (`mem_block.cpp:136`. `realloc` 결과로 포인터를 덮어쓴다)
- `HEAP_SCANCACHE_BLOCK_ALLOCATOR` (`heap_file.c:37302-37332`)

`record_descriptor` 는 `void` 를 반환하는 resize/set 계열이라 에러를 전할 채널이 없다. 같은 호출이 allocator 에 따라 예외(`cubmem::bad_block_alloc`)를 던지기도 하고 조용히 실패하기도 한다.

**영향**: 메모리 부족이 생기면 heap 메모리가 손상된다. 이후 원인을 알기 어려운 SIGSEGV 가 나거나, 잘못된 레코드가 기록될 수 있다. 같은 계열의 실제 결함이 [CBRD-28399](https://jira.cubrid.org/browse/CBRD-28399) 다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

Epic [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093) 의 공급원 모듈 Sub-task 다. 라인은 develop `b5d51de261` 기준이다.

### 대상

| # | 모듈 | 대상 | 소스 위치 | 근거 |
|---|---|---|---|---|
| 1 | cubmem | `PRIVATE_BLOCK_ALLOCATOR` | `memory_private_allocator.cpp:34-61` | 첫 할당이 실패해도 `dim` 을 요청 크기로 기록한다. 확장 `realloc` 이 실패하면 예전 블록을 그대로 두고 `assert (false)` 만 한다. |
| 2 | cubmem | `CSTYLE_BLOCK_ALLOCATOR` | `mem_block.cpp:128-139` | `malloc` 실패 시에도 `dim` 을 기록한다. `realloc` 이 실패하면 기존 포인터를 NULL 로 덮어써 누수와 NULL 역참조가 생긴다. 검사는 `assert` 뿐이다. |
| 3 | heap | `HEAP_SCANCACHE_BLOCK_ALLOCATOR` | `heap_file.c:37302-37332` | 1번과 같다. |
| 4 | cubmem | `private_allocator<T>` | `memory_private_allocator.hpp:225-228` | STL 컨테이너용 allocator 다. 실패 시 동작을 확인해야 한다. |
| 5 | storage | `record_descriptor` | `record_descriptor.cpp` (`set_recdes` 87, `get` 118, `resize_buffer` 151 등) | `void` API 라서 C 호출자에게 에러를 전할 수 없다. serial 경로는 페이지를 fix 한 채 PRIVATE allocator 로 사용한다. |

### 처리 후보 (ANALYSIS 에서 확정)

- allocator 는 실패하면 `cubmem::bad_block_alloc` 을 던지거나, 블록과 크기를 모두 바꾸지 않고 실패를 반환한다. 둘 중 하나로 통일한다.
- `record_descriptor` 에 `int` 를 반환하는 `try_*` API 를 추가하고, C 호출자를 옮긴다.

### Acceptance Criteria

- 세 block allocator 의 실패가 호출자에게 보인다. 요청보다 작은 블록이나 NULL 블록을 성공처럼 돌려주지 않는다.
- `record_descriptor` 의 C 호출자가 할당 실패를 에러코드로 받는다.
- 장애 주입 테스트가 있다.
- CUBRID GitHub Actions CI 가 통과한다.

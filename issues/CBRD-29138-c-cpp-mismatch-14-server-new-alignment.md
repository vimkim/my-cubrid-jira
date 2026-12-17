# [C/C++][메모리] 서버 빌드의 new 매크로가 alignas (64) 객체의 정렬을 지키지 않고, 생성자가 예외를 던지면 블록을 해제하지 않는다

**한 줄 요약**: 서버 빌드의 `#define new new(__FILE__, __LINE__)` (`memory_wrapper.hpp`)에는 `std::align_val_t` 를 받는 오버로드와 짝이 되는 placement `operator delete` 가 없다. 그래서 C++17 에서 `alignas (64)` 객체 6곳이 16바이트 정렬 메모리를 받고, 생성자가 예외를 던지면 블록이 새는 문제를 다루는 Sub-task 다.

## Issue Triage

**이슈 수행 목적**: 서버 빌드의 `new` 도 SA 빌드와 같은 C++ 규칙으로 동작하게 한다. 즉 `alignas` 로 선언한 정렬을 지키고, 생성자가 예외로 끝나면 할당한 블록을 해제하게 한다. 같은 문제가 새로 생기면 빌드에서 바로 드러나게 한다.

**이슈 수행 이유**: 서버 빌드의 `new` 매크로는 모든 `new T` 를 `operator new (size_t, const char *, int)` 를 부르는 placement new 로 바꾼다. C++17 에서 over-aligned 타입의 new-expression 은 먼저 `align_val_t` 인자가 붙은 할당 함수를 찾고, 없으면 정렬 인자가 없는 함수로 내려간다. 이때 컴파일러는 경고를 내지 않는다. placement 할당 함수와 짝이 되는 placement `operator delete` 가 없으면, 생성자가 예외를 던져도 할당 함수가 준 메모리를 해제하지 않는다. 2026-12-04 develop 에 반영된 hash join 변경([CBRD-28345](https://jira.cubrid.org/browse/CBRD-28345))이 처음으로 `alignas (64)` 객체를 이 매크로로 할당하면서 정렬 문제가 실제 코드에 생겼다.

**영향**: 지금 사용자에게 보이는 오동작은 확인하지 않았다. 서버 빌드에서만 병렬 hash join 의 lane 과 병렬 쿼리 큐가 64바이트가 아닌 16바이트 경계에 놓인다. 그래서 false sharing 을 막으려던 `alignas (64)` 의 의도가 서버에서만 깨지고, 성능 측정 결과가 SA 와 서버에서 다를 수 있다. C++ 표준으로는 정의되지 않은 동작이고, 빌드에 AVX 같은 SIMD 옵션을 넣거나 64바이트 정렬을 가정한 코드를 추가하면 정렬 예외로 crash 가 날 수 있다. 생성자 예외 시 누수는 메모리 부족 같은 드문 경로에서 블록 하나 크기로 생긴다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 코드에서 확인한 후보는 아래 "ANALYSIS 후보"에 적었다.

---

## Description

상위 Epic [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) (`[Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리`)의 Sub-task 14다. 서버 빌드의 `new` 키워드 매크로가 C++ 의 정렬 규칙과 placement delete 규칙을 따르지 않는 문제를 다룬다. 같은 매크로의 실패 방식(서버는 NULL 반환, SA/CS 는 `std::bad_alloc`)은 C++ 예외 Epic [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093) 에서 다룬다.

| # | 모듈 | 대상 함수 | 소스 위치 | 근거/검출 도구 |
|---|---|---|---|---|
| 1 | base (memory monitor), query (병렬 hash join, 병렬 쿼리) | `operator new (size_t, const char *, int)`, `hjoin_build_lane`, `hjoin_probe_exch_lane`, `parallel_query::thread_safe_queue` 의 new | `src/base/memory_wrapper.hpp:68-81`, `src/query/query_hash_join.c:3556,4632,6226,11427,11428`, `src/query/parallel/px_query_execute/px_query_executor.cpp:45` | `g++ -fdump-tree-original`, 정렬 오버로드를 `= delete` 로 선언한 probe 헤더로 서버 TU 340개를 `-fsyntax-only` 컴파일 |
| 2 | base, transaction, query | placement `operator delete` 부재, `lockfree::tran::table` 와 `thread_safe_queue` 생성자 | `src/base/memory_wrapper.hpp:68-81`, `src/base/memory_wrapper.cpp:173-240`, `src/transaction/log_prior_inflight.cpp:172`, `src/base/lockfree_transaction_table.cpp:37-48`, `src/query/query_hash_join.c:11427-11430` | `g++ -fdump-tree-gimple`, 코드 확인 |
| 3 | base | `memory_wrapper.hpp` 뒤에 오는 `<sstream>` | `src/base/memory_wrapper.hpp:81`, libstdc++ 11 `bits/locale_facets.tcc:62` 등 | `g++ -E` 로 전개 결과 확인 |

### 현재 구조

- `src/base/memory_wrapper.hpp:63` 의 `#if defined(SERVER_MODE) && !defined(CUB_ADDRESS_SANITIZER)` 아래에서 `:68` `operator new (size_t, const char *, const int) noexcept`, `:73` `operator new[]` 를 정의하고, `:81` 에서 `#define new new(__FILE__, __LINE__)` 를 정의한다. 두 함수는 `cub_alloc` 을 부른다.
- `:64-67` 의 주석은 "다른 형태의 `operator new` 는 CUBRID 가 쓰지 않으므로 오버로드하지 않고, 문제가 생기면 그때 추가한다"고 적고 있다.
- `src/base/memory_wrapper.cpp:130-161` 은 전역 `operator new (size_t, std::align_val_t)` 를 `posix_memalign` 으로 구현한다. 그러나 매크로가 붙인 `(__FILE__, __LINE__)` 인자가 있으면 이 전역 함수는 후보가 아니다.
- 이 매크로는 서버 빌드(`libcubrid`)에서만 켜진다. SA/CS 빌드와 ASan 서버 빌드의 `new T` 는 표준 전역 `operator new` 를 쓴다.

### 1. alignas (64) 객체 6곳이 16바이트 정렬 메모리를 받는다

- `cub_alloc` (`src/base/memory_cwrapper.h:91-112`)은 `malloc` 이 돌려준 포인터를 그대로 돌려준다. memory monitor 가 켜져 있으면 16바이트(`MMON_METAINFO_SIZE`, `memory_monitor_sr.hpp:92`)를 더 할당하지만, 메타 정보는 블록 끝(`ptr + malloc_usable_size - 16`, `memory_monitor_sr.hpp:201-204`)에 쓴다. 따라서 반환 주소의 정렬은 glibc `malloc` 의 보장값인 16바이트이고, 이보다 작아지지는 않는다.
- 서버 TU 340개를 정렬 placement 오버로드를 `= delete` 로 선언한 probe 헤더와 함께 컴파일하니 6곳이 걸렸다. 서버 빌드의 다른 TU 에는 over-aligned 타입을 매크로 `new` 로 할당하는 곳이 없다.

| 할당 위치 | 식 | 타입의 정렬 선언 | 빌드 |
|---|---|---|---|
| `src/query/query_hash_join.c:3556` | `new hjoin_build_lane[1] ()` | `struct alignas (64) hjoin_build_lane` (`:467`) | SERVER, SA |
| `src/query/query_hash_join.c:4632` | `new hjoin_build_lane[want] ()` | 같음 | SERVER, SA |
| `src/query/query_hash_join.c:6226` | `new hjoin_probe_exch_lane[want] ()` | `struct alignas (64) hjoin_probe_exch_lane` (`:494`) | SERVER, SA |
| `src/query/query_hash_join.c:11427` | `new parallel_query::thread_safe_queue<void *> (q_cap)` | 멤버 `alignas (64) std::atomic<...> m_enqueue_pos` 등 (`src/query/parallel/px_thread_safe_queue.hpp:74-78`) | SERVER |
| `src/query/query_hash_join.c:11428` | 같은 큐의 `free_q` | 같음 | SERVER |
| `src/query/parallel/px_query_execute/px_query_executor.cpp:45` | `new queue (estimated_jobs)` (`queue` = `parallel_query::thread_safe_queue<job>`) | 같음 | SERVER |

- `hjoin_build_lane`, `hjoin_probe_exch_lane` 은 lane 마다 `std::mutex inbox_mu`, `owner_mu` 와 inbox 포인터를 가진다. 배열의 시작이 16바이트 경계면 인접 lane 이 같은 cache line 을 나눠 쓰게 되어, 여러 worker 가 서로 다른 lane 의 mutex 를 잡을 때 false sharing 이 생긴다. `thread_safe_queue` 의 enqueue/dequeue 위치와 대기자 수도 같은 이유로 cache line 을 공유할 수 있다.
- 같은 소스(`query_hash_join.c` 의 lane 3곳)를 SA 빌드로 컴파일하면 `operator new[] (size, 64)` 가 불려 64바이트 정렬을 받는다. 같은 코드의 정렬이 빌드 모드에 따라 달라진다.
- 정확성 영향: 16바이트 경계에서도 `std::atomic<std::uint64_t>` 와 `std::mutex` 자체의 정렬 요구(8바이트)는 지켜지므로 x86-64 에서 원자성이 깨지지는 않는다. 다만 C++ 표준으로는 타입의 정렬을 지키지 않은 객체에 접근하는 정의되지 않은 동작이다. 현재 64비트 빌드에는 `-march`/`-mavx` 옵션이 없지만(`CMakeLists.txt:676-677` 은 32비트 전용), 이런 옵션을 켜면 컴파일러가 정렬을 가정한 32/64바이트 SIMD 명령을 만들 수 있고 그때는 crash 가 된다.
- 다른 코드는 정렬을 직접 챙긴다. `src/query/xasl_cache.c:498`, `src/query/expr_compile.c:7476` 은 `cub_aligned_alloc` (`memory_cwrapper.h:216-217`)을 명시적으로 쓴다. 매크로 `new` 를 쓰는 곳에서만 정렬이 빠진다.

### 2. placement operator delete 가 없어 생성자 예외 시 블록이 샌다

- 프로젝트 어디에도 `operator delete (void *, const char *, int)` 가 없다. `memory_wrapper.cpp:173-240` 은 표준 형태의 `operator delete` 만 정의한다.
- C++ 규칙([expr.new])상 placement 할당 함수로 만든 객체의 생성자가 예외를 던지면, 컴파일러는 인자 목록이 같은 placement `operator delete` 를 찾아 부른다. 없으면 아무것도 부르지 않는다. 아래 Repro 2의 GIMPLE 에서 매크로 형태의 `new` 는 생성자 호출에 예외 정리 코드가 없고, 일반 `new` 는 `operator delete (p, 8)` 을 부르는 정리 코드가 있다.
- 실제 경로: `src/transaction/log_prior_inflight.cpp:172` 은 `try { table = new lockfree::tran::table (...); } catch (const std::bad_alloc &)` 이다. 생성자 `src/base/lockfree_transaction_table.cpp:37-48` 은 서버 빌드에서 내부 `new descriptor[]` 가 NULL 을 돌려주면 `:47` 에서 `throw std::bad_alloc ()` 을 한다(`:46` 의 주석이 서버 `new` 가 NULL 을 돌려주는 것을 보완한다고 적고 있다). 두 파일 모두 `memory_wrapper.hpp` 를 include하므로(`log_prior_inflight.cpp:50`, `lockfree_transaction_table.cpp:28`), 이때 `sizeof (lockfree::tran::table)` 블록이 서버에서만 샌다. SA 빌드에서는 표준 `new` 라 해제된다.
- 두 번째 경로: `src/query/query_hash_join.c:11427-11428` 은 `try` 안에서 `new parallel_query::thread_safe_queue<void *> (q_cap)` 를 하고 `:11430` 에서 `std::bad_alloc` 을 받는다. 생성자(`src/query/parallel/px_thread_safe_queue.cpp:71-72`)는 `std::vector m_slots` 를 만들고, 이 할당은 서버에서도 예외를 던지는 전역 `operator new` (`memory_wrapper.cpp:66-95`)를 쓴다. 따라서 이 `catch` 는 서버에서도 도달하지만, 그때 매크로 `new` 가 할당한 큐 객체 블록은 해제되지 않는다. `px_query_executor.cpp:45` 의 같은 큐 생성도 마찬가지다.
- STL 멤버를 가진 클래스의 생성자처럼 예외를 던질 수 있는 생성자는 모두 같은 방식으로 서버에서만 샌다.

### 3. memory_wrapper.hpp 뒤에 `<sstream>` 이 오면 조용히 컴파일된다

- `memory_wrapper.hpp` 는 마지막 include 여야 하고, CI `memory-monitor-check` (`.github/workflows/check.yml:216-292`)가 이를 텍스트로 검사한다. 서베이 시점에 서버 TU 320개 모두 이 규칙을 지켰다.
- 규칙을 어기면 대부분은 컴파일 오류가 난다(`<map>`, `<set>`, `<regex>`, `<variant>`, `<forward_list>` 는 libstdc++ 안의 placement `::new` 가 깨진다). 그러나 `<sstream>` 을 뒤에 두면 컴파일이 성공하고, libstdc++ 11 의 `bits/locale_facets.tcc:62,89,98,103`, `bits/basic_ios.tcc:74`, `bits/ostream.tcc:338` 의 `new` 6개가 `new("…", line)` 으로 바뀐다. 이 템플릿 코드는 NULL 을 돌려주는 noexcept 할당 함수를 쓰게 되고, 1, 2와 같은 정렬/누수 규칙을 따른다.
- 현재 위반은 없으므로 실제 결함은 아니다. 매크로를 그대로 두는 경우 이 경로도 검사 대상에 넣어야 한다는 근거로 적는다.

### C/C++ 불일치인 이유

`new` 는 C 에 없는 C++ 키워드이고, 정렬 인자를 붙여 할당 함수를 고르는 규칙과 placement delete 짝 규칙도 C++ 에만 있다. 서버 빌드의 매크로는 C 의 `malloc` 래퍼(`cub_alloc`)처럼 파일과 줄 번호만 넘기려고 만든 것이지만, C++ 의 new-expression 을 placement 형태로 바꾸면서 C++17 의 extended alignment 와 생성자 예외 정리 규칙에서 빠진다. 컴파일러는 어느 쪽도 경고하지 않는다(`-Wall -Wextra -Waligned-new=all` 에서도 경고 없음).

### 이력

- `new` 매크로와 `operator new (size_t, const char *, int)` 는 `3d16a34c4b` (2024-08-20, [CBRD-25068](https://jira.cubrid.org/browse/CBRD-25068))에서 들어왔고, `22c55d1955` (2024-12-04, [CBRD-25692](https://jira.cubrid.org/browse/CBRD-25692))가 `noexcept` 를 붙였다. 두 커밋 모두 `v11.4` 이후 태그에 포함된다.
- 그러나 `release/11.4` 의 `src` 에는 `alignas` 가 하나도 없어 1번 문제가 생길 코드가 없다. 1번의 할당 6곳은 모두 `19d436cc48` (2026-12-04, [CBRD-28345](https://jira.cubrid.org/browse/CBRD-28345))에서 생겼고 릴리스 태그에는 없다.
- 2번의 구체적 경로(`log_prior_inflight.cpp`)도 `release/11.4` 에 없다. 매크로 구조상 잠재 누수는 11.4 에도 있으나, 그곳에서 서버 `new` 로 만든 객체의 생성자가 예외를 던지는 경로는 확인하지 않았다.

### ANALYSIS 후보

- 매크로를 유지하는 경우: `operator new (size_t, std::align_val_t, const char *, int)` 와 `[]` 형태를 추가해 `cub_aligned_alloc` 을 부르게 한다. `operator delete (void *, const char *, int) noexcept` 와 `[]` 형태, 정렬 인자가 붙은 형태를 추가해 `cub_free` 를 부르게 한다.
- 매크로를 없애는 경우: 호출 위치 기록을 다른 방법(예: 교체된 전역 `operator new` 에서 `__builtin_return_address` 사용)으로 바꾸면 1~3번이 함께 사라지고, CBRD-29093 의 실패 방식 차이도 같이 정리된다.
- 재발 방지: Repro 1의 probe 헤더를 서버 타깃에 `-include` 해서 빌드하는 CI 단계를 둔다. 정렬 오버로드를 추가하면 probe 의 의미가 바뀌므로, 그 경우에는 `static_assert` 나 다른 검사로 대신한다.

### 관련 관찰 (범위는 ANALYSIS 에서 결정)

- `src/query/query_hash_join.c:10761` 의 `struct alignas (64) HJOIN_EXCH_BUF` 는 `new` 가 아니라 `:11435` 의 `calloc` 으로 배열을 만든다. `calloc` 은 어떤 빌드에서도 `alignas` 를 보지 않으므로 이 배열도 16바이트 경계에 놓인다. C/C++ 불일치는 아니지만 1번과 같은 의도가 깨지는 곳이므로 함께 기록한다.

### 관련 이슈

- [CBRD-25965](https://jira.cubrid.org/browse/CBRD-25965) (Confirmed): memory monitor 를 후킹 방식으로 바꾸는 작업이다. 이 작업으로 `new` 매크로가 없어지면 1~3번도 함께 없어진다. ANALYSIS 에서 두 작업의 순서를 정해야 한다.
- [CBRD-27507](https://jira.cubrid.org/browse/CBRD-27507) (Resolved): 전역 `operator new`/`delete` 를 한 쌍으로 교체했다(`memory_wrapper.cpp`). 매크로가 만드는 placement 형태의 정렬과 placement delete 는 다루지 않았다.
- [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093): 같은 `operator new` 가 서버에서는 NULL 을 돌려주고 SA/CS 에서는 예외를 던지는 차이를 다룬다.
- [CBRD-25383](https://jira.cubrid.org/browse/CBRD-25383) (Open): memory monitoring 모듈의 남은 작업 모음이다.

## Test Build

- develop `ee957d8b63`, Linux x86-64, GCC 11.5.0 (Red Hat 11.5.0-5), `build_preset_debug_gcc`
- 컴파일만 했고, 서버를 실행해 정렬이나 누수를 관찰하지는 않았다.

## Repro

### 1. 어느 operator new 가 선택되는지 (실행함)

`memory_wrapper.hpp` 의 서버 정의와 같은 형태를 독립 파일로 만든다.

```cpp
// aligned_new_probe.cpp
#include <cstddef>
#include <cstdlib>
#include <new>
/* same shape as memory_wrapper.hpp under SERVER_MODE */
inline void *operator new (std::size_t size, const char *, int) noexcept { return std::malloc (size); }
inline void *operator new[] (std::size_t size, const char *, int) noexcept { return std::malloc (size); }
#if defined (SERVER_LIKE)
#define new new(__FILE__, __LINE__)
#endif
struct alignas (64) lane { long v; };
lane *one () { return new lane (); }
lane *arr (int n) { return new lane[n] (); }
```

```bash
g++ -std=c++17 -Wall -Wextra -Waligned-new=all -c aligned_new_probe.cpp -DSERVER_LIKE -fdump-tree-original=srv.original
g++ -std=c++17 -Wall -Wextra -Waligned-new=all -c aligned_new_probe.cpp -fdump-tree-original=sa.original
grep -o 'operator new (64[^>]*\|operator new \[\] (NON[^;]*' srv.original sa.original
```

결과(두 컴파일 모두 경고 없음):

```
srv.original:operator new (64, (const char *) "aligned_new_probe.cpp", 11)
srv.original:operator new [] (NON_LVALUE_EXPR <D.3637>, (const char *) "aligned_new_probe.cpp", 12)>
sa.original:operator new (64, 64)
sa.original:operator new [] (NON_LVALUE_EXPR <D.3655>, 64)>
```

정렬 placement 오버로드를 `= delete` 로 선언한 probe 헤더를 같이 넣으면 over-aligned 할당 위치가 오류로 드러난다.

```cpp
// probe.hpp
#include <cstddef>
#include <new>
void *operator new (std::size_t, std::align_val_t, const char *, int) = delete;
void *operator new[] (std::size_t, std::align_val_t, const char *, int) = delete;
```

```bash
g++ -std=c++17 -fsyntax-only -DSERVER_LIKE -include probe.hpp aligned_new_probe.cpp
# error: use of deleted function 'void* operator new(std::size_t, std::align_val_t, const char*, int)'
```

CUBRID 소스에서는 `build_preset_debug_gcc/compile_commands.json` 의 서버(`-DSERVER_MODE`) 컴파일 명령에서 `-c -o ...` 를 `-fsyntax-only -include probe.hpp` 로 바꿔 서버 TU 340개를 컴파일했다. 338개는 성공했고, `query_hash_join.c` 와 `px_query_executor.cpp` 두 TU 만 실패했다.

```
src/query/query_hash_join.c:3556:44: error: use of deleted function 'void* operator new [](std::size_t, std::align_val_t, const char*, int)'
src/query/query_hash_join.c:4632:51: error: use of deleted function 'void* operator new [](std::size_t, std::align_val_t, const char*, int)'
src/query/query_hash_join.c:6226:54: error: use of deleted function 'void* operator new [](std::size_t, std::align_val_t, const char*, int)'
src/query/query_hash_join.c:11427:74: error: use of deleted function 'void* operator new(std::size_t, std::align_val_t, const char*, int)'
src/query/query_hash_join.c:11428:74: error: use of deleted function 'void* operator new(std::size_t, std::align_val_t, const char*, int)'
src/query/parallel/px_query_execute/px_query_executor.cpp:45:54: error: use of deleted function 'void* operator new(std::size_t, std::align_val_t, const char*, int)'
```

참고로 같은 형태를 독립 프로그램으로 실행하면, placement 형태 `new (__FILE__, __LINE__) lane[n] ()` 1000회 중 786회가 64바이트 경계가 아니었고, 일반 `new lane[n] ()` 은 모두 64바이트 경계였다. CUBRID 서버에서 직접 측정한 값은 아니다.

### 2. 생성자 예외 시 해제 코드가 없는지 (실행함)

```cpp
// placement_delete_probe.cpp
#include <cstddef>
#include <cstdlib>
#include <new>
inline void *operator new (std::size_t size, const char *, int) noexcept { return std::malloc (size); }
#if defined (WITH_PLACEMENT_DELETE)
inline void operator delete (void *p, const char *, int) noexcept { std::free (p); }
#endif
struct table { table (); long v; };
table *make_tagged () { return new (__FILE__, __LINE__) table (); }
table *make_plain () { return new table (); }
```

```bash
g++ -std=c++17 -c placement_delete_probe.cpp -fdump-tree-gimple=nodel.gimple
g++ -std=c++17 -DWITH_PLACEMENT_DELETE -c placement_delete_probe.cpp -fdump-tree-gimple=del.gimple
```

- `nodel.gimple`: `make_tagged` 는 `operator new (8, "placement_delete_probe.cpp", 9)` 다음 `table::table` 만 부르고 정리 코드가 없다. `make_plain` 에는 `operator delete (D, 8)` 정리 코드가 있다.
- `del.gimple`: `make_tagged` 에 `operator delete (D, "placement_delete_probe.cpp", 9)` 정리 코드가 생긴다.

## Expected Result

- 서버 빌드에서도 `alignas (64)` 타입의 `new` 가 64바이트 정렬 메모리를 받는다(SA 빌드와 같음).
- 서버 빌드에서 생성자가 예외를 던지면 할당한 블록이 해제된다.

## Actual Result

- 서버 빌드의 6곳은 `operator new (size_t, const char *, int)` 를 거쳐 `malloc` 의 16바이트 정렬만 받는다. 컴파일러 경고는 없다.
- 서버 빌드에서 생성자가 예외를 던지면 블록을 해제하는 코드가 생성되지 않는다.

## Acceptance Criteria

- Repro 1의 probe 헤더(또는 그것을 대신하는 검사)로 서버 타깃을 빌드했을 때 over-aligned 타입이 정렬 없는 할당 함수로 가는 위치가 0곳이고, 이 검사가 CI 에서 돈다.
- 서버 빌드의 매크로 `new` 로 만든 객체의 생성자가 예외를 던질 때 블록이 해제된다(placement delete 추가 또는 매크로 제거).
- 병렬 hash join 관련 기존 테스트와 CUBRID GitHub Actions CI 가 통과한다.

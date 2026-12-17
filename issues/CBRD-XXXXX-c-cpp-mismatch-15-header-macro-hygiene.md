# [C/C++][Build] 표준 라이브러리 이름을 바꾸는 매크로(mprec.h, memory_cwrapper.h, strlen, pthread_mutex 스텁)의 include 순서 의존을 없앤다

**한 줄 요약**: C 시절에는 무해하던 매크로 4종(`mprec.h` 의 `ratio` 등 일반 이름 rename, `memory_cwrapper.h` 의 `malloc`/`free` 매크로, TU 로컬 `strlen` 매크로, SA/CS 의 `pthread_mutex_*` 스텁)이 C++ 빌드에서는 include 순서에 따라 libstdc++ 헤더 안의 이름까지 바꿀 수 있다. 지금은 동작이 바뀐 곳이 없거나 링크가 되지만 이를 막는 규칙과 검사가 없으므로, 매크로를 정리하거나 순서를 검사하는 Sub-task 다.

## Issue Triage

**이슈 수행 목적**: 프로젝트 헤더와 소스의 매크로가 libstdc++ 와 서드파티 헤더 안의 이름을 바꾸지 않게 한다. 무관한 include 추가나 순서 변경이 어떤 TU 의 `std::ratio`, `std::mutex`, 할당 함수의 의미를 조용히 바꾸지 않게 한다.

**이슈 수행 이유**: develop `ee957d8b63` 에서 `mprec.h` 의 `#define ratio _Jv_ratio` 가 이미 8개 오브젝트에서 libstdc++ `<ratio>`, `<chrono>` 안의 `std::ratio` 를 `std::_Jv_ratio` 로 바꾸고 있다. `memory_cwrapper.h` 의 `malloc`/`free` 매크로 뒤에 표준/서드파티 헤더가 처음 들어오는 서버 TU 가 206개다. 지금 전개 결과가 0건인 것은 libstdc++ 11 의 내용과 앞서 include되는 헤더 덕분이고, 규칙이나 CI 검사로 보장되지 않는다. `strlen`, `pthread_mutex_*` 매크로도 같은 구조다.

**영향**: 현재 사용자에게 보이는 결함은 없다. 개발자가 헤더를 정리하거나 컴파일러/libstdc++ 를 올리거나 서드파티 라이브러리를 추가할 때, 특정 TU 에서만 컴파일 오류, 링크 오류, 또는 조용한 의미 변화(예: `std::mutex::lock ()` 이 아무것도 하지 않음)가 생길 수 있다. 어느 TU 가 걸리는지가 include 순서로 정해져 원인을 찾기 어렵다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 항목별로 코드에서 확인한 후보를 각 절에 적었다.

---

## Description

상위 Epic [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) (`[Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리`)의 Sub-task 15다. 표준 라이브러리나 libc 의 이름을 바꾸는 프로젝트 매크로 4종의 include 순서 의존을 묶어 다룬다. 서버 `new` 매크로(`memory_wrapper.hpp`)의 정렬과 placement delete 문제는 Sub-task 14에서 다룬다.

| # | 모듈 | 대상 함수 | 소스 위치 | 근거/검출 도구 |
|---|---|---|---|---|
| 1 | base (dtoa), object, executables | `#define ratio _Jv_ratio` 등 일반 이름 rename 19개 | `src/base/mprec.h:341-360` (`ratio` `:356`, `cmp` `:351`) | `g++ -E` 결과에서 libstdc++ 헤더 안의 `_Jv_ratio` 개수 집계 |
| 2 | base (memory monitor) | `malloc`, `calloc`, `realloc`, `strdup`, `free` 매크로 | `src/base/memory_cwrapper.h:201-205`, 주석 `memory_cwrapper.h:33-35`, `memory_wrapper.hpp:44-46` | 서버 TU 의 `g++ -E -H` include 순서 측정, `g++ -E` 전개 집계, `-fsyntax-only` 실험 |
| 3 | 여러 모듈 (SA/CS 포함) | TU 로컬 `#define strlen(s1) ((int) strlen(s1))` | `.c`/`.cpp` 43개, 예: `src/compat/db_macro.c:56`, `src/transaction/boot_cl.c:110` | `g++ -E` 로 헤더 코드 전개 확인 |
| 4 | storage, query, transaction 등 (SA/CS) | TU 로컬 `pthread_mutex_*` 스텁 | 21개 파일, 예: `src/storage/page_buffer.c:98-103`, `src/base/perf_monitor.c:89-93` | `g++ -E` 실험, `-H` 순서 확인 |

### 1. mprec.h 의 일반 이름 매크로가 std::ratio 를 바꾼다

- `src/base/mprec.h:341-360` 은 include guard 외에 조건 없이 `Balloc`, `Bfree`, `multadd`, `s2b`, `lo0bits`, `hi0bits`, `i2b`, `mult`, `pow5mult`, `lshift`, `cmp`, `diff`, `ulp`, `b2d`, `d2b`, `ratio`, `tens`, `bigtens`, `tinytens` 를 `_Jv_` 접두어 이름으로 바꾼다. 원래 C 로 된 dtoa 구현(classpath 계열)의 내부 이름이다.
- 이 헤더를 include하는 소스는 `dtoa.c`, `mprec.c`, `object_domain.c`, `object_domain_convert.cpp`, `util_common.c` 5개이고, 4개 라이브러리 타깃에서 오브젝트 20개가 된다. 이 중 `mprec.h` 보다 `<ratio>` 가 나중에 처음 들어오는 8개 오브젝트에서 libstdc++ 안의 `ratio` 가 바뀐다(오브젝트마다 `<ratio>` 32곳, `<chrono>` 10곳).

| 라이브러리 | 걸리는 소스 | 처음 `<ratio>` 에 도달하는 경로 |
|---|---|---|
| `libcubrid` (SERVER) | `dtoa.c`, `mprec.c` | `memory_wrapper.hpp > memory_cwrapper.h > memory_monitor_sr.hpp > tbb ... > <thread> > <chrono> > <ratio>` |
| `libcubridcs`, `libcubridcs_mc` (CS) | `object_domain.c`, `object_domain_convert.cpp`, `util_common.c` | `parser.h > parse_tree.h > string_opfunc.h > string_regex.hpp > re2/re2.h > <mutex> > <chrono> > <ratio>` |
| `libcubridsa`, `libcubrid` 의 나머지 | 없음 | `mprec.h` 보다 `<chrono>` 가 먼저 들어온다 |

- 이 오브젝트들에서 `std::chrono::duration<long, std::ratio<...>>` 는 다른 타입(`std::_Jv_ratio<...>`)이 되어 mangled 이름과 typeinfo 가 달라진다. 지금 링크되는 것은 이 TU 들이 chrono 타입을 다른 TU 와 주고받지 않기 때문이다. `mprec.h` 뒤에 include되는 헤더에 chrono 타입을 받는 비인라인 함수가 선언되면 링크 오류가 나고, 이 TU 에서 `std::ratio` 를 직접 쓰면 컴파일 오류가 난다. chrono 타입을 쓰는 inline/template 함수는 TU 마다 다른 정의가 되어 형식상 ODR 위반이다.
- 어느 오브젝트가 걸리는지는 무관한 include 변경으로 바뀐다(같은 `object_domain.c` 가 SA/SERVER 에서는 걸리지 않고 CS 에서만 걸린다).
- `object_domain.c`, `object_domain_convert.cpp` 에서는 `mprec.h` 의 선언이나 매크로 이름을 쓰는 곳을 찾지 못했다(이름 검색). `util_common.c` 는 `:1152` 에서 `_dtoa` 를 쓴다.
- 후보: rename 매크로를 정의 파일(`mprec.c`, `dtoa.c`)로 옮기고 소비자에게는 `_dtoa` 선언만 노출한다. 쓰지 않는 include 는 지운다.

### 2. memory_cwrapper.h 의 malloc/free 매크로에는 include 순서 규칙과 검사가 없다

- `src/base/memory_cwrapper.h:201-205` 는 서버 빌드(`SERVER_MODE`, Windows 제외)에서 `malloc`, `calloc`, `realloc`, `strdup`, `free` 를 `cub_*` 를 부르는 함수형 매크로로 정의한다. `memory_alloc.h`, `dbtype.h` 같은 헤더가 이 헤더를 깊은 곳에서 include한다.
- 같은 서버 빌드의 `new` 매크로(`memory_wrapper.hpp`)는 "마지막 include" 규칙이 있고 CI `memory-monitor-check` (`.github/workflows/check.yml:216-292`)가 검사한다. 서베이 시점 준수율은 320/320 TU 였다. `memory_cwrapper.h` 에는 그런 규칙이 없고, 주석은 오히려 "ANYWHERE"(`memory_cwrapper.h:34`, `memory_wrapper.hpp:45`)라고 적는다.
- 측정(서버 TU 340개, `g++ -E -H`): `memory_cwrapper.h` 를 보는 TU 328개 중 206개에서 매크로 정의 뒤에 libstdc++ 헤더(205개) 또는 서드파티 헤더(174개)가 처음 들어온다. 대표 경로는 `compressor.hpp -> lz4.h` (162 TU), `concurrency_slot.hpp -> <list>` (160), `resources.hpp -> <optional>` (159), `string_regex.hpp -> <regex>`, `re2/re2.h` (111), `connection_worker.hpp -> tbb/concurrent_queue.h` (6)이다.
- 현재 영향: 서버 TU 340개의 `g++ -E` 출력에서 libstdc++, 서드파티, libc 코드 안에서 `cub_*` 로 전개된 곳은 0건이다. 이것은 다음 세 가지 사정 덕분이고 어느 것도 강제되지 않는다.
  - libstdc++ 11 헤더에는 `malloc (`/`free (` 호출이 `ext/malloc_allocator.h` 에만 있고, 이 헤더를 include하는 TU 가 없다.
  - `memory_cwrapper.h:39-59` 가 매크로 정의 전에 `<stdlib.h>`, `<string.h>`, `<malloc.h>` 를 먼저 include한다.
  - 서버 빌드의 `memory_monitor_sr.hpp` 가 매크로 정의 전에 libstdc++ 헤더 41개와 tbb 를 먼저 끌어온다.
- 깨지는 조건(서버 컴파일 옵션으로 `-fsyntax-only` 실험): 매크로 뒤에 `<ext/malloc_allocator.h>` 가 오면 `'cub_alloc' is not a member of 'std'` 컴파일 오류가 난다. inline 코드에서 한정자 없이 `free (p)` 를 부르는 서드파티 헤더가 매크로 뒤에 오면 조용히 `cub_free` 로 바뀐다. `free`/`malloc` 이라는 이름의 멤버 함수를 선언하는 헤더가 매크로 뒤에 오면 컴파일 오류가 난다(`src/heaplayers/customheaps.cpp:31-32` 가 이 때문에 `#undef malloc`, `#undef free` 를 쓴다).
- 두 헤더의 주석 표가 서로 다르다. `memory_cwrapper.h:35` 는 `memory_wrapper.hpp` 를 SOURCE FILE 에 "CANNOT INCLUDE" 라고 적고, `memory_wrapper.hpp:46` 은 "CAN INCLUDE" 라고 적는다. 실제로는 소스 파일의 마지막에 include해야 한다.
- 관련: `memory_wrapper.hpp` 뒤에 `<sstream>` 이 오면 조용히 컴파일되는 경우는 Sub-task 14의 3번에서 다룬다.
- 후보: 매크로 없이 추적하는 방식(명시적 `cub_alloc` 호출, `-Wl,--wrap=malloc`, 후킹)으로 바꾼다. 매크로를 유지하면 "시스템/서드파티 헤더 뒤에 include" 규칙을 주석과 `src/AGENTS.md` 에 적고, `-H` 출력으로 "매크로 정의 뒤에 처음 들어오는 표준/서드파티 헤더"를 찾는 검사를 CI 에 둔다. 주석 표를 하나로 맞춘다.

### 3. TU 로컬 strlen 매크로가 헤더 코드까지 바꾼다

- `src/base/porting.h:467-468` 이 `SUPPRESS_STRLEN_WARNING` 을 항상 정의하고, `.c`/`.cpp` 43개(그 밖에 `csql_grammar.y`, `csql_lexer.l`)가 `#if defined (SUPPRESS_STRLEN_WARNING)` 아래에서 `#define strlen(s1) ((int) strlen(s1))` 를 정의한다(예: `src/communication/network_interface_sr.cpp:109`, `src/object/schema_manager.c:85`).
- 이 중 6개 파일은 정의 뒤에 `#include` 가 있다. 전개 결과 다음 헤더 코드가 바뀐다.
  - SA `boot_cl.c` (`:110` 정의 뒤 `:114` `domain_rules.h`), `authenticate.c`: `src/base/object_representation.h:2301` `len = strlen (str) + 1;`
  - SA/CS `db_macro.c` (`:56` 정의 뒤 `:59` `dbtype.h`): `src/compat/dbtype_function.i:1918,1956`
- 두 헤더 함수는 `STATIC_INLINE` (`object_representation.h:1362`, `dbtype_function.i:119`)이라 ODR 문제는 없다. 그러나 `dbtype_function.i:1956` 은 `strlen (str) + 1` 을 `er_set (... ER_OUT_OF_VIRTUAL_MEMORY, 1, ...)` 의 가변 인자로 넘기고, 이 메시지의 형식은 `%1$zu` 다(`msg/en_US.utf8/cubrid.msg:75`). `db_macro.c` 에서는 `int` 가, 다른 TU 에서는 `size_t` 가 넘어간다. x86-64 에서 작은 양수 값이면 결과는 같지만 가변 인자 타입이 맞지 않는다.
- C++ 에서는 이 매크로가 `auto` 와 템플릿 인자 추론의 결과 타입도 바꾼다(`size_t` 에서 `int`). 그런 사용은 찾지 못했다.
- 후보: 43개 매크로를 지우고, 필요한 곳은 이미 있는 `CAST_STRLEN` (`porting.h:476`)으로 바꾼다.

### 4. SA/CS 의 pthread_mutex_* 스텁이 std::mutex 를 no-op 으로 만들 수 있다

- 21개 파일이 `#if !defined(SERVER_MODE)` 아래에서 `pthread_mutex_init`, `pthread_mutex_destroy`, `pthread_mutex_lock`, `pthread_mutex_unlock` (일부는 `trylock`)을 스텁 매크로로 정의한다. 예: `src/storage/page_buffer.c:98-103` 은 `#define pthread_mutex_lock(a) 0`, `#define pthread_mutex_unlock(a)` (빈 매크로)다.
- 이 대상(GCC 11.5, Linux x86-64)의 libstdc++ 11 은 gthread 래퍼 안에서 `pthread_mutex_lock` 을 이름 그대로 부르므로, `<mutex>` 가 이 스텁 뒤에 처음 들어오면 `__gthread_mutex_lock` 의 본문이 `if (__gthread_active_p ()) return 0;` 으로 바뀐다(`<pthread.h>`, 스텁, `<mutex>` 순서로 만든 실험의 `g++ -E` 결과).
- 지금 그 순서는 컴파일 오류로 끝난다. `unlock`, `destroy` 가 빈 매크로라 `gthr-default.h:740,779` 에서 `return-statement with no value` 가 나기 때문이다. 즉 우연히 잡힌다. 모든 스텁이 `0` 으로 전개되는 형태였다면 컴파일이 되고 `std::mutex::lock ()` 이 아무것도 하지 않는다.
- 현재 스텁 뒤에 헤더를 include하는 파일은 `perf_monitor.c` (`:89-93` 스텁 뒤 `:98` `network_interface_cl.h`, `:101` `memory_wrapper.hpp`)뿐이고, 이 TU 에서는 `gthr-default.h` 가 스텁보다 먼저 들어온다.
- 후보: 스텁 매크로를 CUBRID 접두어 이름의 `static inline` no-op 함수로 바꾸거나, SA/CS 에서도 실제 mutex 를 쓴다.

### C/C++ 불일치인 이유

4종 모두 원래 C 코드에서는 무해했다. C 에는 `std::ratio` 같은 이름공간 템플릿이 없고, C 헤더는 `malloc`, `strlen`, `pthread_mutex_lock` 을 매크로로 바꿔도 의미가 같은 C 함수 호출로 남는다. `.c` 파일이 C++ 로 빌드되면서 같은 TU 에 libstdc++ 헤더(템플릿, inline 함수, gthread 래퍼)가 들어오고, 프로젝트 매크로가 그 안의 이름까지 바꿀 수 있게 되었다. 어느 TU 가 걸리는지는 include 순서로 정해진다.

### 관련 이슈

- Sub-task 14: 서버 `new` 매크로의 정렬, placement delete, `<sstream>` 경우를 다룬다.
- [CBRD-29108](https://jira.cubrid.org/browse/CBRD-29108), [CBRD-29112](https://jira.cubrid.org/browse/CBRD-29112): `memory_cwrapper.h:203` 의 `realloc` 매크로 때문에 GCC 가 비자명 타입의 `realloc` 을 경고하지 못하는 문제를 다룬다. 같은 매크로의 다른 부작용이다.
- [CBRD-25965](https://jira.cubrid.org/browse/CBRD-25965) (Confirmed): memory monitor 를 후킹 방식으로 바꾸면 2번의 매크로가 없어질 수 있다.

## Acceptance Criteria

- `mprec.h` 를 include하는 오브젝트의 `g++ -E` 결과에서 libstdc++ 헤더 안에 `_Jv_` 이름이 나오지 않는다.
- `memory_cwrapper.h` 의 매크로를 없애거나, 매크로 정의 뒤에 처음 들어오는 표준/서드파티 헤더를 찾는 검사가 CI 에서 돈다. 두 헤더의 주석 표가 같은 규칙을 적는다.
- TU 로컬 `strlen` 매크로와 `pthread_mutex_*` 스텁 매크로가 남지 않거나, 남기는 파일에서 그 뒤에 `#include` 가 없음을 검사한다.
- 빌드 결과물의 동작은 바뀌지 않고, CUBRID GitHub Actions CI 가 통과한다.

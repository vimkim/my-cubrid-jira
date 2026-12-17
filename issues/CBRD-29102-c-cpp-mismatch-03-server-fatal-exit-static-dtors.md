# [C/C++] 서버 fatal 종료 경로의 exit()가 다른 스레드가 쓰는 전역 C++ 객체의 정적 소멸자를 실행한다

**한 줄 요약**: cub_server는 로그 fatal error 같은 경로에서 다른 스레드를 멈추지 않고 `exit()`를 호출한다. `.c` 파일이 C++로 컴파일된 뒤로 `exit()`는 서버 라이브러리에 등록된 정적 소멸자 288개를 실행하고, 그중에는 lock-free hash map, `LF_TRAN_SYSTEM`, `log_Gl`, `lk_Gl`, `vacuum_Data`처럼 살아 있는 daemon과 워커가 계속 쓰는 전역 객체가 있다. 이 종료 순서 문제와, 같은 축의 `thread_local` 소멸자 경합을 정리하는 Sub-task다.

## Issue Triage

**이슈 수행 목적**: 서버가 fatal 경로로 종료할 때 다른 스레드가 아직 쓰는 전역 객체가 먼저 해제되지 않게 한다. 그래서 fatal 종료가 원래 오류를 남기고 바로 끝나며, 2차 크래시나 종료 hang으로 바뀌지 않게 한다.

**이슈 수행 이유**: C 시절 전역 구조체에는 소멸자가 없었으므로 `exit()`는 `atexit` hook과 stdio flush만 하고 끝났다. 지금은 같은 `exit()`가 C++ 정적 소멸자를 실행한다. fatal 경로는 서버 shutdown hook을 먼저 끄고(`boot_donot_shutdown_server_at_exit ()`) 워커, daemon 스레드를 멈추지 않은 채 `exit()`를 부르므로, 소멸자가 해제한 메모리를 다른 스레드가 계속 쓸 수 있다. 정상 shutdown은 hash map을 명시적으로 먼저 파괴하고 스레드를 정리하므로 이 문제가 없다. 메커니즘은 코드와 objdump로 확인했고, 실제 크래시나 hang은 재현하지 않았다.

**영향**: 운영자와 QA가 대상이다. 로그 손상 같은 fatal error는 그 자체로 드물지만, 일어났을 때 원인 분석의 근거가 되는 종료 과정이 오염될 수 있다. 추정 결과는 (1) daemon 스레드의 use-after-free로 인한 2차 SIGSEGV와 원래 원인을 가리는 core, (2) 소멸자 안에서 멈춰 프로세스가 끝나지 않는 hang이다. hang이면 cub_master와 HA가 프로세스 종료를 늦게 알아챈다. Release(`NDEBUG`) 빌드에서만 해당한다. Debug 빌드는 같은 자리에서 `abort ()`를 부른다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. (ANALYSIS 후보: fatal 경로에서 로그와 stdio를 flush한 뒤 `_exit()` 또는 `quick_exit()`로 끝내기, 또는 공유 전역 객체를 trivially destructible하게 바꾸기(`static T &g = *new T;` 형태의 의도적 leak, 또는 POD와 명시적 `init`/`destroy`).)

---

## Description

상위 Epic [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) (`[Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리`)의 Sub-task로, 서버 fatal 종료 경로의 `exit()`가 C++ 정적 소멸자와 `thread_local` 소멸자를 다른 스레드와 동시에 실행하는 문제를 다룬다. 기준은 `develop` `ee957d8b63`, GCC 11.5 `-std=c++17`, Linux x86-64이다.

| # | 모듈 | 대상 함수 | 소스 위치 | 근거/검출 도구 |
|---|---|---|---|---|
| 1 | transaction | `logpb_fatal_error_internal()` | `src/transaction/log_page_buffer.c:12315-12339` | 코드 확인. `objdump`로 정적 소멸자 등록 집계 |
| 2 | base | `er_set_internal()` fatal 분기 | `src/base/error_manager.c:1910-1934`, `:1715` | 코드 확인. 비기본 설정에서만 도달 |
| 3 | query | `dblink_2pc_daemon_init()` | `src/query/dblink_2pc_daemon.c:726-732` | 코드 확인. boot 중에만 도달 |
| 4 | storage, query | `thread_local` 소멸자 | `src/storage/tde.c:1231`, `src/query/query_dump.c:3298` | 코드 확인. 경합은 추정 |

### 1. fatal 경로의 `exit()` 호출 지점

- `logpb_fatal_error_internal ()`: `log_exit == true`이면 `boot_donot_shutdown_server_at_exit ()`(`log_page_buffer.c:12320`)로 서버 shutdown hook(`boot_sr.c:244`에서 `atexit`로 등록)을 끄고, `NDEBUG`에서 `exit (EXIT_FAILURE);`(`:12334`)를 부른다. 다른 스레드는 멈추지 않는다. `logpb_fatal_error (..., true, ...)` 호출 지점은 136곳이다(`log_recovery.c` 68, `vacuum.c` 16, `log_manager.c` 14, `log_2pc.c` 13, `log_page_buffer.c` 13 등). 복구 중 호출도 있지만 `vacuum.c`, `log_manager.c`처럼 운영 중 워커와 daemon이 도는 상태에서 타는 경로도 있다.
- `er_set_internal ()`: severity가 FATAL이고 `er_Exit_ask`가 `ER_EXIT_DONT_ASK`이면 `er_final (ER_ALL_FINAL); exit (EXIT_FAILURE);`(`error_manager.c:1928`)를 부른다. `ER_EXIT_ASK`이면 `er_stop_on_error ()`(`:1715`)에서 `exit()`한다. 다만 기본값은 `ER_EXIT_DEFAULT = ER_NEVER_EXIT`(`error_manager.h:206`)이고, 서버는 hidden 파라미터 `inquire_on_exit`(`system_parameter.c:1168-1173`)로 이 값을 받는다(`boot_sr.c:2213`). 기본 설정에서는 이 분기를 타지 않는다.
- `dblink_2pc_daemon_init ()`: daemon 생성에 실패하면 `NDEBUG`에서 `exit (EXIT_FAILURE);`(`dblink_2pc_daemon.c:728`)를 부른다. `CCI_XA` 빌드에서 `boot_restart_server ()` 도중(`boot_sr.c:2471-2474`)에만 호출되므로 운영 중 스레드와 겹칠 가능성은 낮다.
- 서버 워커 스레드는 detach되어 있어(`src/thread/thread_worker_pool_impl.hpp:1575-1576`) `exit()`가 이들을 기다리지 않는다.

### 2. `exit()`가 실행하는 정적 소멸자

- 집계 방법: `build_preset_debug_gcc/cubrid/` 아래 서버 라이브러리(`libcubrid.so`)의 오브젝트 파일마다 `objdump -dr -C`를 실행하고, `__static_initialization_and_destruction_0`/`_GLOBAL__sub_I_*` 함수 안의 relocation에서 `__cxa_atexit` 호출 수를 셌다. 교차 확인으로 `nm -C libcubrid.so | grep _GLOBAL__sub_I_`는 216개(libstdc++ `.cc` 7개 포함)다.
- 결과: 동적 초기화가 있는 서버 TU 204개에서 `__cxa_atexit` 등록 288개가 나왔다. 그중 93개 TU가 `.c` 파일이고, 등록 144개가 `.c` TU에 있다. 288개에는 `std::ios_base::Init` 18개도 들어 있고, 182개는 스크립트가 소멸자 이름을 특정하지 못했다. 아래 예시는 relocation과 소스로 대상을 확인한 것이다.

| 전역 객체 | 소스 위치 | 소멸자가 하는 일 |
|---|---|---|
| `catalog_Hashmap`, `spage_Saving_hashmap`, `serial_Cache_hashmap`, `fpcache_Hashmap` | `system_catalog.c:285`, `slotted_page.c:161`, `serial.c:156`, `filter_pred_cache.c:83` | `lockfree::hashmap::~hashmap → destroy ()`(`src/base/lockfree_hashmap.hpp:232-263`)가 bucket 노드를 retire하고 `delete [] m_buckets`, `delete m_freelist` |
| `LF_TRAN_SYSTEM` 12개 (`spage_saving_Ts` 등) | `src/base/lock_free.c:48-59` | C 초기화식 `LF_TRAN_SYSTEM_INITIALIZER`(`lock_free.h:183-184`)를 쓰지만 멤버 `LF_BITMAP lf_bitmap`(`lock_free.h:165`)이 `lockfree::bitmap`(`lockfree_bitmap.hpp:75`)이라 `~bitmap () { destroy (); }`(`lockfree_bitmap.cpp:47-50`)가 bitfield를 해제 |
| `log_Gl` | `src/transaction/log_global.c:85` | `log_global::~log_global () { delete writer_info; }`(`:101-104`) |
| `lk_Gl` | `src/transaction/lock_manager.c:643` | 암시적 소멸자가 객체 lock hash map `m_obj_hash_table`을 파괴 |
| `vacuum_Data` | `src/query/vacuum.c:426` | 암시적 소멸자가 `vacuum_shutdown_sequence`의 `std::mutex`, `std::condition_variable`(`:347-348`)을 파괴 |
| `xcache_Global` | `src/query/xasl_cache.c:186` | `xcache` 소멸자 |

- 정상 shutdown은 이 객체들을 미리 정리한다. hash map은 명시적으로 `destroy ()`하고(`system_catalog.c:2614` 등), `cubthread::finalize ()`(`src/communication/network_sr.c:1313`)가 `main` 반환 전에 스레드를 정리한다. fatal 경로에는 이 단계가 없다.

### 3. 같은 축: `thread_local` 소멸자와 프로세스 종료의 경합 (추정)

- `.c` 파일에 소멸자가 있는 `thread_local` 객체가 두 개 있다. `tde.c:1231` `thread_local tde_cipher_ctx_pool tde_Cipher_ctx_pool;`의 소멸자(`:1165-1172`)는 `EVP_CIPHER_CTX_free ()`를 부르고, `query_dump.c:3298`은 `static thread_local std::vector<const xasl_node *>`이다.
- 워커는 `run_in_thread ()`의 마지막 동작으로 `on_thread_exit ()`에서 활성 스레드 수를 줄인다(`thread_worker_pool_impl.hpp:1767-1790`). pool은 이 시점에 스레드가 끝났다고 보지만, `thread_local` 소멸자는 그 뒤에 실행된다. 따라서 이 소멸자가 메인 스레드의 `exit()`(정적 소멸자, OpenSSL의 종료 처리)와 동시에 실행될 수 있다. 이 항목은 fatal 경로뿐 아니라 정상 종료에도 해당할 수 있으며, 실제 경합은 확인하지 않았다.

### 왜 C/C++ 불일치인가

- C에서는 전역 변수에 소멸자가 없다. C 시절 `exit()`는 `atexit` hook(fatal 경로에서는 미리 꺼 둔다)과 stdio flush만 하고 프로세스를 끝냈다. 그동안 다른 스레드가 전역 구조체를 계속 읽어도 메모리는 커널이 프로세스를 정리할 때까지 유효했다. "fatal이면 바로 `exit()`"라는 설계는 이 전제 위에 있다.
- `.c` 파일이 C++로 컴파일되면서 전역에 C++ 클래스 객체를 둘 수 있게 되었고, 컴파일러는 그 소멸자를 `__cxa_atexit`로 등록한다. `exit()`는 이제 이 소멸자를 등록 역순으로 실행한다.
- 겉보기에 C 구조체인 전역도 영향을 받는다. `LF_TRAN_SYSTEM`은 C 스타일 초기화식을 쓰지만 C++ 멤버(`lockfree::bitmap`) 하나 때문에 소멸자를 갖게 되었다. 선언만 봐서는 알 수 없고 컴파일러 경고도 없다.
- `thread_local`의 소멸자도 C++에만 있는 기능이다. C의 `__thread` 변수에는 소멸자가 없으므로 C 시절에는 스레드 종료 시점에 실행되는 코드가 없었다.

### 관련 이슈

- [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093): C++ 예외가 C 에러코드 경계를 넘는 문제의 Epic이다. 정리 코드가 실행되지 않거나 순서가 어긋난다는 점에서 같은 축이지만, 이 이슈는 예외가 아니라 `exit()`가 정적 소멸자를 실행하는 문제이므로 중복이 아니다.

## Test Build

- `develop` `ee957d8b63`, GCC 11.5, Linux x86-64
- 정적 소멸자 집계는 CMake Debug preset 빌드(`build_preset_debug_gcc`)의 오브젝트 파일로 했다. 해당 `exit()`는 `NDEBUG`에서만 컴파일되므로 재현에는 Release 또는 RelWithDebInfo 빌드가 필요하다.

## Repro

제안 절차(미실행). fatal error를 결정적으로 일으키는 fault injection이 없으므로 디버거로 직접 호출한다.

```bash
# Release(NDEBUG) 빌드에서 HA 없이 서버를 띄우고 동시 DML 부하를 건다.
cubrid server start testdb
# 부하가 도는 동안 한 스레드에서 fatal 경로를 호출한다.
gdb -p <cub_server PID> -batch \
  -ex 'set scheduler-locking off' \
  -ex 'call logpb_fatal_error (0, 1, "repro", 1, "injected fatal")'
```

같은 절차를 valgrind 또는 ASan 빌드에서 실행하면 종료 중 heap-use-after-free 보고를 직접 볼 수 있을 것으로 예상한다.

## Expected Result

- 서버가 fatal 메시지를 남기고 곧바로 종료한다. core가 생기면 그 원인은 주입한 fatal error다.

## Actual Result

- 예상(미실행): 대부분은 정상 종료처럼 보이지만, 부하 아래에서는 정적 소멸자가 해제한 lock-free hash, bitmap, `log_Gl.writer_info`를 daemon이나 워커가 사용해 2차 SIGSEGV가 나거나, 소멸자 안에서 멈춰 프로세스가 끝나지 않을 수 있다. 결과는 타이밍에 좌우되며, 이 서베이에서는 실행하지 않았다.

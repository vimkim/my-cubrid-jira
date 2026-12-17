# [C/C++] 비자명 C++ 타입에 C 메모리 연산(malloc, realloc, memset, memcpy)을 쓰는 잠재 결함 7종 정리

**한 줄 요약**: `.c` 파일이 C++로 컴파일되면서 C 구조체에 생성자, 소멸자, `std::atomic`, pthread 객체를 가진 C++ 멤버가 들어갔지만, 할당과 초기화는 여전히 C 관용구(malloc, realloc, memset, memcpy)로 남아 있다. 지금은 glibc와 libstdc++의 구현 특성 덕분에 우연히 동작하는 7개 패턴을 한데 묶어 정리하는 Sub-task다.

## Issue Triage

**이슈 수행 목적**: 생성자나 소멸자가 있는 타입, 또는 복사할 수 없는 타입을 C 메모리 연산으로 다루는 지점을 C++ 객체 수명 규칙(placement new와 명시적 소멸자 호출)에 맞춘다. 그래서 멤버 하나를 추가하거나 C++ 표준이나 플랫폼을 바꿀 때 조용히 결함으로 바뀌는 지점을 없앤다.

**이슈 수행 이유**: C에서는 `malloc` 뒤 `memset`, `realloc`으로 배열 늘리기, `memcpy`로 구조체 복사가 모두 정상 관용구다. 하지만 C++에서는 생성자를 거치지 않은 메모리를 객체로 쓰거나, 살아 있는 객체를 비트 단위로 옮기면 표준상 미정의 동작(UB)이다. libclang 타입 trait 스캔에서 비자명 타입 41종에 대한 malloc 계열 할당과 메모리 연산 191건이 나왔고, 대부분은 무해했다. 그중 수명 규칙을 실제로 우회하는 7개 패턴(B-2~B-6, B-8, B-9)을 코드로 확인했다. `xasl_cache.c:644`에서는 생성자와 수작업 초기화가 이미 어긋나 있다.

**영향**: 현재 정상 경로에서 확인된 오동작은 없다(Low). 위험은 잠재적이다. (1) 이 구조체들에 `std::string`, `std::vector` 같은 멤버를 추가하면 생성되지 않은 객체를 쓰게 된다. (2) C++20으로 올리면 `std::atomic` 기본 생성자가 비자명해져 지금 우연히 성립하는 implicit-lifetime 조건이 깨진다. (3) mutex가 자기 주소를 담는 플랫폼에서는 `realloc` 이동이 곧바로 결함이 된다. 이 버그 부류를 잡아야 할 `-Wclass-memaccess` 경고는 현재 가려져 있다(CBRD-28961 하위 별도 Sub-task에서 다룬다).

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. (ANALYSIS 후보: 같은 코드베이스의 모범 패턴인 `serial.c:3466-3481`처럼 할당 직후 `placement_new`, 해제 직전 명시적 소멸자를 호출한다. lock-free hash의 구 경로는 삭제도 검토한다.)

---

## Description

상위 Epic [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) (`[Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리`)의 Sub-task로, `.c` 파일의 C++ 컴파일 이후 C 메모리 관용구가 C++ 객체 수명 규칙과 어긋난 지점 가운데 Low 등급 7개 패턴을 묶어 다룬다. 기준은 `develop` `ee957d8b63`, GCC 11.5 `-std=c++17`, Linux x86-64이다.

| # | 모듈 | 대상 함수 | 소스 위치 | 근거/검출 도구 |
|---|---|---|---|---|
| 1 | transaction | `lock_expand_tran_lock_slots()` | `src/transaction/lock_manager.c:1506` (주석 1490) | 코드 확인. GCC `realloc` 경고가 `cub_realloc` 매크로로 가려짐을 최소 재현으로 확인 |
| 2 | storage, query, transaction, session | lock-free hash 엔트리 6종의 구 경로 `f_alloc`/`f_free` | `double_write_buffer.cpp:1273`, `filter_pred_cache.c:266`, `lock_manager.c:1052`, `session.c:291`, `slotted_page.c:283`, `xasl_cache.c:634` | libclang 타입 trait 스캔, 코드 확인 |
| 3 | base | `or_get_current_representation()`, `or_get_old_representation()`, `or_get_all_representation()` | `src/base/object_representation_sr.c:2456, 2467, 2478, 3043, 3238` | libclang 타입 trait 스캔, 코드 확인 |
| 4 | connection, base, storage, transaction | `css_init_conn_list()`, `or_install_btids()`, `disk_cache_init()`, `pgbuf_initialize_bcb_table()`, `log_zip_alloc()` | `connection_sr.c:460`, `object_representation_sr.c:2349-2356`, `disk_manager.c:2761`, `page_buffer.c:6287`, `log_compress.c:313` | libclang 타입 trait 스캔, 코드 확인 |
| 5 | transaction | `logpb_flush_header()` 등 `LOG_HEADER` 복사 지점 | `log_page_buffer.c:1569, 1631, 1692, 1775`, `log_manager.c:971, 9871` | `(void *)` 캐스트를 제거하면 `-Wclass-memaccess`가 다시 발생함을 재현. 동시성은 미확인 |
| 6 | base | `area_alloc_block()` | `src/base/area_alloc.c:302, 314` | libclang 타입 trait 스캔, 코드 확인 |
| 7 | query | scan ID union의 mirror 레이아웃 `static_assert` | `src/query/scan_manager.h:532-563`, union `:706-714` | 코드 확인. `-Winvalid-offsetof`를 pragma로 억제함 |

### 왜 C/C++ 불일치인가

- 이 구조체들은 원래 C 구조체였다. `.c` 파일이 `g++ -std=c++17`로 컴파일되면서(2017년 `4feb3eb3a6`, CBRD-21142) 개발자가 `std::atomic` 멤버, 생성자, 소멸자, deleted copy를 추가할 수 있게 되었다. 할당 코드는 C 시절 관용구 그대로 남았다.
- C++에서 객체 수명은 생성자 호출로 시작한다. 생성자를 거치지 않은 `malloc` 메모리를 객체로 쓸 수 있는 경우는 implicit-lifetime 타입(스칼라, 소멸자가 사용자 정의되지 않은 aggregate, 또는 사소한 생성자와 사소하고 삭제되지 않은 소멸자를 가진 클래스)뿐이다. 이 규칙(P0593)은 C++20에서 도입되어 이전 표준에도 소급 적용되었다. 사용자 정의 생성자와 소멸자가 있는 타입(#2, #6, #1의 `lock_group`)은 C++17에서도 이 조건을 만족하지 않으므로 지금도 형식상 UB다.
- `std::atomic`만 추가된 C 구조체(#4)는 C++17 libstdc++에서 `std::atomic<정수|포인터>`의 기본 생성자와 소멸자가 사소하므로 implicit-lifetime으로 볼 수 있어, 지금은 적법하거나 적법에 가깝다. C++20에서는 판정이 바뀔 수 있다. `std::atomic` 기본 생성자가 값 초기화를 하게 되어 사소하지 않게 되고, 사용자 선언 생성자가 있는 구조체는 aggregate가 아니게 된다(P1008). 예를 들어 `LOG_ZIP`은 `= default`/`= delete` 생성자를 선언하므로 C++20에서 aggregate가 아니고, NSDMI 때문에 기본 생성자도 사소하지 않다. 타입별 판정은 추정이며 ANALYSIS 확인 사항이다.
- 대부분 동작하는 이유: 생성자가 하는 일이 `pthread_mutex_init`, 포인터 0 초기화 정도이고 할당 코드가 이를 손으로 반복한다. glibc NPTL의 `pthread_mutex_t`/`pthread_cond_t`와 libstdc++ `std::atomic`은 자기 주소를 담지 않으므로 비트 단위 이동도 결과적으로 문제가 없다.

### 1. `realloc`이 살아 있는 `lock_group` 객체를 옮긴다 (B-2)

- `lock_expand_tran_lock_slots()`가 `realloc (lk_Gl.tran_lock_table, ...)`(`lock_manager.c:1506`)로 트랜잭션 lock 테이블을 늘린다. 각 슬롯의 `group`은 `placement_new (&tran_lock->group, tran_index)`(`:1467`)로 생성된 `lock_group`이다. 이 클래스는 사용자 정의 생성자와 소멸자, deleted copy, `pthread_mutex_t`, `pthread_cond_t`, 여러 `std::atomic` 멤버를 가진다(`src/transaction/lock_group.hpp:74-80, 157-170`).
- 함수 주석(`:1490`)이 스스로 이렇게 적고 있다: "Moving an initialized mutex is not portable - the Windows pthread_mutex_t carries a pointer to itself". 안전성 근거는 복구 중 단일 스레드라는 정지 상태뿐이다.
- 서버 빌드에서는 `src/base/memory_cwrapper.h:203`의 `#define realloc(ptr, sz) cub_realloc(...)` 때문에 GCC가 비자명 타입의 `realloc`을 경고하지 못한다. 최소 재현에서 builtin `realloc`은 경고했고 wrapper 호출은 경고하지 않았다.
- 등급: glibc에서는 Low이고, self-pointer mutex를 쓰는 플랫폼에서는 High다.

### 2. lock-free hash 엔트리 6종의 숨은 구 경로가 생성자 없이 `malloc`한다 (B-3)

| 타입 | 생성자/소멸자 | 구 경로 `f_alloc` (생성자 미호출) |
|---|---|---|
| `dwb_slots_hash_entry` | `double_write_buffer.cpp:246-254` | `double_write_buffer.cpp:1273` |
| `fpcache_ent` | `filter_pred_cache.c:247-255` | `filter_pred_cache.c:266` |
| `lk_res` | `lock_manager.c:1038-1046` | `lock_manager.c:1052` (`:1067`에서 소멸자 없이 `free`) |
| `session_state` | `session.c:265-279` | `session.c:291` |
| `spage_save_head` | `slotted_page.c:262-270` | `slotted_page.c:283` |
| `xasl_cache_ent` | `xasl_cache.c:597-613` | `xasl_cache.c:634` |

- 경로 선택은 `src/thread/thread_lockfree_hash_map.hpp:132-140`에서 한다. 숨은 파라미터 `new_lfhash`(기본값 `true`, `system_parameter.c:4623-4628`)가 `false`일 때만 구 경로(`lock_free.c:640` `edesc->f_alloc ()`)를 탄다. 신 경로는 `lockfree_freelist.hpp:207` `new (std::nothrow) free_node ()`로 정상 생성한다.
- 이미 어긋남(drift)이 생겼다. `xcache_entry_alloc()`은 `list_ht_no = -1`을 설정하지만(`xasl_cache.c:644`), 생성자(`:597-603`)는 설정하지 않는다.
- 같은 코드베이스의 올바른 예: `serial_cache_entry_alloc()`은 `return placement_new (entry);`(`serial.c:3471`), `serial_cache_entry_free()`는 `->~serial_entry ()`(`serial.c:3481`)를 쓴다.

### 3. `or_attribute` 생성자를 `calloc` 5곳이 우회한다 (B-4)

- 생성자(`object_representation_sr.h:135-140`)는 `auto_increment.serial_obj = oid_Null_oid`, `cached_num = -1`("-1 = unresolved")을 설정한다. `or_auto_increment`는 `std::atomic` 3개를 가진다(`:83-88`).
- `(OR_ATTRIBUTE *) calloc (...)`(`object_representation_sr.c:2456, 2467, 2478, 3043, 3238`)는 생성자를 부르지 않는다. 손으로 보정하는 곳은 현재 representation의 `rep->attributes` 하나뿐이다(`:2568-2570`). 나머지 배열에서는 `serial_obj`가 `{0,0,0}`이 되는데, `OID_ISNULL`은 `pageid == -1`을 검사하므로 이 값은 NULL OID가 아니다. `cached_num`도 -1이 아닌 0이 된다.
- 이 값을 읽는 곳(`heap_file.c`의 auto increment 경로)은 항상 현재 representation의 `attributes`를 쓰므로 현재는 도달하지 않는다(Survey 확인).

### 4. `std::atomic` 멤버가 생긴 C 구조체를 생성 없이 `malloc`/`memset`한다 (B-5)

- `css_conn_entry`: `std::atomic` 5개(`connection_defs.h:574-579`), `malloc`(`connection_sr.c:460`).
- `OR_INDEX`: `std::atomic<UINT64> repl_key_digest`(`object_representation_sr.h:212`), `malloc`과 `memset ((void *) ...)`(`object_representation_sr.c:2349-2356`). 주석이 "all zero is also the 'not computed' value of repl_key_digest, a lock-free atomic word"라고 적어 `std::atomic`의 내부 표현에 기대고 있음을 보여 준다.
- `DISK_CACHE`: `std::atomic<DISK_STAB_SNAPSHOT *> stab_snapshots[]`(`disk_manager.c:219`), `malloc`(`:2761`).
- `PGBUF_BCB`: `malloc`(`page_buffer.c:6287`) 뒤 멤버 하나만 `placement_new (&bufptr->atomic_latch, 0)`(`:6325`)한다.
- `LOG_ZIP`: NSDMI와 deleted copy(`log_compress.h:54-67`), `malloc`(`log_compress.c:313`) 뒤 NSDMI 값을 손으로 반복한다(`:318-320`).

### 5. `LOG_HEADER`를 deleted assignment가 있는데도 `memcpy`한다 (B-6)

- `LOG_HEADER`의 `append_lsa`, `eof_lsa`는 `LOG_LSA_ATOMIC`이다(`log_storage.hpp:139, 161`). `log_lsa_atomic`은 대입 연산자를 delete하지만 디스크 이미지를 유지하려고 의도적으로 trivially copyable로 고정되어 있다(`log_lsa.hpp:77-96`, `static_assert`). 따라서 `memcpy`가 이 타입을 복사하는 설계상 의도된 방법이다.
- 남은 질문은 동시성이다. `log_lsa.hpp:68-72` 주석에 따르면 이 필드는 자기 lock을 잡고 갱신하고 다른 스레드는 lock 없이 읽는다. writer가 LOG_CS write mode 없이 `append_lsa`/`eof_lsa`를 저장할 수 있다면, 헤더 전체 `memcpy`(`log_manager.c:9871`은 LOG_CS read mode)가 원자적 저장과 경합해 복사본의 LSA가 찢어질 수 있다. 증명되지 않았으므로 ANALYSIS 확인 사항이다.

### 6. `AREA_BLOCK`의 `lockfree::bitmap`이 생성도 소멸도 되지 않는다 (B-8)

- `struct area_block { LF_BITMAP bitmap; char *data; }`(`area_alloc.h:51-55`)이다. `lockfree::bitmap`은 사용자 정의 생성자와 소멸자, `std::atomic` 3개를 가진다(`lockfree_bitmap.hpp:43-71`).
- `area_alloc_block()`은 `malloc`(`area_alloc.c:302`) 뒤 생성자 대신 `bitmap.init (...)`(`:314`)을 부르고, 해제 경로는 `bitmap.destroy ()` 뒤 `free`한다. `init()`/`destroy()`가 생성자/소멸자를 그대로 반복하므로 동작한다.

### 7. 비표준 레이아웃 scan ID union에서 `offsetof`를 쓰고 `-Winvalid-offsetof`를 억제한다 (B-9)

- `scan_id_struct`의 union에 `HEAP_SCAN_ID`, `PARALLEL_HEAP_SCAN_ID`, `PARALLEL_INDEX_SCAN_ID`, `INDX_SCAN_ID`가 함께 있다(`scan_manager.h:706-714`). 공통 앞부분의 mirror 레이아웃은 `static_assert (offsetof (...) == offsetof (...))`로 고정하고, 경고는 `#pragma GCC diagnostic ignored "-Winvalid-offsetof"`(`scan_manager.h:534, 549`)로 끈다.
- `heap_scancache`가 `public:`/`private:`를 섞어(`heap_file.h:161, 195`) 이 타입들은 standard-layout이 아니다. C++의 common initial sequence 보장은 standard-layout 구조체에만 적용되므로, 한 union 멤버의 필드를 다른 멤버로 읽는 동작은 GCC/Clang 레이아웃에 의존한다. `static_assert`는 레이아웃 변화는 잡지만 최적화기의 aliasing 가정은 잡지 못한다.

### 범위 밖과 관련 이슈

- `(void *)` 캐스트 20곳, `realloc` 매크로, pragma로 `-Wclass-memaccess`/`-Winvalid-offsetof` 경고가 가려진 문제(B-1)는 [CBRD-28961](https://jira.cubrid.org/browse/CBRD-28961) 하위의 경고 게이트 복구 Sub-task에서 다룬다. 이 Sub-task는 경고가 가리키는 대상 코드의 수명 규칙 정리를 맡는다.
- 관련 이슈: [CBRD-28317](https://jira.cubrid.org/browse/CBRD-28317) (Resolved)이 `log_lsa_atomic`의 복사 생성자를 `= default`로 명시하고 trivially copyable을 유지했다. #5는 그 설계 위에서 남은 헤더 `memcpy`의 동시성 질문만 다룬다.
- 단위 테스트 전용 `unittests_snapshot.c`의 `LOG_TDES` memset(B-7)은 테스트 코드이고, 그 지점의 `(void *)` 캐스트를 제거할 때 함께 고쳐야 하므로 위 경고 게이트 복구 Sub-task에서 다룬다.
- 검증된 정상 사례(참고용): hash join task, `memoize::storage`, `parallel_query::worker_manager`, `qexec_gby_px` 등 17개 타입은 이미 `placement_new`와 명시적 소멸자를 짝지어 쓴다. broker 공유 메모리 타입과 `qsort` 45곳은 모두 trivially copyable이다.

### Definition of done

- 7개 패턴 각각에 대해 수정, 삭제(예: lock-free hash 구 경로), 또는 근거를 남긴 유지 중 하나가 ANALYSIS에서 결정되고 반영된다.
- 수정한 지점은 할당 직후 생성하고 해제 직전 소멸하며, 해당 지점의 `(void *)` 캐스트를 빼도 `-Wclass-memaccess`가 나오지 않는다.
- #5의 동시성 질문에 대해 writer 경로의 LOG_CS 보유 여부가 확인되어 기록된다.
- 외부 동작 변화가 없으므로 기존 `ctest`와 회귀 테스트 통과로 검증한다.

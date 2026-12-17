# [Build] C++로 컴파일되는 .c 파일에서 꺼진 경고 게이트 복구 (-Wclass-memaccess 가림, -Wmissing-declarations, -fstack-protector-strong)

**한 줄 요약**: 상위 [CBRD-28961](https://jira.cubrid.org/browse/CBRD-28961)의 경고 억제 제거 범위 중 `-Wno-*` 플래그로 드러나지 않는 두 축을 다룬다. 하나는 `(void *)` 캐스트, `realloc` 매크로, pragma가 `-Wclass-memaccess`/`-Winvalid-offsetof`를 코드 수준에서 가리는 문제다. 다른 하나는 C 전용 플래그 `-Wmissing-prototypes`와 `-fstack-protector-strong`이 C++로 컴파일되는 `.c` 파일에 전혀 적용되지 않는 문제다. 두 축을 정리해 C++ TU의 경고 게이트를 복구하는 Sub-task다.

## Issue Triage

**이슈 수행 목적**: C++로 컴파일되는 엔진 `.c` 파일에서도 (1) 비자명 C++ 타입에 대한 `memset`/`memcpy`/`realloc`을 컴파일러가 진단하고, (2) 선언 없는 외부 함수와 (3) Debug/OptDebug 빌드의 스택 버퍼 넘침을 C 파일과 같은 수준으로 잡게 한다.

**이슈 수행 이유**: 전체 C++ TU 1,533개에 GCC `-Wclass-memaccess`를 돌리면 0건이 나온다. 하지만 코드가 깨끗해서가 아니다. `memset`/`memcpy` 대상 인자 20곳에 붙은 `(void *)` 캐스트가 경고를 끄고 있고, 캐스트를 빼면 시험한 5곳 모두에서 경고가 다시 난다. 서버 빌드의 `#define realloc` 치환은 GCC의 `realloc` 검사를 우회하고, `scan_manager.h`의 pragma는 `-Winvalid-offsetof`를 끈다. 또 `CMakeLists.txt`는 `-Wmissing-prototypes`와 `-fstack-protector-strong`을 C 플래그에만 넣는다. 그래서 g++ 컴파일 엔트리 1,533개 중 이 플래그를 받는 엔트리는 0개다. C++ 대응 플래그인 `-Wmissing-declarations`로 한 번 돌려 보면 30개 파일에서 선언 없는 외부 함수 58개가 나온다.

**영향**: 비자명 구조체(`LK_TRAN_LOCK`, `OR_INDEX`, `LOG_HEADER` 등)에 `std::string`이나 mutex 멤버가 추가되어도 컴파일러가 알리지 않는다. 선언 없는 외부 함수 58개는 `verify_test`, `parse_target_vfid`, `fn_fetch` 같은 일반적인 이름으로 공유 라이브러리 전역 이름 공간에 노출된다. 그중 19개는 정의 파일이 자기 선언 헤더를 include하지 않아 선언과 정의의 일치를 컴파일러가 확인하지 못한다. Debug/OptDebug 빌드에서는 엔진 코드 대부분이 stack protector 없이 테스트된다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. (ANALYSIS 후보: 캐스트 제거와 함께 필요한 지점은 placement new로 바꾸거나 이름 있는 예외로 모은다. 58개 함수를 정리한 뒤 C++ 플래그에 `-Wmissing-declarations`를 추가하고, `CMAKE_CXX_DEBUG_FLAGS`/`CMAKE_CXX_OPTDEBUG_FLAGS`에 `-fstack-protector-strong`을 추가한다.)

---

## Description

상위 [CBRD-28961](https://jira.cubrid.org/browse/CBRD-28961) (`[Epic] CUBRID remove warning flags`)의 Sub-task다. 원인이 `.c` 파일의 C++ 컴파일에 있으므로 Epic [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) (`[Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리`)와도 관련된다. 기준은 `develop` `ee957d8b63`, GCC 11.5, Linux x86-64이다.

### 왜 C/C++ 불일치인가

- CUBRID는 2017년(`4feb3eb3a6`, CBRD-21142)부터 엔진 `.c` 파일 대부분을 `g++ -std=c++17`로 컴파일한다. 컴파일 DB 기준 `.c` 엔트리는 C++ 947건, 진짜 C 12건(고유 파일 6개)이다. `CMakeLists.txt` 경고 플래그 정책은 C 컴파일을 전제로 짜여 있어, C 쪽 플래그는 이제 거의 아무 파일에도 적용되지 않는다.
- `-Wclass-memaccess`는 C++에만 있는 경고다. C 구조체에 C++ 멤버가 들어가면서 의미가 생겼는데, C 시절 습관대로 붙인 `(void *)` 캐스트와 C 할당 함수 매크로가 이 경고를 막고 있다.

### 1. `-Wclass-memaccess`/`-Winvalid-offsetof`가 코드 수준에서 가려져 있다 (B-1)

| 가리는 방식 | 위치 | 확인 내용 |
|---|---|---|
| `memset`/`memcpy` 대상 인자의 `(void *)` 캐스트 20곳 | `lock_manager.c:1463`, `object_representation_sr.c:2356`, `query_executor.c:8033-8035, 8717, 8791, 8796`, `log_page_buffer.c:1569, 1631, 1692, 1775`, `log_manager.c:9871, 9898`, `log_applier.c:10169`, `bestspace.cpp:211, 223, 254, 266`, `unittests_snapshot.c:235` | libclang 타입 trait 스캔으로 대상 타입이 비자명함을 확인. 캐스트만 뺀 복사본을 같은 옵션으로 컴파일하면 5곳 중 5곳에서 경고가 다시 남 |
| SERVER_MODE의 할당 함수 매크로 | `src/base/memory_cwrapper.h:201-205` (`#define realloc(ptr, sz) cub_realloc(ptr, sz, __FILE__, __LINE__)` 등) | GCC는 builtin `realloc`만 검사한다. 최소 재현에서 비자명 타입의 `realloc`은 경고가 났고 `cub_realloc` 호출은 경고가 나지 않음. 그래서 `lock_manager.c:1506`의 `lock_group` 이동이 진단되지 않음 |
| pragma | `src/query/scan_manager.h:534, 549` (`#pragma GCC diagnostic ignored "-Winvalid-offsetof"`) | 비표준 레이아웃 scan ID 구조체의 `offsetof` `static_assert`를 위해 경고를 끔 |

- 캐스트 제거 재현에서 다시 난 경고 5건: `lock_manager.c:1463`(`LK_TRAN_LOCK`, no trivial copy-assignment), `object_representation_sr.c:2356`(`OR_INDEX`), `query_executor.c:8033`(`regu_variable_list_node`, non-trivial type), `log_page_buffer.c:1775`(`LOG_HEADER` memcpy), `unittests_snapshot.c:235`(`LOG_TDES`).
- 캐스트 의도가 주석에 드러난 곳도 있다. `unittests_snapshot.c:231-234`는 "Using memset() on LOG_TDES is not appropriate ... we ensure that no compile warnings are triggered."라고 적는다.
- 이 경고가 유효하다는 근거도 트리에 있다. `page_buffer.c:935-937`과 `log_page_buffer.c:1393`은 이 경고가 나자 memset을 placement new로 바꿨다고 주석에 적는다.
- 20곳 중 일부는 실제로 무해하다(예: NSDMI만 있는 `regu_variable_list_node`, trivially copyable인 `bestspace` bitmap, 설계상 trivially copyable인 `LOG_HEADER`). 그래서 일괄로 캐스트만 빼면 `-Werror` Release 빌드가 깨진다. 각 지점은 (a) 대상 코드를 C++ 수명 규칙에 맞게 고치거나, (b) 이름 있는 예외(예: 타입 trait을 `static_assert`로 검사하는 helper)로 옮겨야 한다.

### 2. C 전용 플래그가 C++ TU에 적용되지 않는다 (D-5, A-9)

- `CMakeLists.txt:643, 646`: `-Wmissing-prototypes`가 `CMAKE_C_FLAGS`에만 있다. `CMAKE_CXX_FLAGS`(`:644, 647`)에는 C++ 대응 플래그 `-Wmissing-declarations`가 없다.
- `CMakeLists.txt:238, 248`: `-fstack-protector-strong`이 `CMAKE_C_DEBUG_FLAGS`/`CMAKE_C_OPTDEBUG_FLAGS`에만 있고, `CMAKE_CXX_DEBUG_FLAGS`(`:240`)/`CMAKE_CXX_OPTDEBUG_FLAGS`(`:250`)에는 없다.
- 컴파일 DB 집계: g++ 엔트리 1,533개(그중 `.c` 947개) 중 두 플래그를 받는 엔트리는 0개다. gcc 엔트리 12개는 모두 두 플래그를 받는다.
- `-fstack-protector-strong` 이력: `90779d5167`(2026-04-14, CBRD-26698)이 처음 `CMAKE_C_COMMON_FLAGS`에 넣었고, `CMAKE_CXX_COMMON_FLAGS`가 이 변수를 이어받으므로 이때는 C++ TU에도 적용되었다. `c51fed13ef`(2026-04-29, "debug build option change")가 이를 `CMAKE_C_DEBUG_FLAGS`로 옮기면서 C++ 쪽 Debug 변수에는 넣지 않았고, `dab6cf7c38`(CBRD-27049, OptDebug 추가)도 같은 배치를 따랐다. 의도는 "Debug 빌드에만 적용"으로 보이며, C++ TU에서 빠진 것은 의도하지 않은 결과로 추정한다(ANALYSIS에서 원 작성자 확인).
- `-Wmissing-prototypes` 이력: `65faec3041`(2019, "fix -Wmissing-prototypes warning")은 진짜 C로 남은 `cm_broker_jni.c`만 고쳤다. 이 경고가 C 파일에서만 나기 때문이다.

### 3. `-Wmissing-declarations` 한 번 실행 결과: 30개 파일, 58개 함수

C++ 컴파일 `.c` 엔트리 947개 전체에 `g++ -fsyntax-only -Wmissing-declarations`를 실행했다(실패 0건). 58개 함수는 모두 `.c` 파일에 있고 헤더나 `.cpp`에서는 0건이다.

| 분류 | 개수 | 예 |
|---|---:|---|
| 정의 파일 안에서만 쓰임 (static이어야 함) | 38 | `log_manager.c:10953-11443, 15988` daemon init 함수들, `page_buffer.c:18547-18607` `pgbuf_*_daemon_init`, `file_manager.c:12144` `parse_target_vfid`, `parser_support.c:1152` `pt_is_group_concat`(참조 없음), `keyword.c:932` `verify_test` |
| 선언 헤더를 정의 파일이 include하지 않음 | 19 | `statistics_sr.c:112` `xstats_update_statistics`와 `xserver_interface.h`, `db_macro.c:1920-2093` `db_domain_*` 9개와 `dbi.h`, `cas_cgw_function.c:790` `fn_fetch`와 `cas_function.h` |
| 다른 파일의 지역 `extern` 선언으로만 쓰임 | 1 | `object_primitive.c:11125` `data_readval_string` (`load_object.c`) |

- 모듈별: storage 13, transaction 12, compat 10, executables 5, object 3, base 3, query 3, parser 3, api 2, loaddb/broker/connection/session 각 1.
- C에서는 선언과 정의가 어긋나도 링크가 되어 조용한 UB가 된다. C++에서는 이름 mangling 때문에 대부분 링크 오류로 드러나므로 위험은 C보다 작다. 남는 비용은 일반적인 이름의 외부 심볼이 공유 라이브러리 사이에 노출되어 생기는 ODR과 심볼 interposition 위험이다. 또 static이 아니어서 미사용 함수 경고와 최적화를 받지 못한다.
- 같은 실행에서 나온 다른 C++ 경고는 모두 Low이고 대부분 헤더에 있다: `-Wnon-virtual-dtor` 14, `-Wsuggest-override` 8, `-Wextra-semi` 4. 추가 여부는 ANALYSIS에서 정한다.

### 다른 Sub-task와의 경계

- [CBRD-29049](https://jira.cubrid.org/browse/CBRD-29049) (Wave 1): `build.sh`의 Clang 억제 4종(`-Wno-non-pod-varargs` 포함), `CMakeLists.txt`의 `-Wno-cast-qual`/`-Wno-unused-result`, `-Wno-unknown-pragmas`를 제거하고 GCC 16/Clang 22·23 고신호 경고를 정리한다. 이 Sub-task는 `-Wno-*` 플래그를 지우는 작업이 아니다. 코드 수준 가림(캐스트, 매크로, pragma)을 걷어 내고, C++ TU에 빠진 플래그(`-Wmissing-declarations`, `-fstack-protector-strong`)를 추가한다. `CMakeLists.txt:643-647`의 같은 줄을 고치므로 반영 순서만 조율한다.
- [CBRD-29051](https://jira.cubrid.org/browse/CBRD-29051) (Wave 3, `-Wno-unused-function` 제거): 58개 중 38개를 static으로 바꾸면 참조가 없는 함수(예: `pt_is_group_concat`, `verify_test`)는 `-Wunused-function` 대상이 된다. 두 Sub-task 중 먼저 반영하는 쪽이 이 함수들을 삭제하거나 가드를 맞추도록 조율한다.
- Epic CBRD-29099의 "비자명 C++ 타입에 대한 C 메모리 연산" Sub-task: `lock_group` `realloc`, lock-free hash 구 경로, `or_attribute` `calloc`, `std::atomic` 멤버 구조체, `LOG_HEADER` `memcpy`, `AREA_BLOCK` bitmap, scan ID `offsetof`의 대상 코드를 C++ 수명 규칙에 맞게 고친다. 이 Sub-task의 캐스트, 매크로, pragma 제거는 그 수정에 의존한다. 순서는 대상 코드 수정이 먼저이거나, 같은 PR에서 함께 한다. 테스트 전용 `unittests_snapshot.c:235`의 `LOG_TDES` memset 수정은 이 Sub-task가 맡는다.

- 관련 이슈: [CBRD-26698](https://jira.cubrid.org/browse/CBRD-26698)이 `-fstack-protector-strong`을 도입하고 Debug 전용으로 옮겼다. [CBRD-27004](https://jira.cubrid.org/browse/CBRD-27004) (Closed)의 코멘트도 `-fstack-protector-strong`을 포함한 보안 강화 빌드 옵션을 권고했다. Release 빌드 적용 여부는 이 Sub-task 범위가 아니다.

### Acceptance Criteria

- `memset`/`memcpy` 대상 인자의 `(void *)` 캐스트가 비자명 타입 20곳에서 제거되거나, 타입 trait을 검사하는 이름 있는 예외로 바뀐다.
- SERVER_MODE `realloc` 매크로 경로에서도 비자명 타입의 `realloc`이 진단되거나, 대체 검사(예: 타입이 있는 `cub_realloc` wrapper의 `static_assert`)가 ANALYSIS에서 정해져 반영된다.
- `scan_manager.h`의 `-Winvalid-offsetof` pragma가 제거되거나, 유지 근거가 주석과 이슈에 기록된다.
- 58개 함수가 정리되고(static 38, 헤더 include 19, 선언 이동 1), `CMAKE_CXX_FLAGS`의 Debug와 Release 분기에 `-Wmissing-declarations`가 추가된다.
- `CMAKE_CXX_DEBUG_FLAGS`/`CMAKE_CXX_OPTDEBUG_FLAGS`에 `-fstack-protector-strong`이 추가된다.
- GCC 11.5 Debug와 Release(`-Werror`) 빌드가 새 경고 없이 완료되고, 상위 Epic이 정한 Clang/GCC 16 환경과 CUBRID GitHub Actions CI가 통과한다.

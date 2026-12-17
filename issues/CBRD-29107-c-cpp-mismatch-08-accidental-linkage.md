# [C/C++][Build] C++ 링키지 규칙에 우연히 기대어 링크되는 4곳을 명시적인 구조로 바꾼다

**한 줄 요약**: `.c` 파일이 C++ 로 빌드되면서, 일부 심볼 연결이 C/C++ 의 `inline`, `const`, 이름 mangling 규칙에 우연히 맞아떨어져 동작하고 있다(`chartype.h` inline 함수, 생성 timezone/locale 라이브러리, 라이브러리 간 mangled 이름 참조, `dlsym` 유틸리티 조회). 이 4곳을 문서화하거나 링크 시점에 검증되는 구조로 바꾸는 Sub-task 다.

## Issue Triage

**이슈 수행 목적**: 지금은 동작하지만 무관해 보이는 변경(파일 하나의 언어 변경, 마지막 C++ 호출자 제거, 헤더 선언 위치 이동)으로 깨질 수 있는 심볼 연결을 찾아, 깨지면 빌드나 테스트에서 바로 드러나게 하거나 의존 자체를 없앤다.

**이슈 수행 이유**: 아래 4곳은 모두 develop `ee957d8b63` 에서 정상 동작한다. 그러나 각각 "C++ 의 weak COMDAT 복사본이 C TU 의 미해결 심볼을 채운다", "생성 파일이 C 로 빌드되어 `const` 가 외부 링키지를 갖는다", "양쪽 라이브러리가 모두 C++ 라 mangled 이름이 일치한다", "`extern "C"` 블록 안에 선언되어 있어 `dlsym` 이 찾는다"는 우연한 조건에 기댄다. 공유 라이브러리를 `--no-undefined` 없이 링크하므로 조건이 깨지면 빌드가 아니라 실행 시점(`dlopen`, 첫 호출, `dlsym`)에 실패한다.

**영향**: 현재 사용자에게 보이는 결함은 없다. 개발자가 C→C++ 이관, 헤더 정리, 라이브러리 분리 같은 작업을 할 때 이 조건을 모르고 바꾸면 timezone 로딩 실패, 유틸리티 실행 실패, dblink 2PC 의 `undefined symbol` 같은 실행 시점 오류가 나고, 빌드와 CI 는 통과할 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 항목별로 코드에서 확인한 후보를 각 절에 적었다.

---

## Description

상위 Epic [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) (`[Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리`)의 Sub-task 08이다. C/C++ 링키지 규칙의 차이에 우연히 기대는 심볼 연결 4곳을 묶어 다룬다.

| # | 모듈 | 대상 함수 | 소스 위치 | 근거/검출 도구 |
|---|---|---|---|---|
| 1 | base (csql parser 의 진짜 C TU) | `char_isspace` 등 plain `inline` 14개 | `src/base/chartype.h:59-115` | `nm` (`csql_grammar.c.o`, `csql_lexer.c.o` 의 `U char_isspace`, C++ 오브젝트 23개의 `W char_isspace`) |
| 2 | base (timezone/locale 생성기) | `tz_country_count`, `tz_countries` 등 생성 `const` 심볼 | `src/base/tz_compile.c:4240-4259`, `src/base/locale_support.c:264,272` | `gcc -x c` 와 `g++ -x c++ -fpermissive` 로 생성 파일을 어셈블해 `.globl` 수 비교 |
| 3 | query (dblink 2PC), cm_common | `cci_xa_prepare`, `cci_xa_end_tran`, `uc_br_info` 등 15개 | `src/query/dblink_2pc.c:33,135,379`, `src/broker/broker_admin_so.h:202-213` | `nm -D --undefined-only`, `readelf -d`, CMake 파일의 `--no-undefined` 검색 |
| 4 | executables (유틸리티) | `createdb`, `loaddb_user` 등 `ua_Utility_Map` 의 이름 | `src/executables/utility.h:1948-2069`, `src/executables/util_admin.c:1046-1066,1220`, `src/executables/util_support.c:121` | 코드 확인, `nm -D` 로 unmangled export 확인 |

### 1. `chartype.h` 의 plain `inline` 을 진짜 C TU 가 쓴다

- `src/base/chartype.h:34-37` 이 `extern "C"` 블록을 열고, `:59-115` 에 `inline int char_isspace (int c) {...}` 등 plain(non-static) `inline` 정의 14개를 둔다. 진짜 C 로 빌드되는 `csql_grammar.c`, `csql_lexer.c` 가 이 헤더를 include한다.
- C99/C11 에서 plain `inline` 정의는 외부 정의가 아니다. 인라인되지 않은 호출은 다른 TU 가 제공해야 하는 외부 심볼을 참조한다. C++ 에서는 같은 정의가 각 TU 에 weak(COMDAT) 복사본을 만든다.
- Debug 플래그에는 `-fno-inline` 이 있다(`CMakeLists.txt:239`). 그래서 `csql_grammar.c.o`, `csql_lexer.c.o` 는 `U char_isspace` 를 갖는다. 이 심볼은 `libcubridsa` 의 C++ 오브젝트 23개(`object_domain.c.o`, `schema_manager.c.o` 등)가 우연히 내보내는 `W char_isspace` 로 채워진다. Release(`-O2`, `-fno-inline` 없음)에서는 호출이 인라인되어 참조가 없다(서베이 확인).
- 깨지는 조건: C 만으로 이루어진 타깃이 `chartype.h` 를 쓰거나, 마지막 비인라인 C++ 호출자가 사라지면 Debug 빌드에서 링크(공유 라이브러리라면 로드)가 실패한다.
- 후보: C TU 가 보는 헤더 정의는 `STATIC_INLINE`(`src/base/porting_inline.hpp:37`)으로 바꾸거나, `chartype.c` 에 C99 외부 정의를 둔다.

### 2. 생성 timezone/locale 라이브러리는 C 로 빌드되어야 한다

- `src/base/tz_compile.c:4240-4259` 은 `const int tz_country_count = %d;`, `const TZ_COUNTRY tz_countries[] = {` 같은 파일 스코프 `const` 정의를 생성한다(Linux 에서 `SHLIB_EXPORT_PREFIX` 는 빈 문자열, `tz_support.h:53,57`). 로더는 이 이름을 `dlsym` 으로 찾는다(`tz_support.c:183` `TZ_GET_SYM_ADDR`, `:315` `TZLIB_GET_VAL (tzd->country_count, "tz_country_count", ...)`).
- locale 라이브러리도 같은 방식이다: `src/base/locale_support.c:264,272` 가 `"const char " valname "_%s[] = "` 를 생성한다.
- C++ 에서는 namespace 스코프 `const` 객체가 internal linkage 를 가진다. 서베이에서 생성된 `timezones.c` 를 어셈블한 결과 `gcc -x c` 는 `.globl` 16개, `g++ -x c++ -fpermissive` 는 1개(`tz_timezone_names`, const 가 아닌 포인터 배열)만 내보냈다. `g++` 기본 모드에서는 타입 변환 오류로 컴파일되지 않는다.
- 현재는 `timezones/CMakeLists.txt` 가 `generate_timezone.cpp` 에만 `LANGUAGE CXX` 를 주고 생성 파일은 기본값(C)으로 빌드한다. 사용자 재빌드 스크립트도 `gcc` 또는 `cl /TC` 를 쓴다(`timezones/tzlib/build_tz.sh:40-51`, `locales/loclib/build_locale.sh`, `timezones/tzlib_win_x64/makefile:14`, `locales/loclib_win_x64/makefile:14`). 이 제약을 설명하는 주석이나 문서는 없다.
- 깨지는 조건: "모든 소스를 C++ 로" 같은 일괄 변경이 생성 파일에도 적용되면 timezone/locale 로딩이 실행 시점에 실패한다.
- 후보: 두 생성기가 `extern const ...` 를 내보내게 한다(C 와 C++ 모두에서 외부 링키지). `timezones/CMakeLists.txt` 와 locale 빌드 설정에 C 로 남겨야 하는 이유를 주석으로 남긴다.

### 3. 라이브러리 간 mangled 이름 참조와 `--no-undefined` 부재

- **dblink 2PC → CCI**: `src/query/dblink_2pc.c:33` 이 `cci_xa.h` 를 include하고 `:135` `cci_xa_prepare`, `:379` `cci_xa_end_tran` 을 부른다. `cci_xa.h` 에 `extern "C"` 가 없어 `libcubrid.so` 와 `libcubridsa.so` 는 `cci_xa_prepare(int, xid_t*, T_CCI_ERROR*)` 를 mangled 이름으로 참조하고, `libcascci.so.11.2`(`NEEDED`)가 같은 mangled 이름을 export해서 연결된다. mangled 이름에는 구조체 태그 `xid_t` 가 들어가는데, 이 구조체는 `src/base/xa_xid.h` 와 `cubrid-cci/src/cci/cci_xa.h` 두 곳에 따로 정의되어 있다(현재는 같음). 헤더에 `extern "C"` 를 추가하는 것은 Sub-task 01에서 다룬다.
- **libcmstat → libbrokeradmin**: `libcmstat.so` 는 `uc_br_info(t_br_info**, char*)`, `uc_start(char*)`, `util_log_write_errid(int, ...)` 등 15개를 mangled 이름으로 참조하고, `NEEDED libbrokeradmin.so.11.5` 로 해석한다. 선언 헤더 `src/broker/broker_admin_so.h:202-213` 은 Windows 용 `DLL_EXPORT` 를 붙인 C 스타일 공유 라이브러리 API 지만 `extern "C"` 가 없다.
- CMake 파일과 생성된 `build.ninja` 어디에도 `-Wl,--no-undefined` 나 `-z defs` 가 없다. 공유 라이브러리의 링키지 불일치는 링크 시점이 아니라 `dlopen` 이나 첫 호출에서 드러난다.
- 깨지는 조건: 한쪽 라이브러리만 C 로 빌드되거나, 한쪽 헤더에만 `extern "C"` 가 추가되거나, 두 `xid_t` 정의가 달라지면 실행 시점에 `undefined symbol` 이 난다.
- 후보: `broker_admin_so.h` 에 `extern "C"` 를 추가하거나 의도된 C++ API 로 명시한다. 공유 라이브러리를 `-Wl,--no-undefined` 로 링크하고 필요한 링크 의존을 명시한다. XID 정의를 하나로 합친다.

### 4. 유틸리티 함수의 `dlsym` 조회가 `utility.h` 의 `extern "C"` 블록에 의존한다

- `src/executables/util_admin.c:1046-1066` 의 `ua_Utility_Map` 은 `"createdb"`, `"loaddb_user"` 같은 함수 이름을 문자열로 가진다. `util_admin.c:1220` → `util_support.c:121` 의 `dlsym (library_handle, symbol_name)` 이 C++ 로 빌드된 `libcubridsa`/`libcubridcs` 에서 이 이름을 찾는다.
- 이 조회는 `src/executables/utility.h:1948-2069` 가 선언을 `extern "C"` 로 감싸고 있어서만 동작한다. 서베이에서 map 의 이름 44개 중 42개가 unmangled 로 export됨을 확인했다. 나머지 2개(`estimatedb_data`, 오타인 `"edtimatedb_index"`)는 정의가 `ENABLE_UNUSED_FUNCTION` 안에 있어 빠진 것이고 링키지 문제는 아니다.
- 같은 방식으로 이름에 기대는 다른 `dlsym` 사용처: `dynamic_load.c`, `schema_manager.c`(method 라이브러리), `shard_metadata.c`, `language_support.c`, `tz_support.c`.
- 깨지는 조건: 새 유틸리티 함수를 `.c` 파일(C++ 빌드)에 정의하고 `utility.h` 의 `extern "C"` 블록 밖에 선언하면 빌드는 통과하고 실행 시점에 "symbol not found"로 실패한다.
- 후보: `ua_Utility_Map` 의 모든 항목을 빌드된 라이브러리에서 `dlsym` 해 보는 ctest 를 추가하거나, 이름 조회 대신 함수 포인터 표를 쓴다.

### C/C++ 불일치인 이유

4곳 모두 원래 C 프로젝트에서는 자연스럽게 성립하던 연결이다. C 에서는 함수 이름이 곧 심볼 이름이고 파일 스코프 `const` 는 외부 링키지를 갖는다. `.c` 파일이 C++ 로 빌드되면서 이 성질은 `extern "C"` 블록, C 로 남은 일부 파일, C++ inline 의 weak 복사본에 의해서만 유지된다. 이 조건은 문서화되어 있지 않고 빌드 시점에 검증되지도 않는다.

### 관련 이슈

- [CBRD-27506](https://jira.cubrid.org/browse/CBRD-27506) (Closed): 엔진 라이브러리와 `libcascci` 가 libstdc++ 와 `porting.c` 계열 함수 심볼을 서로 가로채던 문제를 `--exclude-libs`, `-Bsymbolic-functions` 로 정리했다. 같은 라이브러리 경계의 심볼 문제지만, 이 이슈의 3번은 가로채기가 아니라 mangled 이름 일치에 기대는 의존을 다룬다.
- Sub-task 01: `cci_xa.h` 에 `extern "C"` 를 추가하는 헤더 수정을 다룬다.

## Acceptance Criteria

- 4개 항목 각각에 대해 의존을 없애거나, 의존이 깨지면 빌드 또는 ctest 가 실패하는 장치를 둔다. 둘 다 하지 않는 항목은 사유를 이슈에 기록한다.
- 생성 timezone/locale 라이브러리를 C 로 빌드해야 하는 이유가 빌드 설정 주석에 남는다(생성기를 바꾸지 않는 경우).
- timezone/locale 로딩, `cubrid createdb`/`loaddb` 등 유틸리티 실행, dblink 2PC 의 기존 테스트가 통과하고 CUBRID GitHub Actions CI 가 통과한다.

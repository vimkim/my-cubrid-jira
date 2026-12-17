# [Refactoring] C++로 컴파일되는 .c/.h 확장자를 .cpp/.hpp로 전환하는 작업 착수 제안

**한 줄 요약**: CUBRID 엔진 `src/`의 `.c`/`.h` 파일 대부분이 CMake를 통해 `g++ -std=c++17`로 컴파일되고 있음에도 확장자가 `.c`/`.h`로 남아 AI 에이전트와 정적 분석 도구(clang-tidy, Clang Static Analyzer, cppcheck)의 C 오인·분석 누락, 보안·메모리·C++ 예외 안전성 사각지대를 키우고 있어, 순수 C 및 공개 C ABI 경계를 분리한 `.c/.h -> .cpp/.hpp` 전환 작업 착수를 제안하는 이슈다.

## Issue Triage

**이슈 수행 목적**: 실제로 C++17로 컴파일되는 CUBRID 소스·헤더 파일의 확장자를 `.cpp`/`.hpp`로 일치시켜, 사람·AI 에이전트·정적 분석 도구(clang-tidy, Clang Static Analyzer, cppcheck 등)·포매터·컴파일러 경고 게이트가 파일의 실제 언어(C++)를 정확히 인식하고 검사하게 한다. 동시에 순수 C 컴파일 단위와 외부 공개 C ABI 헤더 경계를 명시적으로 분리·보존한다.

**이슈 수행 이유**: 2017년 `4feb3eb3a6`([CBRD-21142](https://jira.cubrid.org/browse/CBRD-21142)) 이후 `develop` `ee957d8b63` 기준 `src/`의 `.c` 338개 중 324개(컴파일 DB 엔트리 947건)가 `g++ -std=c++17`로 컴파일되고 213개는 이미 STL·클래스·템플릿·`new`/`delete` 등 C++ 기능을 쓰며, `src/`의 `.h` 367개 중 158개도 `.hpp` include 또는 C++ 토큰을 포함한다. 반면 확장자가 `.c`/`.h`로 남아 있어 (1) AI 에이전트가 코드 검사·수정·리뷰 시 C 코드로 오인해 실수하는 사례가 반복되고, (2) cppcheck·clang-tidy·Clang Static Analyzer·CodeQL 등 정적 분석 도구와 GNU `indent`가 파일을 C로 잘못 해석하거나 분석을 포기하며, (3) 최근 전수조사([CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093), [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099), [CBRD-29111](https://jira.cubrid.org/browse/CBRD-29111), [CBRD-29112](https://jira.cubrid.org/browse/CBRD-29112))에서 보안 취약점 방어 누락, 비자명 타입 C 메모리 연산·할당/해제 미스매치, C++ 예외 경계 누락 등이 대거 드러났다. 2025년 이후에도 새 `.c` 파일이 32개 추가되어 방치할수록 전환 비용과 결함 노출이 커진다.

**영향**: 확장자 불일치로 인해 (1) CI cppcheck에서 엔진 `.c` 파일 약 40%(141/338개)가 `syntaxError`로 분석 없이 통과해 `realloc` 누수 등 실제 결함이 가려지고([CBRD-29111](https://jira.cubrid.org/browse/CBRD-29111), [CBRD-29110](https://jira.cubrid.org/browse/CBRD-29110)), (2) `-fstack-protector-strong` 보안 완화 플래그와 `-Wmissing-declarations`가 C++ TU 1,533개(그중 `.c` 947개)에 0건 적용되며 `-Wclass-memaccess`도 `(void *)` 캐스트와 `cub_realloc` 매크로에 가려져 있으며([CBRD-29112](https://jira.cubrid.org/browse/CBRD-29112)), (3) `.c` 경로에 섞인 STL/C++ 예외(`std::bad_alloc` 등)가 C 에러코드·비-RAII 경계를 넘어 `std::terminate` → 서버 abort로 직결되고([CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093)), (4) 공개 C API 헤더의 `extern "C"` 누락(함수 64개 링크 실패, [CBRD-29100](https://jira.cubrid.org/browse/CBRD-29100))·`longjmp`/`exit()`의 C++ 소멸자 생략([CBRD-29101](https://jira.cubrid.org/browse/CBRD-29101)~[CBRD-29104](https://jira.cubrid.org/browse/CBRD-29104))·비자명 타입 C 메모리 연산([CBRD-29108](https://jira.cubrid.org/browse/CBRD-29108))이 DB 안정성과 보안에 직접적인 위험으로 쌓이고 있다. 전환 자체는 외부 동작을 바꾸지 않는 리팩터링이지만, 진행 중 PR 및 릴리스 브랜치 백포트 충돌과 `git log`/`blame` 이력 추적 비용을 관리해야 한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 상세 전환 단위(모듈별 단계적 전환 vs 기준점 일괄 전환), 헤더(`.h` → `.hpp`) 전환 범위, `astyle` 재포맷 커밋 분리 규칙, 백포트/진행 중 PR 충돌 완화 절차를 확정한다. 기존 정책 결정 Sub-task [CBRD-29109](https://jira.cubrid.org/browse/CBRD-29109)와 범위를 조율해 실행 계획으로 구체화한다.

---

## Description

### 1. 현황: `.c`/`.h` 확장자와 실제 C++ 컴파일의 괴리 (`develop` `ee957d8b63` 기준)

2017년 `4feb3eb3a6`([CBRD-21142](https://jira.cubrid.org/browse/CBRD-21142))에서 CMake의 `set_source_files_properties(... PROPERTIES LANGUAGE CXX)`로 `.c` 파일 317개를 한꺼번에 C++ 빌드로 전환하고 저장소 루트에 일괄 변환 스크립트 `c_to_cpp.sh`도 추가했다. 그러나 `c_to_cpp.sh`는 실행되지 않았고, 그 뒤 `.c`에서 `.cpp`로 바뀐 파일은 10건뿐이다. 반면 2025-01-01 이후에도 새 `.c` 파일이 32개 추가되어(같은 기간 `.cpp`/`.hpp` 237개) 확장자와 컴파일 언어의 불일치가 계속 확대되고 있다.

`develop` `ee957d8b63` 기준 저장소 내 추적 파일 현황은 다음과 같다.

| 구분 | 개수 | 실제 컴파일 및 코드 현황 |
|---|---:|---|
| `src/**/*.c` | 338 | Linux Debug 컴파일 DB 기준 C++17 컴파일 324개(947 엔트리), 진짜 C 6개(12 엔트리). 이 중 213개가 이미 C++ 전용 기능 사용(`.hpp` include 210, `std::` 71, `new`/`delete` 25, `template<` 15, `namespace` 10, C++ 캐스트 10) |
| `src/**/*.h` | 367 | 158개 파일이 `.hpp` include 또는 C++ 토큰(`namespace`, `class`, `template`, `std::`, `nullptr`, `constexpr`) 포함. 직접 C++ 토큰을 담은 `.h`는 54개 |
| `src/**/*.cpp` / `.hpp` | 245 / 280 | 네이티브 C++ 확장자 파일(`.i` 5개 별도) |
| `src/` 외 `**/*.c` | 29 | `contrib/` 하위 언어 바인딩 및 플러그인 코드(독립 C 빌드 대상) |

모듈별 `src/` `.c` / `.h` 잔존 규모는 `broker`(70/70), `base`(47/61), `query`(38/44), `executables`(35/9), `storage`(27/26), `transaction`(26/26), `object`(18/23), `parser`(18/10), `compat`(15/19), `optimizer`(11/5), `cm_common`(10/7), `connection`(8/14), `communication`(4/5), `loaddb`(3/2), `heaplayers`(2/27), `session`(2/1), `sp`(2/5), `api`(1/1), `thread`(1/1) 등이다. `CMakeLists.txt:649` 주석은 "CUBRID compiles its .c sources as C++ on purpose"라고 밝히지만 파일 확장자나 헤더 자체에는 이 사실이 드러나지 않는다.

---

### 2. `.c`/`.h` 확장자 유지로 드러난 부작용과 DB 안정성 위험

#### 2-1. AI 에이전트의 C 코드 오인 및 반복 실수

코드베이스를 검사·수정·코드 리뷰하는 AI 에이전트가 `.c`/`.h` 확장자를 보고 해당 파일을 C 코드로 오인해 실수하는 사례가 빈번하게 발생하고 있다(개발자 관찰). 대표적인 오인 패턴은 다음과 같다.

- C++ 소멸자 호출·RAII 수명·`std::bad_alloc` 등 C++ 예외 전파 경로를 고려하지 않고 C식 `goto`/`free`/오류 반환 흐름으로만 코드를 판단한다.
- `new`/`delete`와 `malloc`/`free`, `placement_new` 경계를 구분하지 못하거나 C++ 타입에 C 메모리 함수(`memset`/`memcpy`/`realloc`)가 안전한 것으로 오판한다.
- `extern "C"` 블록이 빠진 헤더 선언이 C++ name mangling으로 export되는 문제를 놓치거나, GNU `indent` 손상을 막는 `/* *INDENT-OFF* */` 규칙을 빠뜨려 CI `code-style`을 깨뜨린다.
- `src/AGENTS.md`에 별도 경고 문구를 두어야 할 만큼 파일 확장자 자체가 사람과 에이전트 모두에게 잘못된 언어 신호를 준다.

#### 2-2. 정적 분석 도구(clang-tidy, Clang-SA, cppcheck, CodeQL)와 포매터의 오인 및 사각지대

확장자를 기준으로 언어를 판정하는 도구들이 `.c`/`.h`를 C 코드로 해석하면서 분석을 포기하거나 C++ 검사를 누락한다.

| 도구 / 항목 | 현재 문제 (확장자 오인 및 설정 괴리) | 실측 근거 및 누락 영향 |
|---|---|---|
| **cppcheck** ([CBRD-29111](https://jira.cubrid.org/browse/CBRD-29111), [CBRD-29110](https://jira.cubrid.org/browse/CBRD-29110)) | `.github/workflows/check.yml:185`가 `--language` 없이 실행해 `.c`/`.h`를 C로 파싱하고, `cppcheck-spr-list`가 `syntaxError`·`preprocessorErrorDirective`를 전역 억제 | 엔진 `.c` 338개 중 **141개(약 40%)**가 C++ 문법에서 `syntaxError`로 중단되고도 CI가 조용히 통과함. `--language=c++` 적용 시 132개 파싱 오류가 사라지고 지적 5,858건(의미 있는 규칙 511건)이 새로 노출됨(`master_heartbeat.c:1452, 6415` 등 `realloc` 누수 4건 포함) |
| **clang-tidy / clangd** ([CBRD-29111](https://jira.cubrid.org/browse/CBRD-29111), [CBRD-29001](https://jira.cubrid.org/browse/CBRD-29001)) | compile DB가 없거나 단독 검사 시 `.c`/`.h`를 C로 해석해 `dbtype_def.h:826`의 `bool`이나 `<thread>`에서 파싱 중단. `clangd`는 `src/compat` 핵심 헤더 4개를 진짜 C TU(`dbtype_function.c`) 명령으로 해석 | 편집기와 로컬 검증에서 가짜 `bool` 오류가 나고 C++ 진단은 가려짐. 저장소 루트에 `.clang-tidy`가 없어 C++ 규칙(`bugprone-*` 등) 상시 점검도 비어 있음 |
| **Clang Static Analyzer (Clang-SA)** ([CBRD-28955](https://jira.cubrid.org/browse/CBRD-28955), [CBRD-29001](https://jira.cubrid.org/browse/CBRD-29001)) | C/C++ 혼용 메모리 래퍼(`memory_wrapper.hpp`의 `operator new[]`)와 언어 불일치로 `unix.MismatchedDeallocator` 오탐(28건) 분리가 필요하며, 기본 설정만으로는 C++ `new`/`delete` vs `malloc`/`free` 미스매치를 안정적으로 걸러내기 어려움 | 전체 스캔에서 Tier 1 결함 69.2%(27/39)를 포착했으나 현행 GitHub Actions CI에는 미도입 상태 |
| **CodeQL** ([CBRD-29111](https://jira.cubrid.org/browse/CBRD-29111), [CBRD-29001](https://jira.cubrid.org/browse/CBRD-29001)) | `--build-mode=none` 분석 시 확장자로 언어를 정해 `.c`를 C로 추출 | 동일 C++ 소스를 `.c`로 두면 추출 오류 500건, `.cpp`로 두면 0건 발생 |
| **GNU `indent` 포매터** ([CBRD-29109](https://jira.cubrid.org/browse/CBRD-29109)) | `.github/workflows/codestyle.sh:23-29`가 `.c`/`.h`/`.i`에 C 전용 GNU `indent`를 적용 | `.c` 94개에 `INDENT-OFF/ON` 617블록(`.h` 41개에 90개)으로 수동 방어 중이며, 방어되지 않은 템플릿 35곳·참조·람다·range-for는 구문이 망가진 채 통과(`query_executor.c:20789` 등). `.gitattributes` 부재로 `diff=cpp` 및 GitHub 언어 통계도 왜곡됨 |

#### 2-3. 보안 취약점, 메모리 할당/해제 미스매치, C++ 예외 처리 누락 (실제 조사 근거)

[CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093), [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099), [CBRD-29112](https://jira.cubrid.org/browse/CBRD-29112) 및 하위 서브태스크에서 확인된 실제 위험과 결함 사례는 다음과 같다.

| 위험 영역 | 관련 JIRA 이슈 | 확인된 실제 결함 및 DB 안정성·보안 위험 |
|---|---|---|
| **보안·컴파일러 경고 게이트 누락** | [CBRD-29112](https://jira.cubrid.org/browse/CBRD-29112) (`CBRD-28961` 하위) | `CMakeLists.txt:238, 248, 643, 646`이 스택 버퍼 오버플로 완화 플래그 `-fstack-protector-strong`과 `-Wmissing-prototypes`를 `CMAKE_C_*`에만 배치해, 실제 엔진을 빌드하는 `g++` 엔트리 1,533개(그중 `.c` 947개)에는 **0건 적용**됨. `-Wmissing-declarations` 점검 시 30개 `.c` 파일에서 선언 없는 외부 함수 58개가 노출됨(헤더·`.cpp`는 0건). 비자명 C++ 타입 `memset`/`memcpy`/`realloc` 20곳의 `-Wclass-memaccess` 경고는 `(void *)` 캐스트와 `cub_realloc` 매크로(`memory_cwrapper.h:201-205`)에 가려져 있음 |
| **비자명 타입 C 메모리 연산·수명 규칙 위반** | [CBRD-29108](https://jira.cubrid.org/browse/CBRD-29108), [CBRD-29110](https://jira.cubrid.org/browse/CBRD-29110) (`CBRD-29099` 하위) | `.c` 구조체에 생성자·소멸자·`std::atomic`·`pthread_mutex_t`가 추가됐지만 할당/해제가 `malloc`/`calloc`/`realloc`/`memset`/`memcpy`/`free`로 남아 객체 수명 규칙을 우회하는 7종 패턴 확인(`lock_group` `realloc`, lock-free hash 구 경로 6종 `malloc`/소멸자 없는 `free`, `or_attribute` `calloc` 5곳, `std::atomic` 멤버 구조체 `malloc`/`memset`, `AREA_BLOCK` `lockfree::bitmap` 생성·소멸 우회 등). `realloc` 포인터 덮어쓰기 누수 4곳(`master_heartbeat.c:1452, 6415` 등)도 CI C 모드 cppcheck 사각지대에 숨어 있었음 |
| **C++ 예외(`bad_alloc`) 경계 누락 및 서버 abort** | [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093), [CBRD-29094](https://jira.cubrid.org/browse/CBRD-29094), [CBRD-29116](https://jira.cubrid.org/browse/CBRD-29116)~[CBRD-29124](https://jira.cubrid.org/browse/CBRD-29124) | `.c` 경로에 STL(`std::vector`, `std::map`, `std::unordered_map`, `std::function`)과 throwing `new`가 혼재하지만, 서버 worker/daemon/네트워크 진입점에 top-level `catch`가 없고 `.c` 코드는 RAII를 쓰지 않음. `src/storage` 1차 조사에서만 페이지 래치·mutex·`LOG_CS`·복구 postpone·worker task를 쥔 채 예외가 날 수 있는 **R1 16곳**, catch 없이 C 에러코드 경계로 새는 **R2 7곳**, noexcept `new` 반환 NULL 미검사 약 15곳 확인. 예외가 새면 `std::terminate` → 서버 abort → crash recovery 및 전 세션 단절·래치 누수로 이어짐 |
| **`longjmp`/`exit()`에 의한 C++ 소멸자 생략·레이스** | [CBRD-29101](https://jira.cubrid.org/browse/CBRD-29101)~[CBRD-29104](https://jira.cubrid.org/browse/CBRD-29104) (`CBRD-29099` 하위) | loaddb SA 일반 데이터 오류 경로, parser OOM, createdb Ctrl-C의 `longjmp`가 C++ 프레임(`std::vector` 등)과 RAII lock 소멸을 건너뜀. 서버 fatal 종료(`logpb_fatal_error`, 호출 지점 136곳)와 `cub_master` SIGTERM의 `exit()`가 정적 소멸자 288개를 실행해 다른 워커·데몬이 사용 중인 전역 객체(`LF_TRAN_SYSTEM`, lock-free hash)를 파괴하는 UB 발생 |
| **공개 C API 링키지·이중 빌드 괴리** | [CBRD-29100](https://jira.cubrid.org/browse/CBRD-29100), [CBRD-29106](https://jira.cubrid.org/browse/CBRD-29106), [CBRD-29107](https://jira.cubrid.org/browse/CBRD-29107) (`CBRD-29099` 하위) | `libcubridcs`가 C++로 빌드되는데 설치 공개 헤더 `db_date.h`, `db_elo.h`에 `extern "C"`가 빠져 함수 64개가 C++ mangled 이름으로만 export되고 Linux C 클라이언트 링크가 실패함(`cci_xa.h` 3개 함수 동일). `dbtype_function.i` C/C++ 이중 빌드 분기 및 `dlsym`/mangled 이름 우연 링키지 4곳 존재 |

---

### 3. 전환 대상과 순수 C / 공개 C ABI 유지 경계

`.c`/`.h`를 일괄 변경하면 C 클라이언트 호환성과 JNI/`dlsym`/생성기 인터페이스가 깨진다. 아래 경계 구분을 바탕으로 전환 대상을 나눈다.

| 분류 | 대상 범위 | 처리 방침 및 근거 |
|---|---|---|
| **그룹 A: `.cpp`/`.hpp` 전환 대상** | `src/` 내 C++17로 컴파일되는 `.c` **324개** 및 내부 전용 `.h` 헤더 | `.cpp`/`.hpp`로 전환. 현재 CMake의 `PROPERTIES LANGUAGE CXX` 강제 지정 제거, `astyle` C++ 포매팅 적용 및 `INDENT-OFF/ON` 제거 대상 |
| **그룹 B: 순수 C (`.c`) 유지 대상 (6개 TU + 외부/서드파티)** | 1) `src/compat/dbtype_function.c` (`sa/`, `cs/` `LANGUAGE C`, 공개 `db_get_*`/`db_make_*` unmangled export)<br>2) `csql_grammar.c` (bison C 출력)<br>3) `csql_lexer.c` (flex C 출력)<br>4) `src/cm_common/cm_broker_jni.c` (`LANGUAGE C`, JNI `Java_*` 진입점)<br>5) `timezones/tzlib/timezones.c` (생성 파일, 파일 스코프 `const` internal linkage 방지 및 `dlsym` export, `build_tz.sh` `gcc` 빌드)<br>6) `src/executables/gencat.c` (`util/CMakeLists.txt`, 독립 C 도구)<br>7) `contrib/` 하위 `.c` 29개, 서드파티 `src/heaplayers/` (`#include` 전용), 별도 서브모듈 `cubrid-cci/`(별도 저장소 조율) | `.c` 유지 또는 별도 대체 검증(예: JNI/C export 심볼의 `extern "C"` 래핑 전환 가능 여부는 ANALYSIS에서 별도 확인) |
| **그룹 C: 외부 공개 C ABI 헤더 (`.h` 파일명·C99/`extern "C"` 필수 유지)** | `cubrid/CMakeLists.txt:837-865` 설치 헤더 11개: `dbi.h`(`src/compat/dbi_compat.h`에서 RENAME 설치), `dbtran_def.h`, `dbtype_def.h`, `db_set_function.h`, `dbtype_function.h`, `db_date.h`, `db_elo.h`, `cache_time.h`, `error_code.h`, `cubrid_log.h`, `cm_stat.h`<br>`cubrid-cci/cci/CMakeLists.txt:147,219` 설치 헤더 3개: `cas_cci.h`, `broker_cas_error.h`, `compat_dbtran_def.h` | 외부 C/C++ 애플리케이션이 `#include`하는 공개 ABI 헤더이므로 `.h` 이름과 C99/`extern "C"` 호환성을 반드시 유지한다. 진짜 C TU 6개가 직접 include하는 내부 헤더 역시 C 호환성을 유지하거나 `extern "C"` 경계 헤더로 분리한다 |

---

### 4. 제안하는 추진 전략 및 핵심 요구 사항

[CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093)·[CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099)·[CBRD-28952](https://jira.cubrid.org/browse/CBRD-28952)·[CBRD-28961](https://jira.cubrid.org/browse/CBRD-28961) 정비가 진행 중인 지금 확장자 전환을 착수해야, 이후 들어오는 정적 분석 규칙과 AI·컴파일러 검사가 처음부터 정확한 언어 컨텍스트에서 동작할 수 있다. 전환 시 아래 네 가지 원칙을 따른다.

1. **Git 이력 보존**: `git mv`를 사용하고 **확장자 rename 커밋**과 **포맷팅(`astyle` 적용 및 `INDENT-OFF/ON` 제거) 커밋**을 분리해 `git log --follow` 유사도 임계치를 유지한다. 필요 시 `.git-blame-ignore-revs`를 도입해 재포맷 커밋의 `git blame` 노이즈를 차단한다.
2. **CMake·CI·도구 설정 동시 정합화**:
   - `cubrid/`, `sa/`, `cs/`, `util/`, `broker/`, `cm_common/`, `unit_tests/` 등의 `CMakeLists.txt` 소스 목록 갱신 및 불필요해진 `PROPERTIES LANGUAGE CXX` 정리.
   - `.github/workflows/check.yml`, `codestyle.sh`, `lefthook.yml`, `cppcheck`, `clang-tidy`, `Clang-SA`, `.gitattributes`(`diff=cpp`, `linguist-language`)를 `.cpp`/`.hpp` 기준으로 정렬하고, 예외 목록 외 **신규 `.c` 파일 추가를 차단하는 CI 가드**를 도입한다.
   - `AGENTS.md`, `src/AGENTS.md` 및 포매팅 가이드([CBRD-26855](https://jira.cubrid.org/browse/CBRD-26855))에서 `.c`의 C++ 컴파일 및 `INDENT-OFF` 관련 예외 규칙을 정리한다.
3. **진행 중 PR 및 백포트 충돌 최소화**: 전환 방식은 ANALYSIS에서 아래 후보를 비교해 확정한다.
4. **내부 헤더 전환 범위 분리 여부**: `.c` → `.cpp` 전환과 내부 `.h` → `.hpp` 전환을 한 번에 수행할지, `.c` → `.cpp` 선행 후 모듈별 `.h` → `.hpp`로 `#include` diff를 통제할지도 ANALYSIS에서 정한다.

## Options for Analysis

아래 후보들은 합의된 설계가 아니라 ANALYSIS 단계에서 비교·결정할 방안이다.

| 후보 방안 | 기대 효과와 장점 | 한계·단점과 실패 조건 | 비용·위험·호환성 | 근거와 ANALYSIS 확인 사항 |
|---|---|---|---|---|
| **방안 A: 신규 `.c` 즉시 금지 + 모듈별 단계적 전환** | 오픈된 PR과의 충돌 반경을 모듈 단위로 제한한다. 리뷰·빌드·회귀 검증이 작고, 문제 시 모듈 단위 롤백이 쉽다 | 전환 완료 전까지 `.c`/`.cpp` 혼재 과도기가 유지되며, 릴리스 브랜치 백포트 시 경로 차이 수작업이 장기간 분산 발생한다 | PR당 변경량이 작아 머지 게이트 통과가 수월하다. 공용 헤더(`.h` → `.hpp`) 전환 시 다수 모듈의 `#include`가 함께 바뀐다 | 말단 모듈(`util`/`executables`, `loaddb`, `session`, `cm_common`, `broker`)부터 핵심 모듈(`storage`, `transaction`, `query`, `parser`) 순서를 정한다. 현재 오픈 PR 분포 확인 필요 |
| **방안 B: 기준점(freeze window) 설정 후 일괄 `git mv` 전환** | 과도기 없이 모든 도구(`cppcheck`, `clang-tidy`, `astyle`, `gitattributes`)가 즉시 C++ 기준으로 통일된다. `INDENT-OFF/ON` 617블록과 CMake `LANGUAGE CXX` 우회를 한 번에 정리할 수 있다 | 전환 시점에 열려 있는 모든 PR이 일괄 리베이스·경로 충돌을 겪는다. 대규모 재포맷과 결합하면 리뷰가 어렵다 | 단일 대형 작업이므로 사전 공지·PR 정리·전환 후 CI 일괄 확인이 필수다. rename 커밋과 포맷팅 커밋 분리가 반드시 전제된다 | 릴리스 분기점 또는 저트래픽 시점 확보 가능 여부, 릴리스 브랜치 cherry-pick 빈도, `.c` → `.cpp`와 `.h` → `.hpp` 2단계 분할 여부 확인 |

- **비교 요약**: 방안 A는 진행 중 PR 충돌과 단기 운영 위험을 낮추는 대신 전환 완료까지 기간이 길고, 방안 B는 과도기를 없애는 대신 일시적 PR freeze와 일괄 리베이스 조율이 필요하다. 어느 방안을 택하든 **신규 `.c` 파일 추가 금지(예외 목록 제외) CI 가드**는 가장 먼저 도입해 대상 파일이 더 늘지 않게 막는 것이 유리하다(잠정 제안).

---

### 5. 기존 이슈와의 관계

- [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) (`[Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리`): `.c` 확장자 유지로 인한 링키지·제어 흐름·도구 불일치를 전수조사한 상위 Epic이다.
- [CBRD-29109](https://jira.cubrid.org/browse/CBRD-29109) (`CBRD-29099` Sub-task): GNU `indent` 포매터 문제 중심으로 `.c` 유지 vs `.cpp` rename vs 신규 `.c` 금지 정책 결정을 다루는 Sub-task다. 본 이슈는 AI 에이전트 오인, 정적 분석(clang-tidy/Clang-SA/cppcheck) 누락, 보안·메모리·C++ 예외 위험을 종합해 `.c/.h -> .cpp/.hpp` 실제 전환 착수를 제안하며, 트리아지/ANALYSIS에서 `CBRD-29109`와의 관계(정책 결정 선행 또는 본 이슈로의 통합)를 정리한다.
- [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093) (`[Epic] 서버 코드의 C++ 예외가 C 에러코드 경계를 넘지 않도록 전수조사하고 catch / 예외 안전 처리를 정비한다`): `.c` 경로에 혼재된 C++ 예외로 인한 서버 abort 위험의 근거다.
- [CBRD-29112](https://jira.cubrid.org/browse/CBRD-29112) (`CBRD-28961` Sub-task): `-fstack-protector-strong`, `-Wmissing-declarations`, `-Wclass-memaccess` 경고 게이트 누락의 근거다.
- [CBRD-29111](https://jira.cubrid.org/browse/CBRD-29111) · [CBRD-29001](https://jira.cubrid.org/browse/CBRD-29001) (`CBRD-28952` Sub-task): CI `cppcheck` 141개 파일 C 파싱 스킵 및 clang-tidy/Clang-SA/CodeQL 언어 판정 문제의 근거다.
- [CBRD-21142](https://jira.cubrid.org/browse/CBRD-21142) (Closed): 2017년 `.c` 소스를 C++ 컴파일러 빌드로 전환하고 `c_to_cpp.sh`를 추가한 원래 이슈다.

---

## Acceptance Criteria

- 전환 대상(`.cpp`/`.hpp`)과 순수 C 유지 대상(6개 TU, `contrib/`, `src/heaplayers/`, `cubrid-cci`) 및 공개 C ABI 헤더(설치 헤더 11개 + CCI 3개)의 경계 목록이 확정·문서화된다.
- 전환된 파일이 `git mv` 기반 rename 커밋(포맷팅 커밋 분리)으로 이력을 보존하며, CMake 빌드(Linux GCC/Clang Debug·Release, Windows 해당 시)와 전체 테스트·CI가 통과한다.
- 설치된 공개 C API 헤더(`dbi.h`, `cas_cci.h` 등)로 외부 C(C99 이상) 클라이언트의 컴파일 및 링크 호환성이 유지된다.
- CI 정적 분석(cppcheck 등)·포매터(`codestyle.sh`)·신규 `.c` 추가 방지 가드가 `.cpp`/`.hpp` 기준으로 동작하며, `AGENTS.md`/`src/AGENTS.md` 문서가 갱신된다.

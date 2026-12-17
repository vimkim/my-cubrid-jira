# [Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리

**한 줄 요약**: 2017년부터 `src/` 의 `.c` 파일 대부분이 `g++ -std=c++17` 로 빌드되면서 생긴 C/C++ 불일치(공개 C API 링키지, C++ 프레임을 건너뛰는 `longjmp`/`exit()`, C 전용 도구와 경고 플래그의 사각지대)를 전수조사 결과에 따라 Sub-task 로 나눠 정리하는 상위 관리 이슈다.

## Issue Triage

**이슈 수행 목적**: `.c` 확장자를 C 코드로 가정한 빌드 설정, 공개 헤더, 제어 흐름, 정적 분석/포매터 설정을 실제 컴파일 언어(C++)에 맞춘다. C 클라이언트가 공개 C API 에 링크되고, 오류/종료 경로가 C++ 객체의 소멸을 건너뛰지 않으며, CI 도구가 C++ 코드를 C++ 로 분석하게 한다.

**이슈 수행 이유**: 2017년 `4feb3eb3a6` ([CBRD-21142](https://jira.cubrid.org/browse/CBRD-21142)) 이후 추적 중인 `src/**/*.c` 338개 중 324개가 C++ 로 컴파일되고, 그중 213개는 이미 STL, 클래스, 템플릿 같은 C++ 전용 기능을 쓴다. 진짜 C 로 남은 파일은 6개뿐이다. 반면 헤더의 `extern "C"`, `setjmp`/`longjmp` 와 `exit()` 사용, CI cppcheck 와 GNU `indent`, C 전용 경고 플래그는 여전히 C 를 전제로 한다. develop `ee957d8b63` 기준 서베이에서 High 5건, Medium 15건을 확인했고, 2025년 이후에도 새 `.c` 파일이 32개 추가되어 같은 부류의 문제가 계속 늘어날 수 있다.

**영향**: 설치되는 공개 헤더 2개의 함수 64개가 C++ mangled 이름으로만 export되어 Linux C 클라이언트가 링크에 실패한다(재현함). loaddb SA 의 일반 데이터 오류 경로, 서버 fatal 종료, 신호 처리 경로에서는 C++ 객체의 소멸자를 건너뛰거나 종료 중인 전역 객체를 다른 스레드가 사용하는 UB 가 있다. CI 정적 분석은 엔진 파일 약 절반(141개)을 syntax error 로 분석하지 못한 채 통과한다. Critical 등급(정상 경로의 확정적 데이터 손상)은 찾지 못했다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 아래 Sub-task 분할 계획을 ANALYSIS 후보로 삼고, 각 Sub-task 가 자체 ANALYSIS 에서 수정 범위를 정한다.

---

## Description

### 배경

- `4feb3eb3a6` (2017-08-01, [CBRD-21142](https://jira.cubrid.org/browse/CBRD-21142) "Compile CUBRID code using C++ compiler")가 317개 파일을 한꺼번에 C++ 빌드로 전환했다. 일괄 rename 스크립트 `c_to_cpp.sh` 도 이때 추가되었지만 실행되지 않았고, 그 뒤 `.c` 에서 `.cpp` 로 바뀐 파일은 10개뿐이다.
- 현재 Linux 빌드(Debug, GCC 11.5)의 컴파일 DB 에서 `.c` 엔트리는 C++ 947건, C 12건(고유 파일 6개)이다. 한 타깃에서는 C, 다른 타깃에서는 C++ 로 빌드되는 `.c` 파일은 없다.
- 진짜 C 로 남은 6개 파일과 이유는 다음과 같다. 이 제약은 문서화되어 있지 않다.

| 파일 | C 로 남은 이유 |
|---|---|
| `src/compat/dbtype_function.c` | 공개 `db_get_*`/`db_make_*` API 를 unmangled 이름으로 export한다 (`sa/CMakeLists.txt`, `cs/CMakeLists.txt` 의 `COMPAT_SOURCES_C`) |
| `csql_grammar.c`, `csql_lexer.c` (bison/flex 생성 파일) | `LANGUAGE C` 로 강제된다 |
| `src/cm_common/cm_broker_jni.c` | JNI `Java_*` 진입점이 unmangled 이름이어야 한다 |
| `timezones.c` (생성 파일) | 파일 스코프 `const` 가 C++ 에서는 internal linkage 가 되어 `dlsym` 으로 찾을 수 없다 |
| `src/executables/gencat.c` | 기본값(프로젝트 심볼을 쓰지 않음) |

- `CMakeLists.txt` 의 주석은 "CUBRID compiles its .c sources as C++ on purpose"라고 정책을 밝힌다. 그러나 `.c` 파일에 C++ 를 쓸지 새 `.cpp` 를 만들지에 대한 규칙은 없고, 2025-01-01 이후 새 `.c` 파일이 32개 추가되었다(같은 기간 `.cpp`/`.hpp` 237개).

### 왜 C/C++ 불일치 문제인가

`.c` 파일이 C++ 로 컴파일되면서 다음 전제가 깨졌다. 각 Sub-task 는 이 중 하나 이상에 해당한다.

1. **링키지**: 라이브러리가 C++ 로 빌드되므로 `extern "C"` 가 없는 헤더의 함수는 mangled 이름으로 export된다. C 클라이언트, `dlsym`, 진짜 C TU 와의 연결이 헤더의 `extern "C"` 블록에 우연히 기대고 있다.
2. **제어 흐름**: C 에서는 무해했던 `longjmp` 와 `exit()` 가 C++ 에서는 local 객체 소멸자를 건너뛰거나(UB), 정적 소멸자를 실행해 다른 스레드가 쓰는 전역 객체를 파괴한다.
3. **언어 의미**: `inline`, 파일 스코프 `const`, `bool`, `__cplusplus` 분기의 의미가 C 와 C++ 에서 다르다. 한 소스를 두 언어로 빌드하면 두 복사본의 동작이 달라질 수 있다.
4. **도구**: 확장자로 언어를 정하는 cppcheck, GNU `indent`, C 전용 경고 플래그(`-Wmissing-prototypes`, `-fstack-protector-strong`)가 C++ 코드를 분석하지 못하거나 망가뜨리거나 적용되지 않는다.

### 서베이 결과 요약 (develop `ee957d8b63`, Linux x86-64, GCC 11.5 Debug)

| 등급 | 건수 | 기준 |
|---|---:|---|
| Critical | 0 | 정상 운영 경로에서 데이터 손상, 복구 불가, 보안 영향이 확정됨 |
| High | 5 | 실제 사용 경로(일반 오류 경로, 공개 API, CI 게이트)에서 UB 나 기능 실패를 확인했거나, 품질 게이트가 사실상 꺼져 있음 |
| Medium | 15 | 실재하는 메커니즘이지만 드문 경로(OOM, 신호, fatal 종료)이거나 우연에 기대는 링크/동작 |
| Low | 25 | formal UB 이지만 현재 컴파일러/플랫폼에서 무해하거나 현재 도달할 수 없음 |
| Info | 6 | 참고 사항, 교차 참조 |

High 5건은 다음과 같다.

- 공개 헤더 `db_date.h`, `db_elo.h` 에 `extern "C"` 가 없어 함수 64개가 mangled 이름으로만 export되고, C 클라이언트 링크가 실패한다. 2018년 `29ee98f611` ([CBRD-21949](https://jira.cubrid.org/browse/CBRD-21949))의 회귀다.
- loaddb SA 의 `longjmp` 가 C++ parser 프레임(`std::vector` 스택 보유)을 건너뛴다. OOM 뿐 아니라 잘못된 행 하나로 중단되는 일반 데이터 오류 경로에서도 일어난다.
- 서버 fatal 경로(Release 빌드의 `logpb_fatal_error`, 호출 지점 136곳)의 `exit()` 가 정적 소멸자 288개를 실행하는 동안 다른 워커와 daemon 이 lock-free hash, `LF_TRAN_SYSTEM` 같은 전역 객체를 계속 사용한다.
- CI cppcheck 가 `.c`/`.h` 를 C 로 파싱해 141개 파일이 syntax error 로 분석되지 않는데, 그 오류가 suppression 목록에 있어 CI 는 통과한다.
- CI 포매터 GNU `indent` 는 C 전용이어서 `.c` 안의 C++ 문법을 망가뜨린다. `INDENT-OFF/ON` 블록 617개(94개 파일)로 수작업 방어 중이다.

### Sub-task 분할 계획

| # | 이슈 | 제목 요지 | 등급 | 위치 |
|---|---|---|---|---|
| 01 | [CBRD-29100](https://jira.cubrid.org/browse/CBRD-29100) | 공개 C API 헤더 `extern "C"` 복구 (`db_date.h`, `db_elo.h`, `cci_xa.h`, C 클라이언트의 `bool`) | High | 이 Epic |
| 02 | [CBRD-29101](https://jira.cubrid.org/browse/CBRD-29101) | loaddb SA `longjmp` 가 C++ parser 를 건너뜀 | High | 이 Epic |
| 03 | [CBRD-29102](https://jira.cubrid.org/browse/CBRD-29102) | 서버 fatal `exit()` 가 정적 소멸자를 실행함 | High | 이 Epic |
| 04 | [CBRD-29103](https://jira.cubrid.org/browse/CBRD-29103) | 신호 핸들러의 종료/점프 (cub_master SIGTERM 의 `exit()`, createdb Ctrl-C 의 `longjmp`) | Medium | 이 Epic |
| 05 | [CBRD-29104](https://jira.cubrid.org/browse/CBRD-29104) | parser OOM `longjmp` 가 C++ local 을 건너뜀 | Medium | 이 Epic |
| 06 | [CBRD-29105](https://jira.cubrid.org/browse/CBRD-29105) | `er_event` 재진입으로 인한 error log mutex self-deadlock | Medium | 이 Epic |
| 07 | [CBRD-29106](https://jira.cubrid.org/browse/CBRD-29106) | `dbtype_function.i` 의 C/C++ 이중 빌드 동작 차이 | Medium | 이 Epic |
| 08 | [CBRD-29107](https://jira.cubrid.org/browse/CBRD-29107) | 우연에 기댄 링키지 정리 (`chartype.h` inline, 생성 timezone/locale 라이브러리, mangled 이름 교차 참조, `dlsym` 유틸리티 조회) | Medium | 이 Epic |
| 09 | [CBRD-29108](https://jira.cubrid.org/browse/CBRD-29108) | non-trivial 타입에 쓰인 C 메모리 연산(`malloc`/`realloc`/`memset`/`memcpy`) 정리 | Low | 이 Epic |
| 10 | [CBRD-29111](https://jira.cubrid.org/browse/CBRD-29111) | CI cppcheck 를 C++ 모드로 전환하고 suppression 재검토 | High | [CBRD-28952](https://jira.cubrid.org/browse/CBRD-28952) 의 Sub-task (관련) |
| 11 | [CBRD-29112](https://jira.cubrid.org/browse/CBRD-29112) | 경고 게이트 복구 (`(void *)` 캐스트로 가려진 `-Wclass-memaccess`, C++ TU 의 `-Wmissing-declarations`, `-fstack-protector-strong`) | Medium | [CBRD-28961](https://jira.cubrid.org/browse/CBRD-28961) 의 Sub-task (관련) |
| 12 | [CBRD-29109](https://jira.cubrid.org/browse/CBRD-29109) | 포매터와 확장자 방침 결정 (GNU `indent` 대체, 새 `.c` 추가 규칙, `.cpp` rename 여부) | High (프로세스) | 이 Epic |
| 13 | [CBRD-29110](https://jira.cubrid.org/browse/CBRD-29110) | 소규모 C 결함 묶음 (`realloc` 결과 덮어쓰기, `va_list` 처리, 불필요한 `__cplusplus` 조건) | Low | 이 Epic |
| 14 | [CBRD-29138](https://jira.cubrid.org/browse/CBRD-29138) | 서버 `new` 매크로가 `alignas (64)` 정렬을 무시하고 placement `delete` 가 없음 (헤더 후속 서베이 H3-1, H3-3) | Medium | 이 Epic |
| 15 | [CBRD-29139](https://jira.cubrid.org/browse/CBRD-29139) | 헤더 매크로 위생 (`mprec.h` 일반 이름 매크로, `memory_cwrapper.h` include 순서 규칙, TU 로컬 `strlen`/`pthread_mutex_*` stub) (H3-4~H3-10) | Low~Medium | 이 Epic |

- 10, 11은 기존 Epic 의 범위와 겹치므로 해당 Epic 아래에 두고 이 Epic 에서는 관련 링크로만 추적한다. 10은 CI `cppcheck` 잡 강화를 제안한 [CBRD-29001](https://jira.cubrid.org/browse/CBRD-29001) 과 대상이 같다. CBRD-29001 은 컴파일 DB, `-D` 매크로 부재와 suppression 목록을 지적하지만 `.c` 파일을 C 로 파싱하는 문제(`--language=c++`)는 다루지 않는다. 10은 CBRD-29001 이 전제로 삼는 선행 작업(파싱 언어 지정)만 다루는 별도 Sub-task 로 CBRD-28952 아래에 두고, CBRD-29001 과 Relates 로 연결한다. CBRD-28952 담당자가 하나로 합치기를 원하면 10의 측정 결과를 CBRD-29001 댓글로 옮긴다.
- 14, 15는 헤더(`.h`/`.hpp`)만 따로 본 후속 서베이(ODR, 헤더 linkage, 키워드 매크로)에서 추가했다. 같은 서베이의 헤더 ODR/linkage 항목(Low)은 [CBRD-29107](https://jira.cubrid.org/browse/CBRD-29107) 범위에 댓글로 더했다.
- 12는 코드 결함이 아니라 방침 결정이다. 결정 결과가 07, 08, 이후 새 코드의 작성 기준이 된다.

### 제외 범위

- C++ 예외와 `noexcept`: [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093) 이 다룬다. 02, 04, 05는 "C++ 객체 소멸(unwinding)이 생략된다"는 축을 CBRD-29093 과 공유하지만, 원인이 예외가 아니라 `longjmp`/`exit()` 이므로 이 Epic 에서 다룬다. 수정 방식(오류 코드 반환과 예외 중 무엇을 쓸지)은 두 Epic 이 조율한다.
- CCI 의 `stristr` 가 문자열 끝을 NUL 대신 문자 `'0'` 과 비교하는 결함: cubrid-cci 저장소의 별도 이슈로 다룬다.
- Windows 빌드: 서베이는 Linux 빌드 하나만 기준으로 했다. Windows 는 `.def` 파일로 export 이름을 정하므로 링키지 문제가 다르게 나타날 수 있다(확인하지 않음).

### 관련 이슈

- [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093): 서버 C++ 예외가 C 에러코드 경계를 넘지 않게 정비하는 Epic 이다. 위 제외 범위 참고.
- [CBRD-28952](https://jira.cubrid.org/browse/CBRD-28952): `src/` 정적 분석 도구 서베이와 결함 트리아지 Epic 이다. 10번이 이 Epic 아래에 들어간다.
- [CBRD-29001](https://jira.cubrid.org/browse/CBRD-29001): CBRD-28952 의 Sub-task 로, GitHub Actions `cppcheck` 검사 강화와 다중 정적 분석 도입을 제안한다. 10번과 겹친다.
- [CBRD-28961](https://jira.cubrid.org/browse/CBRD-28961): 경고 억제 플래그 제거 Epic 이다. 11번이 이 Epic 아래에 들어간다.
- [CBRD-21142](https://jira.cubrid.org/browse/CBRD-21142): `.c` 소스를 C++ 컴파일러로 빌드하도록 바꾼 원래 이슈다.

### Acceptance Criteria

- 이 Epic 의 각 Sub-task 가 `develop` 에 반영되어 닫히거나, 보류 사유를 남기고 명시적으로 연기된다.
- 10, 11번의 진행 상태가 각 상위 Epic 에서 추적된다.
- 12번의 방침 결정(포매터, 새 `.c` 파일 추가 규칙, rename 여부)이 이슈와 개발 가이드 문서에 기록된다.
- CUBRID GitHub Actions CI 가 통과한다.

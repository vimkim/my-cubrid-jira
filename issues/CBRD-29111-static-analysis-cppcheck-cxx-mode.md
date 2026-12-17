# [CI] cppcheck가 C++로 컴파일되는 .c/.h 파일을 C로 파싱해 141개 파일이 분석 없이 통과한다

**한 줄 요약**: CI `cppcheck` 잡은 확장자로 언어를 정하기 때문에 C++로 컴파일되는 `.c`/`.h` 파일을 C로 파싱한다. 그 결과 338개 파일 중 141개가 C++ 문법에서 `syntaxError`로 멈추는데, 이 오류가 suppression 목록에 있어 CI는 조용히 통과한다. 언어 선택(`--language=c++`)을 바로잡아 이 파일들이 실제로 분석되게 하는 Sub-task다.

## Issue Triage

**이슈 수행 목적**: CI와 개발자 정적 분석 도구(cppcheck, clang-tidy, clangd)가 CUBRID의 `.c`/`.h`/`.i` 파일을 빌드와 같은 언어(C++17)로 해석하게 한다. 그래서 "통과"가 "분석했고 문제없음"을 뜻하게 만든다.

**이슈 수행 이유**: `.github/workflows/check.yml:185`는 `cppcheck`를 `--language` 없이 실행하므로 `.c`/`.h`를 C로 파싱한다. 그런데 `.c` 338개는 실제로 `g++ -std=c++17`로 컴파일된다. CI와 같은 옵션으로 338개 전체를 돌리면 141개 파일이 "Code '...' is invalid C code" `syntaxError`로 분석을 포기하고, 42개는 `#error`(`preprocessorErrorDirective`)에서 멈춘다. 두 오류 ID가 `.github/workflows/cppcheck-spr-list`(1행, 5행)에 있어 CI 결과에는 아무것도 나오지 않는다. `--language=c++`로 바꾸면 141개 중 132개의 파싱 실패가 사라지고, C 모드에서는 나오지 않던 지적 5,858건이 새로 나온다.

**영향**: 엔진 `.c` 파일의 약 40%(141/338)가 PR 정적 검사를 받지 않은 채 병합되고, 리뷰어는 CI 통과를 근거로 오해할 수 있다. C++ 모드에서 새로 나온 지적 중 의미 있는 규칙(NULL 역참조, `realloc` 누수, 미초기화, printf 인자 불일치 등)이 511건이며, 표본 확인에서 실제 누수 1건(`master_heartbeat.c:1452`)과 `-I` 누락으로 인한 오탐 1건을 확인했다. 같은 원인으로 clangd와 clang-tidy도 compile DB 엔트리가 없는 파일과 일부 핵심 헤더를 C로 해석한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. (ANALYSIS 후보: CI `cppcheck` 호출에 `--language=c++`을 주거나 CMake가 `LANGUAGE CXX`로 지정한 파일만 골라 C++로 검사한다. 진짜 C 파일은 C로 남긴다. 도입 단계와 PR 차단 정책은 [CBRD-29001](https://jira.cubrid.org/browse/CBRD-29001)의 단계적 도입 결정을 따른다.)

---

## Description

[CBRD-28952](https://jira.cubrid.org/browse/CBRD-28952) (`[EPIC] CUBRID Static Analysis`)의 Sub-task로, 정적 분석 도구가 C++로 컴파일되는 `.c`/`.h` 파일을 C로 해석해 분석을 건너뛰는 문제를 다룬다. 원인이 `.c` 파일의 C++ 컴파일에 있으므로 Epic [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) (`[Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리`)와도 관련된다. 기준은 `develop` `ee957d8b63`이다.

### 현재 동작

- `.github/workflows/check.yml:185`:

  ```bash
  cppcheck --force -j4 --inline-suppr --suppressions-list=.github/workflows/cppcheck-spr-list --quiet --enable=warning $f
  ```

  `--language`, `-I`, `-D`가 없다. cppcheck는 확장자로 언어를 정하므로 `.c`와 `.h`를 C로 파싱한다.
- `.github/workflows/cppcheck-spr-list`가 `syntaxError`(1행)와 `preprocessorErrorDirective`(5행)를 전역 억제한다. 파싱을 포기한 파일도 CI 결과에는 아무것도 남기지 않는다.
- CMake는 `set_source_files_properties(... PROPERTIES LANGUAGE CXX)`로 엔진 `.c` 파일 338개를 `g++ -std=c++17`로 컴파일한다(예: `sa/CMakeLists.txt:736`). 이 중 213개는 STL, 템플릿, namespace, `.hpp` include 같은 C++ 전용 기능을 이미 쓴다.

### 측정 결과 (338개 C++ 컴파일 `.c` 파일 전체, CI 옵션에서 suppression만 제거)

| 항목 | C 모드 (CI와 같음) | `--language=c++` |
|---|---:|---:|
| 설정/파싱 오류로 분석을 포기한 파일 | 184 | 51 |
| `syntaxError` 파일 | 141 | 9 |
| `preprocessorErrorDirective` 파일 | 42 | 33 |
| 설정 오류가 아닌 지적 (고유 위치) | 126 | 5,984 |
| C++ 모드에서만 나온 지적 | - | 5,858 |
| 그중 의미 있는 규칙 | - | 511 (`.c` 파일 483) |

- C 모드 `syntaxError`가 난 141개 파일 중 132개는 C++ 모드에서 `syntaxError`가 사라진다. C 모드에서 멈춘 대표 토큰은 `template<...` 42, `std::string` 14, `std::int64_t` 14, `std::vector` 12, `namespace cubxasl {` 9이다.
- `preprocessorErrorDirective` 42개 중 16개는 `src/query/numeric_opfunc.h:53-54`의 `#if !(defined(__GNUC__) || defined(__clang__))` / `#error "GCC or Clang required"`에서 멈춘다. cppcheck는 `__GNUC__`를 정의하지 않기 때문이다. C++ 모드에서도 33개 파일이 남으므로 언어 선택만으로는 부족하고, 컴파일러 매크로 주입(CBRD-29001 범위)이 함께 필요하다.
- 반대로 매크로만 넣고 언어를 C로 두어도 부족하다. `src/query/query_hash_join.c`에 GCC 매크로를 넣고 C로 돌리면 `src/query/expr_batch.h:75`의 `namespace cubxasl {` 에서 0.12초 만에 멈추고, C++로 돌리면 6초 동안 분석해 warning 887건과 style 113건을 낸다.
- 헤더도 같다. `src/storage/heap_file.h`를 단독 검사하면 `oos_small_vector.hpp:36`의 `template<...`에서 멈춘다. C++ 토큰이 있는 `src/*.h`는 54개다.
- C++ 모드에서만 나온 지적의 대부분은 노이즈성 규칙이다(`uninitMemberVarNoCtor` 3,066, `dangerousTypeCast` 2,164). 의미 있는 규칙 511건의 내역은 `nullPointerRedundantCheck` 325, `assertWithSideEffect` 117, `invalidPrintfArgType_sint` 23, `ctunullpointer` 9, `nullPointerOutOfMemory` 7, `uninitvar` 6, `nullPointer` 6, `wrongPrintfScanfArgNum` 6, `autoVariables` 5, `memleakOnRealloc` 4 등이다. 표본 2건만 확인했고 나머지는 후보다.
  - 실제 결함: `src/executables/master_heartbeat.c:1452` `pids = (pid_t *) realloc (pids, size);`는 `realloc`이 실패하면 원래 포인터를 잃는다. C++ 모드의 `memleakOnRealloc` 4건(`master_heartbeat.c:1452, 6415`, `parser_support.c:4703`, `name_resolution.c:352`, 코드 확인으로 같은 구조체의 `:334` 추가)은 모두 Epic CBRD-29099의 소규모 C 결함 Sub-task에서 수정을 추적하며, 이 Sub-task는 수정을 맡지 않는다. `master_heartbeat.c:1452, 6415`는 [CBRD-29001](https://jira.cubrid.org/browse/CBRD-29001)의 Tier 2 교차 검출 목록에도 있다.
  - 오탐: `src/storage/heap_file.c:20092` `wrongPrintfScanfArgNum`은 cppcheck에 `-I`가 없어 `VFID_AS_ARGS` 매크로를 펼치지 못해 생긴다.

### 부차 범위: clang-tidy, clangd 언어 판정과 설정 부재 (D-4)

- clang-tidy와 clangd는 compile DB에 엔트리가 있으면 `-x c++ -std=c++17`로 올바르게 해석한다. 엔트리가 없으면 확장자로 C를 고르고, `src/compat/dbtype_def.h:826`의 `bool`과 `thread_compat.hpp`의 `<thread>`에서 파싱이 멈춰 검사가 하나도 돌지 않는다. compile DB 심볼릭 링크는 추적되지 않는 개발자별 설정이다.
- clangd는 헤더의 컴파일 명령을 이름이 가까운 TU에서 빌려 온다. `src/compat`의 핵심 헤더 4개(`dbtype_def.h`, `dbtype.h`, `dbtran_def.h`, `dbtype_function.h`)는 진짜 C로 컴파일되는 `dbtype_function.c`의 명령을 빌려 C 헤더로 해석된다. 그래서 편집기에 가짜 `bool` 오류가 나오고 C++ 진단은 가려진다. 같은 방식으로 표본 조사한 다른 헤더 41개는 C++로 해석되었다.
- 저장소에 `.clang-tidy`가 없어 C++ 검사 집합(예: `bugprone-undefined-memory-manipulation`, `cppcoreguidelines-pro-type-member-init`)이 정해져 있지 않다. `.clang-tidy`의 위치(루트 대 별도 경로)는 CBRD-29001에서 검토 중이다. 이 Sub-task는 어떤 설정을 쓰든 `.c`/`.h`/`.i`를 C++로 해석하게 하는 언어 판정 부분만 다룬다.
- 일반적인 도구 동작으로, CodeQL `--build-mode=none`도 확장자로 언어를 정해 `.c`를 C로 추출한다. 같은 C++ 소스를 `.c`와 `.cpp`로 저장한 소규모 재현에서 `.c` 쪽은 추출 오류 500건, `.cpp` 쪽은 0건이었다. [CBRD-28954](https://jira.cubrid.org/browse/CBRD-28954)가 traced 빌드 대신 build-mode none을 택할 경우 같은 문제가 생긴다.

### 다른 Sub-task와의 경계

- [CBRD-29001](https://jira.cubrid.org/browse/CBRD-29001) (Open): CI 정적 분석 강화 제안이다. cppcheck 버전 업그레이드, 컴파일러 매크로와 `-I`/compile DB 주입, suppression 목록과 심각도 재검토, clang-tidy/Clang-SA/CodeQL 추가, PR 게이트와 정기 분석의 분리를 다룬다. 2026-12-16 리뷰 코멘트에서 "정기 분석부터, PR 차단은 오탐률 확인 뒤"로 단계가 정해졌다. CBRD-29001은 조용한 스킵의 원인을 매크로 미지정으로 설명하지만, 언어 판정(`.c`가 C로 파싱됨)은 다루지 않는다. 이 Sub-task는 그 빠진 축을 측정 근거와 함께 보완하며, 도입 단계와 차단 정책은 CBRD-29001의 결정을 따른다.
- [CBRD-28957](https://jira.cubrid.org/browse/CBRD-28957) (`[Scan][Cppcheck]`, Resolved): 컴파일러 매크로를 보완한 cppcheck로 `src/` 전체를 한 번 스캔하고 트리아지한 작업이다. 이 Sub-task는 CI와 개발 도구의 상시 설정을 다루며, C++ 모드 지적 511건의 개별 트리아지는 범위 밖이다(필요하면 CBRD-28957 방식으로 별도 등록).
- `realloc` 누수 수정(`master_heartbeat.c:1452, 6415`, `parser_support.c:4703`, `name_resolution.c:334, 352`)은 Epic CBRD-29099의 소규모 C 결함 Sub-task가 맡는다. 이 Sub-task는 그 누수들이 CI에서 보이지 않았던 원인(언어 판정)만 다룬다.

### ANALYSIS 확인 사항

- 적용 범위: 모든 `src/**/*.c|*.h`에 `--language=c++`을 줄지, CMake가 `LANGUAGE CXX`로 지정한 파일만 고를지 정한다. 진짜 C로 남은 추적 파일(`src/compat/dbtype_function.c`, `src/executables/gencat.c`, `src/cm_common/cm_broker_jni.c`)과 C TU가 함께 쓰는 헤더를 어떻게 다룰지도 정한다. `--project=compile_commands.json`을 쓸 때 cppcheck가 엔트리의 `-x c++`를 따르는지는 확인하지 않았다.
- suppression: `syntaxError`/`preprocessorErrorDirective`를 전역 억제하는 대신 "분석하지 못한 파일"로 드러낼지 정한다(CBRD-29001과 공동 결정).
- 기존 코드 지적: C++ 모드에서는 지금까지 숨어 있던 기존 코드의 `error` 등급 지적(예: `memleakOnRealloc`, `uninitvar`, `nullPointer`)이 그 파일을 고치는 PR의 게이트를 실패시킬 수 있다(추정). baseline 비교나 변경 라인 필터가 필요한지 정한다.
- clangd/clang-tidy: 추적되는 `.clangd`(예: `.c`/`.h`/`.i`에 `-xc++ -std=c++17` 추가, 진짜 C 파일 제외)를 둘지 정한다.

### Additional Information

- 측정 도구: cppcheck 2.22.0(로컬). CI는 2.13.0을 쓴다. 두 버전 모두 확장자로 언어를 정하고 `--language` 옵션을 지원하며 "invalid C code" `syntaxError`가 나지만, 건수는 버전에 따라 다를 수 있다.
- CI는 변경 파일만 검사한다. 위 측정은 어떤 파일이든 수정될 때 CI가 놓칠 수 있는 범위를 보려고 338개 전체를 검사한 결과다(서브모듈 `cubrid-cci` 일부 포함).
- 재현 명령(저장소 루트, 파일 하나):

  ```bash
  cppcheck --force --inline-suppr --quiet --enable=warning src/query/query_hash_join.c
  cppcheck --force --inline-suppr --quiet --enable=warning --language=c++ src/query/query_hash_join.c
  ```

### Definition of done

- CI `cppcheck`가 C++로 컴파일되는 `.c`/`.h` 파일을 C++로 파싱하고, 파싱 실패가 조용히 억제되지 않는다(표시 방식은 ANALYSIS 결정).
- 진짜 C 파일은 C로 검사되거나 제외 근거가 기록된다.
- clangd/clang-tidy 언어 판정 방안이 결정되고 반영되거나, 보류 근거가 기록된다.

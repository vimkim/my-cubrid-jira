# [Build] GNU Bison 3.7 이상에서 csql_grammar 빌드가 멈추고 최신 Bison과 호환되지 않는 문제

**한 줄 요약**: CMake가 Bison 3.0.0 이상을 허용하지만, 최신 리눅스 배포판의 GNU Bison 3.7 이상으로 빌드하면 `CMakeLists.txt`의 `-r all` 옵션 때문에 `gen_csql_grammar` 단계가 사실상 무한 대기(타임아웃)에 빠지고, 생성 코드의 Release 경고 및 deprecated 지시문 호환성 문제가 발생한다.

## Issue Triage

**이슈 수행 목적**: 개발자 환경과 CI 이미지가 2018년에 출시된 GNU Bison 3.0.5 수동 빌드에 묶이지 않고, 최신 리눅스 배포판이 기본 제공하는 GNU Bison 3.7 이상에서도 CUBRID가 정상 시간 안에 경고 없이 빌드되도록 한다.

**이슈 수행 이유**: `3rdparty/CMakeLists.txt:216`은 `find_package(BISON 3.0.0 REQUIRED)`로 시스템 Bison 3.7.4(Rocky Linux 9/RHEL 9) 등을 그대로 통과시키고, `3rdparty/README.md:19`도 시스템 Bison 3.0.0+ 사용을 안내한다. 그러나 실제 빌드 시 `CMakeLists.txt:350`의 `-r all`이 Bison 3.7부터 도입된 conflict counterexample 생성(`counterexamples`)을 켜면서 `csql_grammar.yy`의 2,447개 GLR 충돌을 처리하다 빌드가 멈춘다. `-r all`을 우회하더라도 Bison 3.7.4가 생성한 `csql_grammar.c`는 GCC Release 빌드에서 `-Wmaybe-uninitialized` 경고를 새로 유발하고(`-Werror` 시 실패), `load_grammar.yy`는 deprecated 지시문 경고를 출력한다.

**영향**: Rocky Linux 9, RHEL 9, Ubuntu 22.04/24.04 등 최신 리눅스 환경에서 시스템 `bison`으로 CUBRID를 빌드하려는 모든 개발자와 신규 CI/컨테이너 구축 작업이 `gen_csql_grammar` 단계에서 타임아웃으로 중단되거나, Bison 3.0.5를 소스에서 별도 컴파일해야 하는 유지보수 비용을 겪는다. Bison 3.7.4(Rocky Linux 9)와 3.0.5를 `develop`(`ee957d8b63`)에서 실측 검증했으며, Ubuntu/Fedora 기본 버전인 Bison 3.8.2와 전체 런타임 SQL/loaddb 회귀 동등성은 ANALYSIS 단계에서 추가 확인이 필요하다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

CUBRID `develop` 브랜치는 `3rdparty/CMakeLists.txt:216`에서 `find_package(BISON 3.0.0 REQUIRED)`로 Bison 3.0.0 이상을 허용하지만, 실제로는 `docs/install_build_requirements.md:48-51`에 고정된 GNU Bison 3.0.5 외의 최신 Bison(3.7 이상)에서 빌드가 중단되거나 호환성 경고가 발생한다. `develop`(`ee957d8b63`) 기준 Bison 3.0.5와 시스템 Bison 3.7.4를 격리 환경에서 비교 측정한 결과, 원인은 크게 네 가지로 확인된다.

### 1. 핵심 원인: `CMakeLists.txt`의 `-r all`이 Bison 3.7+에서 `counterexamples`를 활성화하여 빌드가 멈춤

`CMakeLists.txt:350`은 CSQL 파서 생성 시 `-r all`을 고정 전달한다.

```cmake
# CMakeLists.txt:350
set(BISON_CSQL_FLAGS "--no-lines --name-prefix=csql_yy -d -r all")
```

GNU Bison 3.0.5에서 `-r all`은 `state,itemset,lookahead,solved` 네 항목만 포함하지만, GNU Bison 3.7부터는 `-r all`에 `counterexamples`(`cex`)가 추가되었다. `src/parser/csql_grammar.y`는 26,895줄 규모의 `%glr-parser` 문법으로, 4,249개 LALR 상태 중 205개 상태에 충돌이 존재한다(Bison 3.0.5 기준 S/R 858건, R/R 1,564건; Bison 3.7.4 기준 S/R 858건, R/R 1,589건, 총 2,447건).

Bison 3.7.4는 `-r all` 실행 시 충돌마다 반례(counterexample) 탐색을 수행하며 충돌당 6초 상한(`time limit exceeded: 6.000000`)을 둔다. 실측 결과 90초 제한 시간 안에 `time limit exceeded: 6.000000`이 14회 발생하며 전체 4,249개 상태 중 326개 상태(7.7%)만 기록한 채 타임아웃(`rc=124`)되어 `csql_grammar.c`와 `csql_grammar.h`가 아예 생성되지 않았다. 반면 `-r`에서 `counterexamples`를 제외한 `state,lookahead,itemset,solved`(Bison 3.0.5의 `-r all`과 동일한 리포트 구성)로 실행하면 2.298초 만에 정상 종료(`rc=0`)했다.

플래그 이분 측정 결과는 다음과 같다(각 실행 상한 `timeout 90`).

| 대상 문법 | Bison 버전 | 플래그 (`-o` 외) | 종료 코드 | 소요 시간 | 생성 결과 |
|---|---|---|---:|---:|---|
| `csql_grammar.yy` | 3.0.5 | `--no-lines --name-prefix=csql_yy -d -r all` | 0 | 1.061s | `.c`, `.h`, `.output` 정상 |
| `csql_grammar.yy` | 3.0.5 | `--no-lines --name-prefix=csql_yy -d -r all --debug` | 0 | 1.041s | `.c`, `.h`, `.output` 정상 |
| `csql_grammar.yy` | 3.0.5 | `--no-lines --name-prefix=csql_yy -d -r none` | 0 | 0.789s | `.c`, `.h` 정상 |
| `csql_grammar.yy` | 3.7.4 | `--no-lines --name-prefix=csql_yy -d -r all` | 124 (타임아웃) | 90.131s | `.output` 326/4,249 상태까지만 기록, `.c`/`.h` 미생성 |
| `csql_grammar.yy` | 3.7.4 | `--no-lines --name-prefix=csql_yy -d -r counterexamples` | 124 (타임아웃) | 90.136s | `.output` 부분 기록, `time limit exceeded: 6.000000` 14회 |
| `csql_grammar.yy` | 3.7.4 | `--no-lines --name-prefix=csql_yy -d -r state,lookahead,itemset,solved` | 0 | 2.298s | `.c`, `.h`, `.output` 정상 |
| `csql_grammar.yy` | 3.7.4 | `--no-lines --name-prefix=csql_yy -d -r state,lookahead,itemset` | 0 | 2.233s | `.c`, `.h`, `.output` 정상 |
| `csql_grammar.yy` | 3.7.4 | `--no-lines --name-prefix=csql_yy -d -r state,lookahead,itemset,solved --debug` | 0 | 2.219s | `.c`, `.h`, `.output` 정상 |
| `csql_grammar.yy` | 3.7.4 | `--no-lines --name-prefix=csql_yy -d -r none` | 0 | 1.827s | `.c`, `.h` 정상 |
| `load_grammar.yy` | 3.0.5 | `-d -r all` | 0 | 0.078s | `.cpp`, `.hpp`, `.output`, `location.hh`, `position.hh`, `stack.hh` |
| `load_grammar.yy` | 3.7.4 | `-d -r all` | 0 | 0.161s | 정상(충돌 0건), deprecated 경고 출력 |

참고로 `CMakeLists.txt:364`의 `BISON_LOADER_FLAGS`도 `-d -r all`을 사용한다. 현재 `src/loaddb/load_grammar.yy`에는 충돌이 0건이어서 0.161초에 끝나지만, 향후 충돌이 추가되면 같은 지연 위험에 노출된다.

### 2. 컴파일 검증: Bison 3.7.4 생성 `csql_grammar.c`의 GCC Release `-Wmaybe-uninitialized` 경고 및 `-Werror` 실패

`-r all`을 `state,lookahead,itemset,solved`로 바꿔 Bison 3.7.4가 생성한 파서(`csql_grammar.c`, `csql_grammar.h`, `load_grammar.cpp`, `load_grammar.hpp`)와 관련 번역 단위(`csql_lexer.c`, `keyword.c`, `parse_tree_cl.c`, `scanner_support.c`, `load_lexer.cpp`, `load_driver.cpp`, `load_semantic_helper.cpp`, `csql.c`, `db_vdb.c`)를 실제 CMake `compile_commands.json` 플래그로 컴파일해 비교했다.

- **GCC 11.5.0 Debug (`--debug` 포함)**: 위 모든 번역 단위가 오류 0건, 경고 0건으로 컴파일되었고, `nm -g --defined-only` 기준 `csql_grammar.c.o`의 외부 심볼 목록도 Bison 3.0.5 결과와 동일했다.
- **GCC 11.5.0 Release (`-O2 -DNDEBUG -finline-functions`, `--debug` 미포함)**:
  - Bison 3.0.5 생성 `csql_grammar.c`: 경고 0건 (`-Werror` 포함 시에도 `rc=0`).
  - Bison 3.7.4 생성 `csql_grammar.c`: `yyresolveLocations.isra`가 `src/parser/csql_grammar.y:431-462`의 사용자 정의 `YYLLOC_DEFAULT` 매크로를 확장하는 지점에서 `-Wmaybe-uninitialized` 경고가 2건 새로 발생하며, `-Werror` 적용 시 컴파일이 실패(`rc=1`)한다.

```text
csql_grammar.c: In function 'yyresolveLocations.isra':
csql_grammar.c:436:53: warning: 'yyrhsloc' may be used uninitialized [-Wmaybe-uninitialized]
  436 |           (Current).first_line   = YYRHSLOC (Rhs, 1).first_line;        \
      |                                                     ^
csql_grammar.c:43453:11: note: in expansion of macro 'YYLLOC_DEFAULT'
43453 |           YYLLOC_DEFAULT ((yys1->yyloc), yyrhsloc, yynrhs);
      |           ^~~~~~~~~~~~~~
csql_grammar.c:43425:26: note: 'yyrhsloc' declared here
43425 |           yyGLRStackItem yyrhsloc[1 + YYMAXRHS];
      |                          ^~~~~~~~
csql_grammar.c:441:53: warning: 'yyrhsloc[1].yystate.yyloc.start_line' may be used uninitialized [-Wmaybe-uninitialized]
```

Bison 3.7.4의 `glr.c` 스켈레톤은 `yyresolveLocations` 내부에서 `YYLLOC_DEFAULT` 호출 전후의 `yychar`/`yylval`/`yylloc` 저장·복원 블록을 제거하면서 GCC `-O2` IPA-SRA가 `yyrhsloc` 초기화를 추적하지 못해 경고가 노출된다. 반면 `src/parser/csql_grammar.y:561-565`의 `BEGIN_SUPPRESS_WARNING_BISON_FLEX`는 `-Wimplicit-fallthrough`만 억제한다. (`CBRD-28818`, `CBRD-28961`, `CBRD-29049`에서 추진 중인 `-Werror` 정비와도 직접 맞물리며, `CBRD-29049` 댓글에서도 GCC 11.5 + Bison 3.7.4 Release `-Werror` 실패가 보고된 바 있다.)

- **Clang 23.1.5 Debug**: Bison 3.7.4 생성 `load_grammar.cpp`는 `rc=0`으로 컴파일되며 `yynerrs_` 미사용 경고(`-Wunused-but-set-variable`) 1건만 출력했다. 반면 Bison 3.0.5 때문에 `cubrid/CMakeLists.txt:883-891`, `sa/CMakeLists.txt:872-880`, `cs/CMakeLists.txt:692-700`에 추가되어 있던 `-Wno-deprecated-copy-with-user-provided-copy` 경고는 Bison 3.7.4에서는 더 이상 발생하지 않았다.

### 3. 문법 지시문 및 레거시 전처리 호환성 문제

- **`src/loaddb/load_grammar.yy:27`의 `%define parser_class_name { parser }`**: Bison 3.7.4 실행 시 매번 다음 deprecated 경고를 출력한다.
  ```text
  src/loaddb/load_grammar.yy:27.1-36: warning: deprecated directive: '%define parser_class_name { parser }', use '%define api.parser.class { parser }' [-Wdeprecated]
  src/loaddb/load_grammar.yy: warning: fix-its can be applied.  Rerun with option '--update'. [-Wother]
  ```
  단, 이를 `%define api.parser.class { parser }`로 단순 교체하면 Bison 3.0.5에서 `error: %define variable 'api.parser.class' is not used` 오류로 빌드가 실패함을 실측으로 확인했다. 따라서 Bison 3.0.5 하위 호환 유지 여부에 따라 처리 전략이 달라진다.
- **`src/loaddb/load_grammar.yy:24`의 `%require "3.0"`**: Bison 3.2 이상에서도 하위 호환용 스텁 파일 `position.hh`, `stack.hh`를 계속 생성하게 만든다.
- **`CMakeLists.txt:350`의 `--name-prefix=csql_yy` 및 `cmake/upgrade_bison_grammar.cmake`**: 레거시 옵션 `--name-prefix`(후속 대체 `%define api.prefix`)와 Bison 2.x 호환용 치환 스크립트(`%{/*%CODE_REQUIRES_START%*/` -> `%code requires{`)가 남아 있다.

### 4. CMake 요구 버전 및 문서 불일치

- `3rdparty/CMakeLists.txt:216`은 `find_package(BISON 3.0.0 REQUIRED)`만 검사하여 Bison 3.7+ 환경을 경고 없이 통과시킨 뒤 빌드 중 타임아웃을 유발한다. (`3rdparty/CMakeLists.txt:210`에는 `WITH_LIBFLEX` 변수 오타도 존재한다.)
- `3rdparty/README.md:19`는 `bison 3.0.0+ required (On Linux; provided by the system)`로 안내하지만, `docs/install_build_requirements.md:48-51`은 `BISON_VERSION=3.0.5` 소스 빌드를 안내하여 문서 간 내용이 충돌한다.

## Test Build

- **Revision**: `develop` (`ee957d8b63`)
- **OS / Toolchain**: Rocky Linux 9, CMake 3.26.5, Ninja, Flex 2.6.4, GCC 11.5.0, Clang 23.1.5
- **Bison 비교 대상**: GNU Bison 3.0.5 vs 시스템 `/usr/bin/bison` (GNU Bison 3.7.4)
- **미검증 대상**: GNU Bison 3.8.2(Ubuntu 22.04/24.04, Fedora 기본 버전), Windows `win_flex_bison` 2.5.22, Bison 3.7+ 생성 파서의 런타임 SQL/loaddb 회귀 테스트

## Repro

1. Bison 3.7.4가 설치된 리눅스 환경에서 격리 빌드 디렉터리를 구성하고 `gen_csql_grammar`를 실행한다.
   ```sh
   cmake -S . -B /tmp/build-bison37 -G Ninja \
     -DCMAKE_BUILD_TYPE=Debug \
     -DCMAKE_INSTALL_PREFIX=/tmp/install-bison37 \
     -DBISON_EXECUTABLE=/usr/bin/bison \
     -DUNIT_TESTS=OFF
   timeout 90 cmake --build /tmp/build-bison37 --target gen_csql_grammar
   ```
2. 동일 조건에서 `csql_grammar.y`를 전처리한 뒤 `-r all`과 `-r state,lookahead,itemset,solved`를 직접 비교한다.
   ```sh
   cmake -DGRAMMAR_INPUT_FILE=src/parser/csql_grammar.y \
     -DGRAMMAR_OUTPUT_FILE=/tmp/csql_grammar.yy \
     -P cmake/upgrade_bison_grammar.cmake
   timeout 90 /usr/bin/bison --no-lines --name-prefix=csql_yy -d -r all \
     -o /tmp/csql_grammar.c /tmp/csql_grammar.yy
   /usr/bin/bison --no-lines --name-prefix=csql_yy -d -r state,lookahead,itemset,solved \
     -o /tmp/csql_grammar.c /tmp/csql_grammar.yy
   ```
3. Bison 3.7.4로 생성한 Release용 `csql_grammar.c`를 CUBRID Release 컴파일 플래그(`-O2 -DNDEBUG -finline-functions -Wall -Wextra -Werror`)로 컴파일한다.

## Expected Result

- `find_package(BISON 3.0.0 REQUIRED)`를 통과하는 GNU Bison 3.7 이상 환경에서 `gen_csql_grammar`와 `gen_loader_grammar`가 수 초 내에 완료된다.
- Bison 실행 시 deprecated 지시문 경고 없이 생성되며, 생성된 C/C++ 파서 소스가 Debug 및 Release(및 `-Werror`) 빌드에서 신규 경고나 오류 없이 컴파일된다.

## Actual Result

- `gen_csql_grammar`가 `-r all`의 `counterexamples` 탐색 때문에 충돌당 6초 타임아웃(`time limit exceeded: 6.000000`)을 반복하며 90초 제한 내 326/4,249 상태만 진행하고 종료 코드 124로 중단된다.
- `-r all`을 우회해 생성한 `csql_grammar.c`를 GCC 11.5.0 Release로 컴파일하면 `yyresolveLocations.isra`에서 `-Wmaybe-uninitialized` 경고 2건이 새로 발생하고 `-Werror` 시 실패한다.
- `gen_loader_grammar`는 `load_grammar.yy:27`의 `%define parser_class_name` deprecated 경고를 출력한다.

## Additional Information

ANALYSIS 단계에서 검토할 사항은 다음과 같다.

1. **지원 Bison 버전 정책**: Bison 3.0.5(`cubridci/cubridci:develop` 및 기존 Windows `win_flex_bison` 포함) 하위 호환을 유지하면서 3.7+/3.8+를 함께 지원할지, 최소 지원 Bison 버전을 상향할지 결정이 필요하다.
2. **CMake `-r` 리포트 플래그 정책**: 기본 빌드에서 `-r` 리포트 생성을 유지하되 `state,lookahead,itemset,solved`로 명시할지, 또는 평소에는 `-r none`으로 두고 충돌 보고서가 필요할 때만 옵트인할지 결정이 필요하다(`CMakeLists.txt:350`, `CMakeLists.txt:364`).
3. **Bison 3.8.x 검증 및 스켈레톤 경고 대응**: Ubuntu 22.04/24.04 및 Fedora 기본 버전인 Bison 3.8.2에서의 생성·컴파일 결과와, Bison 3.7+ `glr.c`의 `yyresolveLocations` `-Wmaybe-uninitialized` 경고 및 `load_grammar.yy` deprecated 지시문 대응 방안을 확정해야 한다.
4. **런타임 회귀 동등성 확인**: Bison 3.0.5와 3.7+/3.8+가 생성한 CSQL GLR 파서 및 loaddb LALR 파서 간 파싱 동작과 에러 메시지 차이를 `test_sql`, `test_medium`, `test_shell`, `loaddb` 단위 테스트로 검증해야 한다.
5. **문서 및 CI 이미지 정합성**: `docs/install_build_requirements.md`, `3rdparty/README.md`, `3rdparty/CMakeLists.txt` 및 CI 빌드 이미지의 Bison 버전 정책을 일치시켜야 한다.

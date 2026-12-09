# [BUILD] build.sh가 CMakePresets.json으로 구성하도록 바꿔 빌드 설정을 한 곳에서 관리

**한 줄 요약**: Linux 빌드 설정이 `build.sh` 와 `CMakePresets.json` 에 따로 정의되어 있고 두 곳이 이미 어긋나 있다(예: preset 빌드에는 `SUPPORT_XA` 가 없다). `build.sh` 의 현재 기본값을 preset의 기본값으로 옮기고, `build.sh` 는 preset으로 구성하는 실행 스크립트가 되게 해서 두 진입점을 하나로 통합한다.

## Issue Triage

**이슈 수행 목적**: 빌드 구성(빌드 타입, 캐시 변수, 컴파일러, 설치 경로, 빌드 디렉터리)을 `CMakePresets.json` 한 곳에서 정의한다. `./build.sh -m <mode>` 와 `cmake --preset <mode>` 가 같은 구성을 만들게 한다. 사용자가 다른 값을 원하면 `build.sh` 옵션이나 개인 `CMakeUserPresets.json` 으로 덮어쓸 수 있게 한다.

**이슈 수행 이유**: [CBRD-25451](https://jira.cubrid.org/browse/CBRD-25451)에서 IDE·정적 분석 도구 연동을 위해 `CMakePresets.json` 을 도입했지만, `build.sh` 는 구성 값을 계속 자체 로직으로 만든다. 그래서 `build.sh` 에 값을 추가할 때마다 preset을 따로 고쳐야 하고, 이미 놓친 사례가 있다. `build.sh` 는 CBRD-26862(`88be3e3a17`)부터 항상 `-DSUPPORT_XA=true` 를 넘기지만 preset에는 이 값이 없다. Clang 지원(CBRD-25784)은 `build.sh` 가 환경 변수 `CC`/`CXX`/`CFLAGS`/`CXXFLAGS` 로 처리해서 preset과 `CMakeLists.txt` 어디에도 남지 않는다.

**영향**: preset으로 빌드한 개발자는 CI와 다른 바이너리를 시험하게 된다. `CCI_XA` 가 없으면 `src/query/dblink_2pc*.c`, `dblink_global_tran_catalog.c` 가 빌드에서 빠지고, `log_2pc.c`(17곳), `boot_sr.c`(9곳)의 2PC 처리 경로가 바뀐다. 그래서 DBLink 2PC·XA 관련 테스트가 preset 빌드에서는 실패하고 CI에서는 통과할 수 있다. 작성자는 로컬 preset 빌드에서 이 차이를 겪었다. 공식 preset 사용자 수와 실제 사례 수는 확인하지 않았다. 두 곳을 손으로 맞추는 한 같은 종류의 누락은 다시 생길 수 있다.

**이슈 수행 방안**: 작성자 제안 방향은 아래 "제안 구조"와 같다. `build.sh` 기본값을 preset 기본값으로 삼고, `build.sh` 는 내부에서 `cmake --preset` 을 호출하며, 기존 옵션은 preset 값을 덮어쓰는 수단으로 남긴다. 세부 설계와 구현 범위는 ANALYSIS 단계에서 결정한다.

---

## AI-Generated Context

## Description

기준 소스: `CUBRID/cubrid` `origin/develop` `9a66933413`(2026-12-09). 아래 내용은 이 리비전의 `build.sh`, `CMakePresets.json`, `CMakeLists.txt` 를 읽어 정리했다.

### 현재 두 진입점의 차이

| 항목 | build.sh (CI·패키징이 사용) | CMakePresets.json | 차이 |
|---|---|---|---|
| `SUPPORT_XA` | 항상 `-DSUPPORT_XA=true` (`build.sh:40`, `:298`) | 없음, 그래서 `CCI_XA` 미정의 | 기능 차이 |
| 설치 경로 | `<build_dir>/_install/CUBRID`, `-p` 로 변경 (`build.sh:592`) | `$env{CUBRID}`, 환경 변수가 없으면 빈 값 | 다름 |
| 빌드 디렉터리 | `<source>/build_<target>_<mode>` (예: `build_x86_64_release`) | `build_preset_<preset 이름>` | 이름만 다름 |
| 컴파일러 | `-C gcc`, `-C clang`, `-C clangN` 이 `CC`/`CXX` 환경 변수 지정 | 없음 | preset에 없음 |
| Clang 경고 완화 | `CFLAGS` 에 `-Wno-int-conversion -Wno-implicit-function-declaration`, `CXXFLAGS` 에 `-Wno-c++11-narrowing -Wno-non-pod-varargs` (`build.sh:197-198`) | 없음 | `build.sh` 에만 있음 |
| 빌드 타입 5종 (`release`, `debug`, `optdebug`, `coverage`, `profile`) | `-m` | 같은 이름의 preset | 일치 |
| `WITH_CCI`, Ninja generator | `true`, Ninja (`-g make` 로 변경) | `true`, Ninja | 일치 |
| `CMAKE_EXPORT_COMPILE_COMMANDS` | 없음 | `ON` | preset에만 있음 |

`SUPPORT_XA` 가 동작을 바꾸는 예: `log_2pc.c` 의 global transaction attach 경로는 `CCI_XA` 가 있을 때만 아직 loose end로 바뀌지 않은 prepared 트랜잭션을 직접 찾는다. 없을 때는 참여자 CAS 연결이 열려 있는 동안 `ER_LOG_2PC_UNKNOWN_GTID` 를 반환한다(`log_2pc.c:1347` 주석). DBLink 2PC 데몬(`dblink_2pc_daemon.c`)과 `_db_global_tran` 카탈로그 처리(`dblink_global_tran_catalog.c`)는 파일 전체가 `#ifdef CCI_XA` 안에 있다.

Clang 구성은 `CMakeLists.txt` 에도 비어 있다. GCC 분기(`CMakeLists.txt:223-274`)는 공통 플래그(`-ggdb -fno-omit-frame-pointer -fPIE`), `-std=c++17`, 빌드 타입별 플래그(OptDebug의 `-DCUBRID_OPTDEBUG` 포함)를 붙이지만, `elseif (CMAKE_CXX_COMPILER_ID STREQUAL "Clang")` 분기(`:275`)는 비어 있다. 그래서 Clang 빌드는 C++ 표준을 컴파일러 기본값에 맡기고, OptDebug 빌드에서도 `CUBRID_OPTDEBUG` 가 정의되지 않는다.

### 제안 구조

역할을 다음처럼 나눈다.

| 파일 | 맡는 일 |
|---|---|
| `CMakePresets.json` | 구성의 단일 기준. 빌드 타입별 preset, 공통 캐시 변수(`SUPPORT_XA`, `WITH_CCI`), generator, 빌드 디렉터리와 설치 경로 기본값, 컴파일러 선택 preset |
| `CMakeLists.txt` | 컴파일러별 플래그. Clang 플래그도 여기로 옮긴다 |
| `build.sh` | 실행 순서와 빌드 외 준비: 버전 확인, 서브모듈 준비, `JAVA_HOME`, clean, build, install, cpack 패키징. 옵션을 preset 이름과 덮어쓸 값으로 바꿔 `cmake --preset` 을 호출 |

preset 기본값은 `build.sh` 의 현재 기본값을 따른다.

- `default` 에 `SUPPORT_XA=true` 를 추가한다.
- `binaryDir` 를 `${sourceDir}/build_x86_64_${presetName}` 로 바꾸면 `release` 등 5개 preset의 빌드 디렉터리가 `build.sh` 기본값(`build_x86_64_release` 등)과 같아진다.
- 설치 경로는 preset 스키마 v3의 `installDir` 를 `${sourceDir}/build_x86_64_${presetName}/_install/CUBRID` 로 둔다. 이 값은 `build.sh` 기본값과 같다. 지금의 `$env{CUBRID}` 동작을 원하는 개발자는 `CMakeUserPresets.json` 으로 덮어쓴다.

`build.sh` 옵션은 preset 위에 덮어쓰는 값으로 바꾼다. 명령행 값이 preset보다 우선하는 것은 CMake 3.26.5에서 확인했다(`cmake -S <src> --preset release -B <dir> -G "Unix Makefiles" -DCMAKE_INSTALL_PREFIX=<path>` 를 실행하면 네 값이 모두 명령행 값으로 들어간다).

| build.sh 옵션 | 통합 후 동작 |
|---|---|
| `-m <mode>` | preset `<mode>` 선택 |
| `-C clang` | Clang preset 선택(예: `<mode>-clang`, 이름은 ANALYSIS에서 결정) |
| `-C clangN` | Clang preset + `-DCMAKE_C_COMPILER=clang-N -DCMAKE_CXX_COMPILER=clang++-N` |
| `-b <dir>` | `-B <dir>` |
| `-p <dir>` | `-DCMAKE_INSTALL_PREFIX=<dir>` |
| `-g make` | `-G "Unix Makefiles"` |
| `-c "<opts>"` | preset 뒤에 그대로 붙여 캐시 변수를 덮어씀(예: `-c "-DSUPPORT_XA=false"`) |
| (신규) `-P <preset>` | `CMakeUserPresets.json` 의 preset을 포함해 임의의 configure preset 사용. `-m`/`-C` 대신 쓴다 |
| `-t i386` | 삭제 후보. `CMakeLists.txt` 가 32bit 빌드를 FATAL로 막으므로 동작하지 않는 경로다 |
| `-x` | 삭제 후보. `support_xa` 가 이미 `true` 라 효과가 없다 |

Clang은 실험 지원이므로 기존 동작 호환을 고려하지 않고 정리한다. preset은 컴파일러만 고르고, `build.sh` 의 `CFLAGS`/`CXXFLAGS` 환경 변수 처리는 지운다. 경고 완화 4종과 C++ 표준, 빌드 타입별 플래그는 `CMakeLists.txt` 의 Clang 분기에 둔다. 그러면 `build.sh -C clang` 과 `cmake --preset <mode>-clang` 이 같은 플래그로 빌드된다.

### 통합 후 함께 검토할 preset

작성자가 개인 `CMakeUserPresets.json`(CMake가 공식 preset과 함께 읽는 개인 파일)에서 써 온 구성이다. 통합 구조가 정해진 뒤 공식 preset에 넣을지 판단한다.

| 후보 | 구성 | 검토할 점 |
|---|---|---|
| Sanitizer preset | Debug + `-fsanitize=address` 또는 `-fsanitize=address,undefined -fno-sanitize-recover=all`, `-O1 -fno-omit-frame-pointer -fno-optimize-sibling-calls`, 링커에도 같은 `-fsanitize` | `-P` 로 `build.sh` 에서도 쓸 수 있다. 패키징 대상인지 |
| `ccache`, 색상 진단 | `CMAKE_<LANG>_COMPILER_LAUNCHER=ccache`, `CMAKE_COLOR_DIAGNOSTICS=ON` | ccache가 없는 환경이 있으므로 기본값이 아닌 선택형으로. `CMAKE_COLOR_DIAGNOSTICS` 는 CMake 3.24 이상 필요 |

### Options for Analysis

아래는 후보이며 선택은 ANALYSIS에서 한다.

| 후보 방안 | 기대 효과와 장점 | 한계·단점과 실패 조건 | 비용·위험·호환성 | 근거와 ANALYSIS 확인 사항 |
|---|---|---|---|---|
| A. 지금 구조를 유지하고 preset 값을 `build.sh` 에 맞춰 손으로 동기화 | 변경이 작다. CI 경로를 건드리지 않는다 | 구성이 두 곳에 남아 같은 누락이 다시 생긴다. Clang 플래그는 계속 환경 변수에만 있다 | 낮음 | `SUPPORT_XA` 누락이 이미 이 방식의 실패 사례다 |
| B. `build.sh` 가 preset으로 구성(제안) | 구성이 한 곳에 모인다. `build.sh` 가 짧아진다. 개인 preset을 `build.sh` 에서도 쓸 수 있다 | preset 기본 빌드 디렉터리와 설치 경로가 바뀌어 preset을 직접 쓰던 개발자는 설정을 옮겨야 한다. `-P` 로 고른 preset의 빌드 모드를 패키지 이름에 어떻게 반영할지 정해야 한다 | CI 진입점이 `build.sh` 를 거치므로 CI 빌드 경로와 패키지 이름이 그대로인지 검증해야 한다 | CI 이미지의 CMake 버전, CI 이미지 스크립트가 기대하는 경로 |

A는 당장 비용이 적지만 누락의 원인을 그대로 둔다. B는 원인을 없애는 대신 CI 이미지와 패키징 경로를 검증해야 한다. CI 이미지의 CMake가 3.21 이상이고 `build.sh` 의 기본 경로와 패키지 이름이 바뀌지 않음을 보일 수 있으면 B가 유리하다. 둘 중 하나라도 확인되지 않으면 A로 `SUPPORT_XA` 만 먼저 맞추고 B를 나중에 진행할 수 있다.

### ANALYSIS 확인 사항

- CI는 `cubridci/cubridci:develop` 이미지의 `/entrypoint.sh build $BUILD_ARGS` 로 빌드한다(`.github/workflows/gha-ci.yml`). 이미지의 CMake 버전이 preset 스키마 v3에 필요한 3.21 이상인지, 스크립트가 `build_x86_64_<mode>` 와 `_install/CUBRID` 경로에 의존하는지 확인한다. `CMakeLists.txt` 는 이미 `cmake_minimum_required(VERSION 3.21)` 이다.
- `cmake -S/-B/-G/-D` 가 preset 값보다 우선하는 동작을 CMake 3.21에서도 확인한다(3.26.5에서만 확인함).
- `-P` 로 임의 preset을 고를 때 패키지 이름의 빌드 모드(`-debug` 접미사 등)를 구하는 방법. 구성 후 캐시의 `CMAKE_BUILD_TYPE` 을 읽는 방법이 후보다.
- 기존 빌드 디렉터리를 다른 generator로 다시 구성하면 CMake가 오류를 낸다. 지금도 같은 제약이 있지만 기본 경로가 합쳐지므로 `build.sh` 와 preset을 번갈아 쓸 때도 생긴다.
- `install`/`package` 를 preset(package preset은 스키마 v6, CMake 3.25 필요)으로 옮길지, 이번 범위에서는 `build.sh` 에 둘지.
- 개인 `CMakeUserPresets.json` 이 상속하는 `default` 등 기존 preset 이름은 유지한다.

### 범위 밖

- Windows 빌드(`win/build.bat`)는 `build.sh` 를 쓰지 않으므로 다루지 않는다.
- `build.sh -h` 도움말 오류(`-i`, `-a`, `-b`, `-j` 설명)는 [CBRD-28411](https://jira.cubrid.org/browse/CBRD-28411)에서 다룬다. 이 이슈에서 옵션을 정리하면 도움말도 바뀌므로 두 이슈의 작업 순서를 맞춘다.

### 관련 이슈

| 이슈 | 관계 |
|---|---|
| [CBRD-25451](https://jira.cubrid.org/browse/CBRD-25451) Support CMake Presets (Closed) | preset 도입. 당시 설명도 `build.sh` 를 비표준 설정 관리로 보고 preset으로 옮기는 방향이었다 |
| [CBRD-28411](https://jira.cubrid.org/browse/CBRD-28411) build.sh 도움말과 실제 옵션 불일치 (Open) | 같은 `build.sh` 옵션을 다룬다 |
| [CBRD-25784](https://jira.cubrid.org/browse/CBRD-25784) Clang 컴파일러로 큐브리드 빌드 지원 (Closed) | `build.sh -C clang` 도입 |
| [CBRD-26862](https://jira.cubrid.org/browse/CBRD-26862) DBLink Coordinator Recovery Code Refine | `build.sh` 가 `SUPPORT_XA` 를 기본으로 켠 변경(`88be3e3a17`) |

## Acceptance Criteria

- 옵션 없이, 그리고 `-m debug`, `-m optdebug` 로 실행한 `./build.sh` 가 변경 전과 같은 빌드 디렉터리, 설치 경로, 패키지 파일 이름을 만든다. 같은 빌드에서 `CMakeCache.txt` 의 `CMAKE_BUILD_TYPE`, `SUPPORT_XA`, `WITH_CCI` 가 변경 전과 같다.
- `cmake --preset <mode>` 와 `./build.sh -m <mode> build` 가 같은 빌드 디렉터리와 같은 캐시 값으로 구성된다.
- `build.sh` 에 캐시 변수 기본값과 컴파일러 플래그를 정하는 코드가 남지 않는다. `-b`, `-p`, `-g`, `-c` 로 준 값은 preset 값보다 우선한다.
- `./build.sh -P <preset>` 으로 `CMakeUserPresets.json` 의 preset을 골라 빌드할 수 있다.
- Clang 빌드의 플래그는 `CMakeLists.txt` 에서 정해지고, `build.sh -C clang` 과 Clang preset의 컴파일 명령이 같다.
- develop CI 빌드가 통과한다.

## 분류 제안

- JIRA 유형: Improve Function/Performance (지금 구조도 동작하지만 두 진입점이 같은 구성을 보장하지 못함). 구조 정리에 무게를 두면 Refactoring도 가능하다.
- 문제 범주: Build / CI / developer tooling, Maintainability / technical debt
- Affects Version/s: guava (develop `9a66933413` 기준. 이전 릴리스 브랜치는 확인하지 않음)

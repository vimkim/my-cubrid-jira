# [BUILD] CMakePresets.json을 build.sh 기준으로 통일하고 검증된 개발용 preset을 추가

**한 줄 요약**: `CMakePresets.json` 의 preset으로 빌드하면 `build.sh` 와 달리 `SUPPORT_XA` 가 꺼져 DBLink 2PC·XA 코드가 빠지는 등 두 빌드 진입점의 설정이 어긋나 있다. 정식 기준인 `build.sh` 에 맞춰 preset을 통일하고, 개발자 로컬 preset에서 써 온 Clang·sanitizer 구성을 업스트림에 추가할지 결정한다.

## Issue Triage

**이슈 수행 목적**: `cmake --preset <이름>` 으로 만든 빌드가 같은 빌드 모드의 `build.sh` 빌드와 같은 기능과 컴파일 정의를 갖게 한다. 개발자가 자주 쓰는 Clang·sanitizer 빌드를 공식 preset으로 제공할지 결정한다.

**이슈 수행 이유**: CUBRID에는 빌드 진입점이 두 개 있다. CI와 패키징이 쓰는 `build.sh` 와, IDE·정적 분석 도구 연동을 위해 [CBRD-25451](https://jira.cubrid.org/browse/CBRD-25451)에서 도입한 `CMakePresets.json` 이다. 이후 `build.sh` 에 추가된 설정이 preset에는 반영되지 않았다. 가장 큰 차이는 `SUPPORT_XA` 다. `build.sh` 는 CBRD-26862(`88be3e3a17`)부터 항상 `-DSUPPORT_XA=true` 를 넘겨 `CCI_XA` 를 정의하지만, preset에는 이 값이 없다. Clang 지원(CBRD-25784)도 `build.sh -C clang` 에만 있고 preset에는 없다.

**영향**: preset으로 빌드한 개발자는 CI와 다른 바이너리를 시험하게 된다. `CCI_XA` 가 없으면 `src/query/dblink_2pc*.c`, `dblink_global_tran_catalog.c` 가 빌드에서 빠지고, `log_2pc.c`(17곳), `boot_sr.c`(9곳) 등의 2PC 처리 경로가 바뀐다. 그래서 DBLink 2PC·XA 관련 테스트가 preset 빌드에서는 실패하고 CI에서는 통과할 수 있다. 원인을 모르는 개발자는 존재하지 않는 결함을 조사하게 된다. 작성자는 로컬 preset 빌드에서 이런 차이를 겪은 뒤 개인 preset에 `SUPPORT_XA=true` 를 추가해 해결했다. 공식 preset 사용자가 얼마나 되는지와 실제 사례가 몇 건인지는 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

기준 소스: `CUBRID/cubrid` `origin/develop` `9a66933413`(2026-12-09). 아래 표는 이 리비전의 `build.sh`, `CMakePresets.json`, `CMakeLists.txt` 를 읽어 정리했다.

### (a) build.sh와 CMakePresets.json의 불일치

| 항목 | build.sh (정식 기준) | CMakePresets.json | 판단 |
|---|---|---|---|
| `SUPPORT_XA` | 항상 `-DSUPPORT_XA=true`, `-c "-DSUPPORT_XA=false"` 로만 끔 (`build.sh:40`, `:298`) | 없음, 그래서 `CCI_XA` 미정의 | 불일치, 기능 차이 발생 |
| 설치 경로 `CMAKE_INSTALL_PREFIX` | `<build_dir>/_install/CUBRID`, `-p` 로 변경 (`build.sh:592`) | `$env{CUBRID}` | 불일치. `CUBRID` 환경 변수가 없으면 빈 값 |
| 빌드 디렉터리 | `<source>/build_<target>_<mode>` (예: `build_x86_64_release`) | `build_preset_<preset 이름>` | 이름 규칙만 다름 |
| 컴파일러 선택 | `-C gcc`, `-C clang`, `-C clangN` 이 `CC`/`CXX` 지정 | 없음 (환경 변수나 시스템 기본값) | preset에 없음 |
| Clang 경고 완화 | `-C clang*` 일 때 `CFLAGS` 에 `-Wno-int-conversion -Wno-implicit-function-declaration`, `CXXFLAGS` 에 `-Wno-c++11-narrowing -Wno-non-pod-varargs` 추가 (`build.sh:197-198`) | 없음 | Clang으로 preset 빌드하면 build.sh Clang 빌드와 경고 집합이 다름 |
| `JAVA_HOME` | `-j` 나 기존 값, 없으면 `/usr/lib/jvm/java` | 없음 | 환경 의존 |
| `cubrid-cci` 서브모듈 | 없으면 자동 init/update | 없음 | 사용자가 직접 준비 |
| 빌드 타입 5종 (`release`, `debug`, `optdebug`, `coverage`, `profile`) | `-m` | 같은 이름의 preset 5개 | 일치 |
| `WITH_CCI`, Ninja generator | `true`, Ninja | `true`, Ninja | 일치 |
| `CMAKE_EXPORT_COMPILE_COMMANDS` | 없음 | `ON` | preset에만 있음, 도구 연동 목적이라 유지 |
| 설치·패키징 | build 대상에 install 포함, `-z` 로 cpack 패키지 생성 | configure·build preset만 있음 | 범위 차이. 패키징은 build.sh 담당으로 보는지 ANALYSIS에서 확인 |

`SUPPORT_XA` 가 실제 동작을 바꾸는 예: `log_2pc.c` 의 global transaction attach 경로는 `CCI_XA` 가 있을 때만 아직 loose end로 바뀌지 않은 prepared 트랜잭션을 직접 찾는다. 없을 때는 참여자 CAS 연결이 아직 열려 있는 동안 `ER_LOG_2PC_UNKNOWN_GTID` 를 반환한다(`log_2pc.c:1347` 주석). DBLink 2PC 데몬(`dblink_2pc_daemon.c`)과 `_db_global_tran` 카탈로그 처리(`dblink_global_tran_catalog.c`)는 파일 전체가 `#ifdef CCI_XA` 안에 있다.

### (b) 업스트림 반영을 검토할 개발용 preset

작성자는 `CMakeUserPresets.json`(CMake가 공식 preset과 함께 읽는 개인 파일)에서 아래 구성을 일상 개발에 써 왔다. 공식 preset에 넣을지와 넣는 방식은 ANALYSIS에서 정한다.

| 후보 | 로컬 구성 | 검토할 점 |
|---|---|---|
| Clang preset | `CMAKE_C_COMPILER=clang`, `CMAKE_CXX_COMPILER=clang++`, Debug·RelWithDebInfo | build.sh의 Clang 경고 완화 4종을 같이 넣어 `-C clang` 과 맞출지 |
| Sanitizer preset | GCC Debug + `-fsanitize=address` 또는 `-fsanitize=address,undefined -fno-sanitize-recover=all`, `-O1 -fno-omit-frame-pointer -fno-optimize-sibling-calls`, 링커에도 같은 `-fsanitize` | 링커 옵션 `-Wl,-rpath-link,/usr/lib64` 은 배포판 의존이라 제외할지 |
| `ccache` launcher, `CMAKE_COLOR_DIAGNOSTICS=ON` | `CMAKE_<LANG>_COMPILER_LAUNCHER=ccache` | ccache가 없는 환경이 있으므로 기본값이 아니라 선택형(hidden preset 상속 등)으로 둘지. `CMAKE_COLOR_DIAGNOSTICS` 는 CMake 3.24 이상이 필요한데 preset 최소 버전은 3.21 |
| Clang 경로의 C++ 표준 | `CMAKE_CXX_STANDARD=17`, `CMAKE_CXX_STANDARD_REQUIRED=ON` | `CMakeLists.txt` 의 GCC 분기만 `-std=c++17` 을 붙이고 Clang 분기는 표준을 지정하지 않는다. preset이 아니라 `CMakeLists.txt` 에서 다룰 문제인지 |

다음 로컬 항목은 브랜치, 개인, 컴파일러 버전에 의존하므로 후보에서 뺀다: `CUBVEC_TEAM_BUILD` 등 `cubvec/*` 브랜치 전용 옵션, 특정 `UNIT_TEST_*` 활성화, GCC 11·Clang 버전별 `-Wno-error=` 목록, PCH 관련 Clang 플래그(develop에는 precompiled header가 없음).

### build.sh 자체의 안내 오류

`build.sh -h` 가 처리하지 않는 `-i`, `-a` 를 안내하고 `-b`, `-j` 기본값을 틀리게 적는 문제는 [CBRD-28411](https://jira.cubrid.org/browse/CBRD-28411)에서 다룬다. 이 이슈의 범위가 아니다. 다만 같은 감사에서 `-x`(usage는 "Enable CCI_XA")는 `support_xa` 가 이미 `true` 라 효과가 없고, `-z` 설명의 `owfs` 는 처리 분기가 없다는 점도 확인했다. CBRD-28411에 합칠지 triage에서 판단한다.

### 관련 이슈

| 이슈 | 관계 |
|---|---|
| [CBRD-25451](https://jira.cubrid.org/browse/CBRD-25451) Support CMake Presets (Closed) | preset 도입 이슈. 이후 `build.sh` 변경이 preset에 반영되지 않은 것이 이번 문제 |
| [CBRD-28411](https://jira.cubrid.org/browse/CBRD-28411) build.sh 도움말과 실제 옵션 불일치 (Open) | 같은 `build.sh` 를 다루지만 대상이 usage 텍스트와 `pl_unittest`. 이번 이슈는 preset과의 설정 정합 |
| [CBRD-25784](https://jira.cubrid.org/browse/CBRD-25784) Clang 컴파일러로 큐브리드 빌드 지원 (Closed) | `build.sh -C clang` 도입. preset 쪽 Clang 지원은 이번 범위 |
| [CBRD-26862](https://jira.cubrid.org/browse/CBRD-26862) DBLink Coordinator Recovery Code Refine | `build.sh` 가 `SUPPORT_XA` 를 기본으로 켠 변경(`88be3e3a17`) |

## Acceptance Criteria

- 같은 빌드 타입에서 `cmake --preset <이름>` 으로 구성한 `CMakeCache.txt` 의 `SUPPORT_XA` 가 `build.sh` 와 같고, 컴파일 명령에 `-DCCI_XA` 가 들어 있다.
- 설치 경로와 빌드 디렉터리 규칙은 `build.sh` 와 맞추거나, 다른 이유를 `CMakePresets.json` 또는 빌드 문서에 적는다.
- (b) 후보마다 채택이나 제외를 결정하고 이유를 남긴다. 채택한 preset은 develop에서 구성과 빌드가 성공한다.
- `CMakePresets.json` 에 `default` preset이 없는 기존 브랜치나 개인 `CMakeUserPresets.json` 이 깨지지 않도록 기존 preset 이름과 `default` 를 유지한다.

## 분류 제안

- JIRA 유형: Improve Function/Performance (기존 preset은 동작하지만 정식 빌드와 같은 결과를 내지 못함). 범위를 (a)로 좁히면 Correct Error도 가능하다.
- 문제 범주: Build / CI / developer tooling, Documentation / specification consistency
- Affects Version/s: guava (develop `9a66933413` 기준. 이전 릴리스 브랜치는 확인하지 않음)

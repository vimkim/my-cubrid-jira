# [CI] gha-ci build 단계에서 unit_tests 를 함께 컴파일해 단위 시험 코드가 엔진 변경에 맞춰 빌드 가능한 상태를 유지한다

**한 줄 요약**: CBRD-27761(PR #8251)의 함수 시그니처 변경 뒤 OOS 단위 시험이 컴파일되지 않는 상태가 develop 에 일주일째 남아 있다(CBRD-28605). 공식 CI가 `unit_tests/` 를 한 번도 컴파일하지 않기 때문이다. 이 이슈는 gha-ci build 단계에서 단위 시험을 실행하지는 않더라도 컴파일은 하도록 하는 방안을 검토한다.

## Issue Triage

**이슈 수행 목적**: 엔진 PR이 `unit_tests/` 의 컴파일을 깨뜨리면 그 PR의 gha-ci 에서 바로 드러나야 한다. 그래서 develop 의 단위 시험 코드가 항상 빌드 가능한 상태로 유지되어야 한다. 단위 시험 실행(ctest)은 이 이슈의 범위가 아니다.

**이슈 수행 이유**: 단위 시험은 CMake 옵션 `UNIT_TESTS` 또는 `UNIT_TEST_<MODULE>` 을 켤 때만 빌드되고 기본값은 모두 `OFF` 다. gha-ci 의 build job 은 `build.sh` 를 이 옵션 없이 호출한다. 따라서 엔진 함수 시그니처가 바뀌어 단위 시험이 컴파일되지 않아도 CI는 통과한다. 이 문제는 누군가 로컬에서 단위 시험을 켜고 빌드할 때에야 발견된다. 실제로 CBRD-27761(PR #8251, 2026-12-02 머지)이 `heap_alloc_new_pages` 에 인자를 추가한 뒤 OOS 단위 시험 2개 파일이 컴파일되지 않았다. 이 문제는 CBRD-28605 로 따로 등록되었고 수정 PR #8895 가 아직 열려 있다. 로컬 측정에서 단위 시험 전체를 함께 빌드하면 컴파일 CPU 시간이 엔진 대비 약 15% 늘었다. CI 이미지에서의 시간은 아직 재지 않았다.

**영향**: 단위 시험으로 변경을 검증하려는 개발자가 먼저 남의 변경으로 깨진 시험 코드를 고쳐야 한다. 시험 대상과 무관한 빌드 실패를 조사하는 시간이 들고, 깨진 시험은 그동안 회귀를 잡지 못한다. 컴파일 실패를 고치지 못하고 시험을 아예 빌드에서 빼 둔 사례도 있다(`loaddb`, `memory_monitor`). 이 문제 자체는 엔진 바이너리와 기존 CI 시험 결과에 영향을 주지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 현재 CI가 엔진을 빌드하는 방식

`CUBRID/cubrid` 의 `.github/workflows/gha-ci.yml` build job 은 `cubridci/cubridci:develop` 컨테이너에서 두 가지 모드로 엔진을 빌드한다. 컨테이너 이미지는 `CUBRID/cubridci` 저장소의 `docker/ci/Dockerfile` 로 만든다.

| matrix | `BUILD_ARGS` | 실제 호출 |
|---|---|---|
| `release` | (없음) | `/entrypoint.sh build` |
| `debug` | `-m optdebug` | `/entrypoint.sh build -m optdebug` |

`/entrypoint.sh build` 는 `CUBRID/cubridci` 의 `docker/ci/docker-entrypoint.sh` 에 있는 `run_build` 다. 이 함수는 `./build.sh -p $CUBRID <BUILD_ARGS> clean build` 를 실행한다. build job 의 제한 시간은 30분이고, 결과물은 SHA와 모드별로 게시되어 이후 shell/SQL/medium 시험 job 이 재사용한다.

`build.sh` 는 `-c "<CMake 옵션>"` 으로 CMake 옵션을 추가로 받는다. `build.sh` 의 주석도 단위 시험을 켜는 방법으로 `-DUNIT_TESTS=ON` 을 안내한다. 그러나 gha-ci 는 이 옵션을 넘기지 않는다. 루트 `CMakeLists.txt` 는 `option(UNIT_TESTS "Unit tests" OFF)` 로 선언하고 `UNIT_TESTS` 나 `UNIT_TEST_*` 가 하나라도 켜져야 `unit_tests/` 를 `add_subdirectory` 한다. 따라서 공식 CI의 어떤 빌드도 `unit_tests/` 를 컴파일하지 않는다.

개발자가 쓰는 `CMakePresets.json` 의 `debug`, `optdebug` 프리셋에도 단위 시험 옵션이 없다. 다만 CI는 이 프리셋이 아니라 `build.sh` 를 쓰므로, 프리셋 기본값만 바꿔서는 CI에서 컴파일 오류를 잡을 수 없다.

### 실제로 발생한 사례

develop `b4531167d4` 를 `-DUNIT_TEST_OOS=ON` 을 포함해 debug 로 빌드하면 다음 오류로 실패한다.

```text
unit_tests/oos/test_oos_vacuum_server.cpp:1243:35: error: too few arguments to function 'int heap_alloc_new_pages(THREAD_ENTRY*, HFID*, int, VPID*, PGBUF_WATCHER*, cubstorage::bestspace*)'
unit_tests/oos/test_oos_real_vacuum_server.cpp:1048:35: error: too few arguments to function ...
unit_tests/oos/test_oos_real_vacuum_server.cpp:1096:54: error: too few arguments to function ...
unit_tests/oos/test_oos_real_vacuum_server.cpp:1431:39: error: too few arguments to function ...
```

CBRD-27761(PR #8251, `f4c1a82107`)이 엔진 쪽 호출부만 고치고 `UNIT_TEST_OOS` 를 켤 때만 빌드되는 시험 파일은 고치지 않았다. 그 PR의 gha-ci 는 단위 시험을 컴파일하지 않으므로 통과했다. 이 사례 자체의 수정은 CBRD-28605(PR #8895)에서 다룬다.

### 단위 시험 전체를 켠 빌드의 현재 상태와 비용

develop `b4531167d4` 를 `build.sh -m optdebug` 와 같은 CMake 설정(`-DCMAKE_BUILD_TYPE=OptDebug -DWITH_CCI=true -DSUPPORT_XA=true`)에 `-DUNIT_TESTS=ON` 을 더해 처음부터 빌드했다. 실행 환경은 Rocky Linux 9.6(glibc 2.34), GCC 11.5, Ninja `-j 32`, ccache 미사용이다. 이 환경은 CI 이미지와 다르므로 아래 수치는 규모를 가늠하는 참고값이다.

```bash
cmake -S <source> -B <build> -G Ninja -DCMAKE_BUILD_TYPE=OptDebug -DWITH_CCI=true -DSUPPORT_XA=true -DUNIT_TESTS=ON
ninja -C <build> -k 0 -j 32
```

| 항목 | 결과 |
|---|---|
| 전체 빌드 경과 시간 | 180초 (configure 8초 별도) |
| 컴파일·링크 CPU 시간 (`.ninja_log` 합계) | 엔진 3,904 CPU초, 단위 시험 566 CPU초. 단위 시험이 엔진 대비 약 14.5% 를 더한다. 컴파일에 실패한 7개 대상의 링크 시간은 빠져 있다. |
| 컴파일 실패 | 7개 오브젝트 |
| 설치 결과물 | 단위 시험 실행 파일은 build 디렉터리에만 생기고 설치(`install`) 대상이 아니다. |

컴파일 실패 7개는 원인이 두 가지다.

| 원인 | 실패한 대상 | CI 이미지에서도 생기는가 |
|---|---|---|
| `heap_alloc_new_pages` 인자 수 불일치 (CBRD-28605) | `test_oos_vacuum_server`, `test_oos_real_vacuum_server` | 생긴다. 소스 불일치이기 때문이다. |
| 단위 시험이 받아 쓰는 Catch2 v2.11.3 이 glibc 2.34 이상에서 컴파일되지 않음. glibc 2.34 부터 `MINSIGSTKSZ` 가 상수가 아니어서 `catch.hpp` 의 `static constexpr ... sigStackSize` 선언이 실패한다. | `btree_sort_merge`, `log_recovery`, `radix_sort`, `scope_exit`, `worker_pool_elastic` 의 Catch2 main 파일 | CI 이미지는 CentOS 6.10 + devtoolset-8(GCC 8, glibc 2.12)이므로 생기지 않을 것으로 보인다. 확인하지는 않았다. 다만 glibc 2.34 이상인 개발 환경(Rocky/RHEL 9 등)에서는 이 5개 모듈을 켜면 지금도 빌드가 실패한다. |

두 번째 원인은 CI 이미지에서는 드러나지 않으므로, CI에 컴파일 검사를 추가해도 개발자 환경의 이 실패는 잡히지 않는다. 처리 방법(Catch2 버전 올리기 등)은 이 이슈와 함께 다룰지 ANALYSIS 에서 정한다.

`unit_tests/CMakeLists.txt` 에서는 `loaddb` 와 `memory_monitor` 단위 시험이 `TODO compilation fails` 주석과 함께 빌드에서 빠져 있다. 컴파일 실패가 늦게 발견되면 고치는 대신 시험을 빼게 되는 경우가 생긴다는 점을 보여 준다. 이 둘을 되살리는 일은 이 이슈의 범위가 아니다.

### 관련 이슈와 경계

- CBRD-26665, CBRD-26835: OOS 기능 브랜치에서는 CBRD-26665(PR #6978)가 `UNIT_TEST_OOS` 를 기본 `ON` 으로 두고, `build.sh` 가 빌드 뒤 ctest 를 자동 실행하게 했다. 이 변경은 develop 병합 준비 과정에서 기능 브랜치 전용 코드로 분류되어 CBRD-26835(`2dc3dddbd6`)에서 제거되었다. 그래서 develop 에는 단위 시험을 빌드하는 CI 경로가 없다. 그때 제거된 것은 시험 실행까지 포함한 구성이었다. 컴파일만 하는 구성은 develop 에서 검토된 적이 없다.
- CBRD-28789(Open): `build.sh` 가 `CMakePresets.json` 으로 구성하도록 바꾸는 이슈다. 이것이 반영되면 프리셋 기본값이 CI 빌드에도 적용되므로, 아래 후보 C의 의미가 달라진다.
- CBRD-28388(Resolved, PR #8905): 켜진 단위 시험이 모두 ctest 에 등록되어 실행되도록 정비했다. 이 이슈는 그 위에서 "CI가 단위 시험을 최소한 컴파일한다"는 단계를 다룬다. CI에서 ctest 를 실행하는 것은 범위 밖이며, 필요하면 별도 이슈로 다룬다.
- CBRD-28605(PR #8895): 위 OOS 컴파일 오류 자체의 수정. 이 이슈는 같은 종류의 오류가 다시 develop 에 들어오지 않게 하는 CI 측 조치를 다룬다. gha-ci 에서 단위 시험을 켜려면 그 시점의 develop 에서 단위 시험 전체가 컴파일되어야 하므로, CBRD-28605 가 먼저 머지되어야 한다.

## Options for Analysis

아래는 ANALYSIS 에서 비교할 후보다. 어느 것도 확정된 방안이 아니다.

| 후보 방안 | 기대 효과와 장점 | 한계·단점과 실패 조건 | 비용·위험·호환성 | 근거와 ANALYSIS 확인 사항 |
|---|---|---|---|---|
| A. gha-ci `debug` matrix 의 `BUILD_ARGS` 에 `-c "-DUNIT_TESTS=ON"` 추가 | 변경이 `gha-ci.yml` 한 줄이다. 모든 엔진 PR에서 단위 시험 컴파일 오류가 드러난다. | 게시되는 debug 빌드 결과물이 달라진다. 단위 시험을 켜면 엔진 소스에도 `CUBRID_UNIT_TEST_ENABLED` 가 정의되어, shell/SQL/medium 시험이 쓰는 엔진에 시험용 고장 주입 코드가 들어간다. 또 단위 시험 컴파일 실패가 debug 빌드 전체를 실패시켜 그 PR의 debug 시험이 모두 막힌다. | build 시간 증가가 30분 제한 안에 드는지, 고장 주입 코드가 시험 결과나 성능에 영향을 주는지 확인한다. 엔진 소스 전체의 컴파일 정의가 바뀌므로 기존 ccache 항목은 처음에 적중하지 않는다. | 루트 `CMakeLists.txt` 는 단위 시험이 하나라도 켜지면 전역으로 `add_compile_definitions(CUBRID_UNIT_TEST_ENABLED)` 한다. 이 정의는 `heap_file.c`, `heap_oos.hpp`, `locator_sr.h` 에서 heap insert 경로의 일회성 실패 주입(atomic 플래그 검사) 등을 켠다. |
| B. 단위 시험만 컴파일하는 별도 job 또는 step 추가 | 시험 job 이 쓰는 게시 결과물은 바뀌지 않는다. 단위 시험 실패를 엔진 빌드 실패와 구분해 보여 줄 수 있다. | 엔진을 한 번 더 빌드하거나 기존 build 디렉터리를 재사용하는 방법을 설계해야 한다. 필수 체크로 둘지 정해야 한다. | 러너 자원과 빌드 시간이 추가된다. ccache 를 공유하면 줄어든다. | 기존 build 디렉터리에서 재구성(`cmake -DUNIT_TESTS=ON`)만 하면 엔진 재컴파일이 얼마나 생기는지 확인한다. |
| C. `CMakePresets.json` 의 `debug` 또는 `optdebug` 프리셋에 `UNIT_TESTS=ON` 기본값 추가 | 프리셋으로 빌드하는 개발자는 로컬에서 바로 컴파일 오류를 본다. | 지금은 CI가 프리셋이 아니라 `build.sh` 를 쓰므로 CI에서는 잡히지 않는다. 로컬 빌드가 느려진다. | 개발자 빌드 시간 증가. CBRD-28789 가 반영되면 A와 같은 결과물 변경 문제가 함께 생긴다. | 지금은 A나 B와 함께 쓰는 보조 수단이다. CBRD-28789 의 진행 상황에 따라 다시 평가한다. |

A는 가장 작은 변경이지만, 시험 대상 엔진에 시험용 코드를 넣고 단위 시험 컴파일 실패를 모든 debug 시험의 실패로 키운다. B는 결과물을 그대로 두지만 job 설계와 자원이 더 든다. 두 방안 모두 빌드 시간 증가와 다음의 네트워크 의존성을 확인해야 한다.

- `cubridci` 이미지는 엔진 빌드 중 CMake가 3rdparty 소스를 내려받지 않도록 미리 받아 둔다(`docker/ci/Dockerfile`, `3rdparty.list`). 그런데 단위 시험은 빌드 중 GitHub 에서 Catch2 를 `git clone` 하고(`unit_tests/CMakeLists.txt`), googletest zip 을 내려받는다(`unit_tests/oos`, `unit_tests/system_catalog` 의 `FetchContent_Declare`). CI build 러너가 외부 네트워크에 접근할 수 있는지, 이 의존성도 이미지에 미리 받아 둬야 하는지 확인해야 한다.
- CI 이미지의 컴파일러는 GCC 8 이다. 위 측정은 GCC 11.5 로 했으므로, 단위 시험 코드가 GCC 8 에서 컴파일되는지는 확인하지 않았다. 처음 켤 때 GCC 8 에서만 생기는 컴파일 오류를 정리해야 할 수 있다.

## Acceptance Criteria

- develop 대상 엔진 PR의 gha-ci 에서 `unit_tests/` 의 켜진 단위 시험이 모두 컴파일된다.
- 엔진 변경이 단위 시험 컴파일을 깨뜨리면 그 PR의 gha-ci 체크가 실패하고, 로그에서 실패한 시험 파일을 알 수 있다.
- 추가된 빌드 시간과 자원이 측정되어 있고, build job 제한 시간 안에 든다.
- shell/SQL/medium 시험이 쓰는 빌드 결과물의 구성이 바뀌는지, 바뀐다면 그 영향이 검토되어 있다.

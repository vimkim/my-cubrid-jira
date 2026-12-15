# [BUILD] 최신 리눅스 툴체인(GCC 16, Clang 22, glibc 2.43) 호환성을 위해 3rdparty·Catch2·CMake 및 레거시 경고를 정비한다

**한 줄 요약**: CBRD-28818 전수조사에서 확인된 최신 리눅스 배포판(Fedora 44: GCC 16.2, Clang 22.1, glibc 2.43)의 빌드 호환성 문제(`3rdparty` `libedit` C23 및 컴파일러 전달, Catch2 v2.11.3 `MINSIGSTKSZ`, `std::wstring_convert` deprecated, `CMakeLists.txt` Clang 설정 누락, 레거시 기계적 경고)를 일괄 정비한다(기존 CBRD-25839의 `libtbb` `-Werror=stringop-overflow=` 제외).

## Issue Triage

**이슈 수행 목적**: 최신 GCC(14~16), 최신 Clang(22+), 최신 glibc(2.34+)가 기본인 개발 환경에서도 별도의 `-Wno-error=...` 우회 플래그나 수동 빌드 개입 없이 CUBRID 엔진과 `UNIT_TESTS=ON` 빌드가 Release(`-Werror`) 모드로 완료되게 한다.

**이슈 수행 이유**: 공식 CI는 CentOS 6.10 / Rocky 8 기반 GCC 8.3.1을 사용하지만, 개발자 로컬 환경은 이미 GCC 11~16, Clang 19~22, glibc 2.34+로 이동했다. develop(`0290589d4d`)을 Fedora 44에서 전수조사한 결과, 실제 결함 외에 서드파티 CMake 설정·표준 라이브러리 변경·신규 기계적 경고 때문에 엔진과 단위 테스트 빌드가 전면 차단되고 있다.

**영향**:
- `3rdparty/CMakeLists.txt`:
  - `libtbb` (`oneTBB v2021.11.0`): GCC 13+ `-Werror=stringop-overflow=` 실패는 이미 CBRD-25839에서 추적 중이며, 이에 더해 `CMAKE_C_COMPILER`/`CMAKE_CXX_COMPILER`가 전달되지 않아 Clang 빌드에서도 시스템 `g++`를 호출한다.
  - `libedit`: GCC 16 기본 C 표준이 C23(`-std=gnu23`)으로 올라가면서 `examples/fileman.c`의 K&R 미프로토타입 함수 선언이 실패한다(`-std=gnu17` 및 `CC` 전달 필요; 예제 빌드 제외는 CBRD-28850에서도 함께 검토 중).
- `unit_tests/CMakeLists.txt` (`Catch2 v2.11.3`): glibc 2.34 이상(Fedora 44는 glibc 2.43)에서 `MINSIGSTKSZ`가 상수가 아니어서 `catch.hpp` 컴파일이 실패해 5개 단위 테스트 타깃이 빌드되지 않는다.
- `src/base/locale_helper.cpp:231, 275`: `std::wstring_convert`가 libstdc++에서 deprecated 경고를 내어 GCC 16과 Clang 22 모두에서 `-Werror=deprecated-declarations`로 실패한다.
- `CMakeLists.txt:261`: `elseif (CMAKE_CXX_COMPILER_ID STREQUAL "Clang")` 블록이 비어 있어 `-std=c++17`, `-fPIE`, `-fno-omit-frame-pointer` 등이 누락되고 `build.sh`가 경고 플래그를 외부 주입하는 구조다. (한편 `cubrid-cci` 서브모듈 `979c91f`는 Clang 22 `-Werror`를 경고 없이 통과했다.)
- 레거시/테스트 소규모 경고 및 기계적 경고:
  - `unit_tests/packing/test_packing.hpp:67,68,70` (Clang `-Winconsistent-missing-override` 3건)
  - `unit_tests/lockfree/test_adversarial_functional.cpp:485` (Clang 배열 크기 상한 오류 `1 << 62`, `lockfree_freelist.hpp:498` 연쇄 오류 포함)
  - `src/query/numeric_opfunc.c:7153` (`static_assert (SRC != SRC, ...)` GCC 16 `-Wtautological-compare`)
  - GCC 16 false-positive `-Wmaybe-uninitialized` (`query_graph.c:5605`, `execute_statement.c:16986`, `numeric_opfunc.c:1969`), `test_oos_reference_errors.cpp:121,127` (`-Wmismatched-new-delete`), `thread_manager.cpp:94` (`-Walloc-size-larger-than=`)
  - 기계적 대량 경고: `-Wcalloc-transposed-args` (4파일 7곳), `-Wstringop-truncation` (9파일 9곳), `-Wformat-truncation=` (3파일 4곳)

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 분류별 세부 내역 (develop `0290589d4d` 기준)

1. **외부 의존성 및 CMake 빌드 인프라**
   - `3rdparty/CMakeLists.txt`: `libedit` `CFLAGS`에 `-std=gnu17` 지정 및 `ExternalProject` 컴파일러 변수(`CMAKE_C_COMPILER`/`CMAKE_CXX_COMPILER`) 전달 검토(`libtbb` `-DTBB_STRICT=OFF`는 CBRD-25839, `libedit` 예제 제거는 CBRD-28850과 연계).
   - `unit_tests/CMakeLists.txt:65`: Catch2 `v2.11.3` 업그레이드(v2.13.x 등 `MINSIGSTKSZ` 수정 버전) 또는 `CATCH_CONFIG_NO_POSIX_SIGNALS` 적용 검토.
   - `CMakeLists.txt:261`: Clang 툴체인 플래그 블록 정비(`build.sh`의 Clang 플래그와 역할 분리 포함).
   - `CMakeLists.txt:822`: `vm/jdk8` 사전 링크가 없을 때 `FindJNI(AWT)`가 configure 단계에서 실패하는 순서 문제 참고.
2. **`std::wstring_convert` 대체 (`src/base/locale_helper.cpp:231, 275`)**
   - GCC 16 및 Clang 22 공통 `-Werror=deprecated-declarations` 대상.
3. **단위 테스트 및 소규모 컴파일러 대응**
   - `unit_tests/packing/test_packing.hpp:67, 68, 70`: `override` 지정.
   - `unit_tests/lockfree/test_adversarial_functional.cpp:485`: OOM 테스트용 배열 크기(`1 << 62`) 조정.
   - `unit_tests/oos/test_oos_reference_errors.cpp:121, 127`: 전역 `operator delete` 오버라이드의 `free_and_init` 인라인 추적 대응.
   - `src/query/numeric_opfunc.c:7153`, `1969`, `src/optimizer/query_graph.c:5605`, `src/query/execute_statement.c:16986`, `src/thread/thread_manager.cpp:94`.
4. **기계적 레거시 경고 정리**
   - `-Wcalloc-transposed-args` (7곳): `src/broker/broker_monitor.c`(4곳: `1199, 1795, 1887, 2437`), `src/executables/unload_object_file.c:164`, `src/executables/util_service.c:3044`, `src/parser/parse_tree.c:985`
   - `-Wstringop-truncation` (9곳): `src/base/porting.h:329`, `src/broker/broker_util.h:55`, `src/executables/master_heartbeat.c:2191`, `src/executables/util_service.c:3045`, `src/object/object_representation.c:6287`, `src/storage/disk_manager.c:6942`, `src/storage/file_io.c:5613`, `src/storage/file_io_backup.c:2236`, `src/transaction/log_page_buffer.c:7393`
   - `-Wformat-truncation=` (4곳): `src/broker/cas_log.c:302`, `src/executables/master_heartbeat.c:4376, 4388`, `src/object/authenticate_password.cpp:227`

### 제약 및 확인 사항

- 모든 수정과 CMake/Catch2 변경은 공식 CI 환경인 **GCC 8.3.1**에서 회귀 없이 빌드·통과해야 한다.
- 실제 버그/UB 성격의 9건(`error_context.cpp`, `heap_file.c`, `databases_file.c`, `test_extensible_array.cpp`, `dbtype_function`, `xasl_cache.c`, `broker_admin_pub.c`, `transform.c`, `csql_lexer.l`)은 별도 결함 수정 이슈로 분리해 선행 처리한다.

### Acceptance Criteria

- Fedora 44(GCC 16.2.1, Clang 22.1.8, glibc 2.43)에서 별도의 경고 억제 플래그 없이 `RelWithDebInfo`(`-Werror`) + `UNIT_TESTS=ON` 전체 빌드가 완료된다.
- 공식 CI의 GCC 8.3.1 release/optdebug 빌드에서도 회귀 없이 통과한다.

## Related Issues

- CBRD-25839: GCC 13 이상에서 번들 oneTBB 정적 빌드 `-Werror=stringop-overflow` 실패 (`libtbb` 자체 수정 담당)
- CBRD-28850: 3rdparty 불필요한 빌드 작업(`libedit` 예제 등) 축소 및 장벽 제거
- CBRD-28818: `or_pack_hfid` 및 OOS 단위 테스트 Release 빌드 실패 수정
- CBRD-28798: gha-ci build 단계에서 `unit_tests` 컴파일 유지 검토 (Catch2 `MINSIGSTKSZ` 문제 선행 보고)
- CBRD-28317: `re2.h` 경고 억제 해제 및 Clang 최적화 빌드 오류 수정
- CBRD-26726: Clang 빌드가 드러낸 결함 수정

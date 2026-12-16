# [Build] 불필요한 경고 억제·strict_warnings 헤더 제거 및 최신 GCC/Clang 빌드 정비

**한 줄 요약**: 상위 [CBRD-28961](https://jira.cubrid.org/browse/CBRD-28961) 의 1단계로, 현재 0건 경고를 가리는 불필요한 `-Wno-*` 플래그와 미사용 `strict_warnings_{on,off}.hpp` 를 제거하고 최신 GCC 16 / Clang 22·23 및 `build.sh` Clang 빌드의 고신호 경고를 정리하는 Sub-task다.

## Issue Triage

**이슈 수행 목적**: CMake·`build.sh`·`3rdparty`·CI 검사에서 불필요한 경고 억제와 사문화된 헤더를 제거하고, RHEL 9 (GCC 11.5 / Clang 23.1) 및 Fedora 44 (GCC 16.2.1 / Clang 22.1.8)에서 `-Werror` 빌드가 고신호 경고 없이 통과할 기반을 마련한다.

**이슈 수행 이유**: `CMakeLists.txt` 의 `-Wno-cast-qual`·`-Wno-unused-result`, 4개 CMake 파일의 `-Wno-unknown-pragmas`, `build.sh` 의 Clang 전용 억제 4종(`-Wno-int-conversion`, `-Wno-implicit-function-declaration`, `-Wno-c++11-narrowing`, `-Wno-non-pod-varargs`)은 엔진 코드 정리 후 더 이상 억제가 불필요하지만 그대로 남아 있다. 또한 `strict_warnings_{on,off}.hpp` 는 포함처가 0건이고, `3rdparty` (`libedit`, `libtbb`) 및 일부 엔진 파일은 GCC 16 / Clang 22·23 에서 신규 고신호 경고를 낸다.

**영향**: 불필요한 억제를 걷어 내어 포맷 문자열, 버퍼 잘림, atomic 정렬, dangling pointer, enum-int 불일치 같은 고신호 경고를 `-Werror` 로 즉시 검출할 수 있으며, 최신 Linux 배포판 컴파일러 호환성을 확보한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 기존 연관 이슈(`CBRD-25839`, `CBRD-28818`)와의 분리·연계 방식 및 최종 변경 범위를 확정한다. (PoC 브랜치에서 0-경고 억제 제거, `SYSTEM` include 전환, `3rdparty` GCC 16 해제, 고신호 경고 정리를 사전 검증했다.)

---

## Description

상위 [CBRD-28961](https://jira.cubrid.org/browse/CBRD-28961) 의 Wave 1 범위에 해당하는 기반 정비 작업이다.

### 작업 범위

1. **0-경고 억제 플래그 및 RapidJSON `SYSTEM` include 정리**
   - `CMakeLists.txt`: C/CXX 플래그에서 `-Wno-cast-qual`, `-Wno-unused-result` 제거.
   - `build.sh`: `-C clang` 경로의 `-Wno-int-conversion`, `-Wno-implicit-function-declaration`, `-Wno-c++11-narrowing`, `-Wno-non-pod-varargs` 제거.
   - `cs/CMakeLists.txt`, `sa/CMakeLists.txt`, `cubrid/CMakeLists.txt`, `unit_tests/json_builder/CMakeLists.txt`: 서드파티 include 경로(`${EP_INCLUDES}`)를 `SYSTEM PRIVATE` 로 지정해 `-DGCC` 와 RapidJSON `#pragma GCC diagnostic` 충돌을 해소하고 파일별 `-Wno-unknown-pragmas` 억제 16줄 제거.
2. **최신 GCC (`16.x`) `3rdparty/CMakeLists.txt` 빌드 차단 해소**
   - `libedit`: GCC 15/16 기본 C23 모드에서 K&R 프로토타입 충돌 방지를 위해 `-std=gnu17` 적용.
   - `libtbb`: 기존 `CBRD-25839` 와 연계해 `-DTBB_STRICT=OFF` 적용 여부 검토 및 반영.
3. **고신호 및 최신 GCC 16 / Clang 22·23 경고 해소**
   - `-Wmaybe-uninitialized`, `-Wstringop-truncation`, `-Wformat-truncation=`, `-Wformat-overflow=`, `-Watomic-alignment` (`src/query/xasl_cache.c`), GCC 16 신규 `-Wdangling-pointer=`, `-Walloc-size-larger-than=`, `-Wenum-int-mismatch`, `-Wtautological-compare`, `-Wcalloc-transposed-args`, `-Wdeprecated-declarations`, `-Woverloaded-virtual` 해소.
   - 단, `src/communication/network_interface_cl.c` (`or_pack_hfid` `-Wmaybe-uninitialized`) 및 `unit_tests/oos` `-Wsign-compare` 는 기존 `CBRD-28818` 과의 역할을 조율한다.
4. **미사용 `strict_warnings_{on,off}.hpp` 및 예외 정리**
   - `src/debugging/strict_warnings_on.hpp`, `src/debugging/strict_warnings_off.hpp` 삭제.
   - `.github/workflows/check.yml`, `src/AGENTS.md` 의 `strict_warnings` 관련 예외 제거.

### Acceptance Criteria

- `CMakeLists.txt`, `cs/CMakeLists.txt`, `sa/CMakeLists.txt`, `cubrid/CMakeLists.txt`, `unit_tests/json_builder/CMakeLists.txt`, `build.sh` 에서 대상 억제 플래그가 제거된다.
- `src/debugging/strict_warnings_{on,off}.hpp` 와 CI/문서 예외가 제거된다.
- GCC 11.5, Clang 22.1/23.1, GCC 16.2 (`Release` `-Werror` 포함)에서 `build.sh -C clang` 포함 빌드가 에러·경고 없이 완료되고 `gha-ci` 가 통과한다.

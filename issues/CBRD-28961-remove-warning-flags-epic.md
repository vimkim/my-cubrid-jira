# [Epic] CUBRID remove warning flags

**한 줄 요약**: CMake와 `build.sh`에 누적된 전역·파일 단위 컴파일러 경고 억제 플래그(`-Wno-*`)를 제거하고 드러난 잠재 결함과 최신 GCC/Clang 빌드 호환성 이슈를 단계적으로 해소하는 상위 관리 이슈다.

## Issue Triage

**이슈 수행 목적**: CUBRID의 Linux 빌드 설정(`CMakeLists.txt`, `cs/CMakeLists.txt`, `sa/CMakeLists.txt`, `cubrid/CMakeLists.txt`, `unit_tests/json_builder/CMakeLists.txt`, `build.sh`, `3rdparty/CMakeLists.txt`)에서 불필요한 `-Wno-*` 억제를 제거하고, 기존 GCC 11.5 및 최신 GCC 16.2 / Clang 22.1·23.1 환경까지 `-Werror` 기반으로 경고 없이 빌드되도록 정리한다.

**이슈 수행 이유**: Release 빌드에만 `-Werror`가 켜져 있고(CBRD-26160) 다수의 경고가 `-Wno-unused`, `-Wno-unused-result`, `-Wno-cast-qual`, `-Wno-unknown-pragmas`, `build.sh` Clang 억제 플래그 등으로 가려져 있어, 실제 잠재 결함(dangling pointer, atomic 정렬, 포맷/문자열 버퍼 잘림, 미초기화 읽기, enum-int 불일치 등)과 최신 툴체인 빌드 실패가 조기에 드러나지 않는다.

**영향**: 개발자 및 CI 환경에서 실제 버그성 경고가 빌드 로그에서 누락되며, 최신 Linux 배포판(Fedora 44 GCC 16.2.1 / Clang 22.1.8 등)에서는 `3rdparty` 빌드 실패 및 다수의 신규 경고가 발생한다. 불필요한 억제 제거와 잠재 결함 수정을 통해 빌드 품질과 크로스 컴파일러 호환성을 높일 수 있다.

**이슈 수행 방안**: 먼저 단일 PoC 브랜치에서 Wave 1~4 전체 범위의 경고를 제거하고 CUBRID CI 통과를 검증한 뒤, 연관된 플래그·모듈 단위로 Sub-task를 분할하여 순차 반영한다. (단, 전체 엔진 경고의 약 70%를 차지하며 `strict_warnings_on.hpp`에서도 의도적으로 제외된 `-Wunused-parameter`는 1차 범위에서 제외한다.)

---

## AI-Generated Context

## Description

### 배경 및 기존 이력

- `CBRD-25966`: 전역 `-Werror` 도입 전 파일 단위 경고 검사를 위해 `src/debugging/strict_warnings_on.hpp` 및 `strict_warnings_off.hpp`를 추가하였다.
- `CBRD-26160`: `Release` / `RelWithDebInfo` 빌드에 `-Werror`를 적용하였다.
- `CBRD-27004`: `-Wformat-security` 정비 과정에서 `-Wno-unused-result`가 함께 추가되었다.
- `CBRD-26726`: `build.sh`의 Clang `-w` 억제를 제거하고 실결함을 수정했으나, `build.sh`에 `-Wno-int-conversion`, `-Wno-implicit-function-declaration`, `-Wno-c++11-narrowing`, `-Wno-non-pod-varargs` 4종이 남았다.
- `CBRD-28317`: `re2.h`의 진단 억제 누출 및 Clang 최적화 빌드 경고 3건을 정리하였다.
- 관련 진행 중 이슈:
  - `CBRD-28952` (`[EPIC] CUBRID Static Analysis`): `src/` 대상 정적 분석 도구 서베이 및 결함 트리아지를 담당하는 별도 Epic (본 이슈와 상호 보완 관계).
  - `CBRD-25839` (Open): GCC 13 이상에서 번들 oneTBB 정적 빌드가 `-Werror=stringop-overflow`로 실패하는 기존 이슈 (`libtbb` `-DTBB_STRICT=OFF` 관련).
  - `CBRD-28818` (Confirmed): `or_pack_hfid` 호출부(`network_interface_cl.c`)의 `-Wmaybe-uninitialized` 및 OOS 단위 테스트 `-Wsign-compare` 경고를 다루는 기존 이슈.

### 사전 계측 결과 (`origin/develop` `b6b1a0b827` 기준)

격리 환경에서 `CMakeLists.txt`와 `build.sh`의 억제 플래그(`-Wno-unused`, `-Wno-unused-result`, `-Wno-unused-parameter`, `-Wno-cast-qual`, `-Wno-unknown-pragmas`, `build.sh` Clang 4종)를 임시 해제하고 계측한 엔진 고유 경고 위치(`(파일, 라인, 심각도, 플래그)` 기준)는 다음과 같다.

| 빌드 환경 | 엔진 고유 경고 (전체) | 엔진 고유 경고 (`-Wunused-parameter` 제외) | 영향 파일 (제외 시) |
|---|---:|---:|---:|
| RHEL 9 GCC 11.5 (Debug / RelWithDebInfo) | 3,896 / 4,223 | 1,098 / 1,325 | 194 / 216 |
| RHEL 9 Clang 23.1.5 (Debug / RelWithDebInfo) | 3,959 / 4,272 | 1,153 / 1,366 | 207 / 226 |
| Fedora 44 GCC 16.2.1 (Debug / RelWithDebInfo) | 3,936 / 4,281 | 1,138 / 1,383 | 202 / 226 |
| Fedora 44 Clang 22.1.8 (Debug / RelWithDebInfo) | 3,947 / 4,258 | 1,141 / 1,352 | 206 / 225 |

주요 계측 소견은 다음과 같다.

1. **즉시 제거 가능한 0-경고 억제 플래그**:
   - `build.sh`의 Clang 4종(`-Wno-int-conversion`, `-Wno-implicit-function-declaration`, `-Wno-c++11-narrowing`, `-Wno-non-pod-varargs`): 전 환경 0건 (단, 단위 테스트 포함 검증 필요).
   - `CMakeLists.txt`의 `-Wno-cast-qual`(미사용 dead flag) 및 `-Wno-unused-result`: 전 환경 0건.
   - `cs/CMakeLists.txt`, `sa/CMakeLists.txt`, `cubrid/CMakeLists.txt`, `unit_tests/json_builder/CMakeLists.txt`의 `-Wno-unknown-pragmas`: 엔진 소스 자체는 0건이며, 실제 원인은 `CMakeLists.txt`의 `-DGCC` 매크로가 RapidJSON 헤더(`prettywriter.h`)의 `#pragma GCC diagnostic`을 치환하는 충돌이다. 서드파티 include를 `SYSTEM` 처리하면 파일별 억제 16줄을 제거할 수 있다.
2. **잠재 결함·고신호 경고**:
   - GCC 11.5/16.2: `-Wmaybe-uninitialized`(10~13건), `-Wstringop-truncation`(7~9건), `-Wformat-truncation=`(4건), `-Wformat-overflow=`(3건).
   - Clang 22/23: `-Watomic-alignment`(2건, `src/query/xasl_cache.c`).
   - GCC 16.2 / libstdc++ 16 신규: `-Wdangling-pointer=`(1건, `src/storage/heap_file.c`), `-Walloc-size-larger-than=`(1건, `src/base/memory_cwrapper.h`), `-Wenum-int-mismatch`(1건, `src/compat/dbtype_function.i`), `-Wtautological-compare`(1건, `src/query/numeric_opfunc.c`), `-Wcalloc-transposed-args`(7건), `-Wdeprecated-declarations`(2건, `src/base/locale_helper.cpp` `std::wstring_convert`).
3. **최신 GCC 16 `3rdparty` 빌드 차단 2건 (`3rdparty/CMakeLists.txt`)**:
   - `libedit`: GCC 16 기본 `-std=gnu23`에서 `examples/fileman.c`의 K&R `()` 프로토타입 충돌 (`-std=gnu17` 지정 필요).
   - `libtbb`: oneTBB 내부 `-Werror`가 GCC 16 `atomic_base.h`의 `-Werror=stringop-overflow=`에서 실패 (`-DTBB_STRICT=OFF` 지정 필요).
4. **미사용 `strict_warnings_on/off.hpp` 정리**:
   - `src/debugging/strict_warnings_on.hpp` 및 `strict_warnings_off.hpp`는 저장소 전체에서 `#include` 사용처가 0건이므로 파일과 `.github/workflows/check.yml`, `src/AGENTS.md`의 예외 구문을 제거한다.
5. **`-Wno-unused` 세부 분해**:
   - 소규모(`-Wunused-label`, `-Wunused-value`, `-Wunused-private-field`, `-Wunused-lambda-capture`, `-Wunneeded-internal-declaration`, `-Wunused-but-set-global`, `-Wunused-const-variable`: 각 2~19건), 중규모(`-Wunused-function`: 192~225건, 생성 문법/렉서 경고 63~68건 포함), 대규모(`-Wunused-variable`: 454~560건, `-Wunused-but-set-variable`: 415~555건).

### 작업 범위 및 Sub-task 분할 계획

- **제외 범위 (1차)**: `-Wunused-parameter` (2,798~2,906건 / 278파일), 의도적 예외(`CMakeLists.txt` Clang `-Wno-vla-cxx-extension`, `lea_heap.c` `-Wno-gnu-null-pointer-arithmetic`, Bison 생성 `load_grammar`/`load_lexer` `-Wno-deprecated-copy-with-user-provided-copy`), 별도 서브모듈(`cubrid-cci`) 자체 경고, Windows `/wd*`.
- **Wave 1 — 기반 플래그 및 고신호/최신 툴체인 호환성 정리**:
  - Sub-task 1A: `build.sh` Clang 억제 4종 제거, `CMakeLists.txt` `-Wno-cast-qual`/`-Wno-unused-result` 제거, RapidJSON `SYSTEM` include 처리 및 `-Wno-unknown-pragmas` 제거, `3rdparty/CMakeLists.txt` `libedit` `-std=gnu17` 수정 (`libtbb` `-DTBB_STRICT=OFF`는 기존 `CBRD-25839`와 연계 처리).
  - Sub-task 1B: GCC 11.5/16.2 및 Clang 22/23 고신호·신규 경고 수정 (`network_interface_cl.c` `or_pack_hfid` `-Wmaybe-uninitialized`는 기존 `CBRD-28818`과 연계 처리).
  - Sub-task 1C: 미사용 `strict_warnings_on.hpp`, `strict_warnings_off.hpp` 및 `.github/workflows/check.yml`, `src/AGENTS.md` 예외 정리.
- **Wave 2 — `-Wno-unused` 소규모 세부 경고 분해·잠금**:
  - `-Wno-unused`를 세부 플래그(`-Wno-unused-variable -Wno-unused-but-set-variable -Wno-unused-function -Wno-unused-parameter`)로 교체하고 소규모 경고(`label`, `value`, `private-field`, `lambda-capture`, `unneeded-internal-declaration`, `but-set-global`, `const-variable`)를 수정·잠금.
- **Wave 3 — `-Wunused-function` 및 생성 코드 정리**:
  - `csql_grammar.y/h`, `csql_lexer.l` 생성 경고 및 엔진 `-Wunused-function` 정리 후 `-Wno-unused-function` 제거.
- **Wave 4 — `-Wunused-variable` 및 `-Wunused-but-set-variable` 모듈별 분할 정리**:
  - 모듈 그룹별(`storage`, `transaction`, `query`/`optimizer`/`parser`, `object`/`executables`/`base`, `communication`/`connection`/`broker`/기타)로 정리 후 `-Wno-unused-variable`, `-Wno-unused-but-set-variable` 제거.

### Acceptance Criteria

- Wave 1~4에 해당하는 모든 Sub-task가 `develop`에 반영되어 `CMakeLists.txt`, `cs/sa/cubrid/unit_tests/json_builder/CMakeLists.txt`, `build.sh`에서 계획된 억제 플래그가 제거되고, `strict_warnings_on.hpp`와 `strict_warnings_off.hpp`가 삭제된다.
- RHEL 9(GCC 11.5, Clang 23) 및 Fedora 44(GCC 16.2, Clang 22) 환경에서 `Debug`와 `RelWithDebInfo`(`-Werror`) 빌드가 모두 에러 및 억제 제외 경고 0건으로 완료된다.
- CUBRID GitHub Actions CI(`gha-ci` 및 `github-checks`)가 통과한다.

# [Build] -Wno-unused-variable 및 -Wno-unused-but-set-variable 억제 제거

**한 줄 요약**: 상위 [CBRD-28961](https://jira.cubrid.org/browse/CBRD-28961) 의 마지막 단계로, 엔진과 단위 테스트의 `-Wunused-variable` 및 `-Wunused-but-set-variable` 경고를 모두 해소하고 두 억제 플래그를 `CMakeLists.txt` 에서 제거하는 Sub-task다.

## Issue Triage

**이슈 수행 목적**: 엔진 전역(`storage`, `transaction`, `query`, `optimizer`, `parser`, `object`, `compat`, `sp`, `method`, `base`, `communication`, `connection`, `session`, `broker`, `executables`, `loaddb`, `thread`, `unit_tests`)의 미사용·대입 후 미사용 지역 변수를 정리해 `-Wno-unused-variable` 과 `-Wno-unused-but-set-variable` 을 제거한다.

**이슈 수행 이유**: 두 경고는 `-Wunused-parameter` 를 제외한 전체 미사용 경고의 대다수(약 870~1,100건)를 차지하며, 이 과정에서 실제 결함(반환 코드 미반환, 비교 변수 오기, 루프 인덱스 누락 등)도 함께 가리고 있다. 또한 GCC 16은 루프 내 자기 증감 카운터까지 `-Wunused-but-set-variable=` 로 추가 검출한다.

**영향**: 죽은 변수, 순수 불필요 대입, 반환값 무시, `assert`/로그 전용 변수의 빌드 조건 불일치가 모두 정리되고, 향후 대입 후 사용하지 않는 버그성 패턴을 `-Werror` 로 즉시 검출할 수 있다. (실결함 4건은 별도 Bugfix Sub-task에서 분리 수정한다.)

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 모듈 그룹별 분할 PR 전략, `assert` 전용 변수·매크로 가드·`(void)` 처리 규칙, Bison 생성 파일(`load_grammar.cpp` 의 `yynerrs_` 대상 `-Wno-unused-but-set-variable` 예외 유지 여부)을 확정한다.

---

## Description

상위 [CBRD-28961](https://jira.cubrid.org/browse/CBRD-28961) 의 Wave 4 범위에 해당하는 작업이다.

### 작업 범위

1. **처리 원칙 기준 (PoC 검증 결과)**
   - **순수 미사용/죽은 쓰기**: 선언과 불필요 대입 제거 (실제 버그 가능성이 있는 건은 Bugfix Sub-task로 분리).
   - **부수효과 호출의 미사용 반환 대입**: 호출은 유지하고 미사용 좌변을 제거한 뒤 필요 시 `(void)` 캐스트 적용 (또는 `ERROR_SET*` 매크로가 쓰이지 않는 `error` 변수만 요구할 때 직접 `er_set()` 호출 검토).
   - **`assert`/디버그 추적 전용 변수**: `assert(...)` 를 `assert_release` 로 임의 승격하지 않고 직후 `(void) var;` 처리 (`.c` 파일에는 C++ 전용 `[[maybe_unused]]` 미사용).
   - **조건부 매크로 전용 변수**: 대응하는 `#if` 조건 가드 정렬 또는 매크로 내부 `(void)` 정합성 확보.
   - **GCC 16 추가 검출 대응**: 루프 내 대입 후 미사용 카운터까지 정리.
2. **생성 파일 예외 검토**
   - `sa/CMakeLists.txt`, `cubrid/CMakeLists.txt`: Bison 생성 `${LOADER_GRAMMAR_OUTPUT}` (`load_grammar.cpp`) 의 내부 변수 `yynerrs_` 에 한해 소스 단위 `-Wno-unused-but-set-variable` 유지.
3. **모듈별 정리 및 플래그 제거**
   - `storage`, `transaction`, `query`/`optimizer`/`parser`, `object`/`compat`/`sp`/`method`/`executables`/`loaddb`, `base`/`communication`/`connection`/`session`/`broker`/`thread`, `unit_tests/oos` 정리 후 `CMakeLists.txt` 에서 `-Wno-unused-variable` 및 `-Wno-unused-but-set-variable` 제거.

### Acceptance Criteria

- `CMakeLists.txt` 에서 `-Wno-unused-variable` 과 `-Wno-unused-but-set-variable` 이 제거된다.
- GCC 11.5 / GCC 16.2 / Clang 22.1 / Clang 23.1 (`Release` `-Werror` 및 `Debug`, unit tests 포함)에서 에러 및 경고 없이 빌드된다.
- CUBRID `gha-ci` 및 `ctest` 가 통과한다.

# [Build] -Wno-unused 분해 및 unused-value/const-variable/result 경고 해소

**한 줄 요약**: 상위 [CBRD-28961](https://jira.cubrid.org/browse/CBRD-28961) 의 2단계로, 광범위한 `-Wno-unused` 를 세부 플래그로 분해하고 소규모 경고 그룹(`unused-value`, `unused-label`, `unused-private-field`, `unused-lambda-capture`, `unneeded-internal-declaration`, `unused-const-variable`, `unused-but-set-global`)을 해소·잠금하는 Sub-task다.

## Issue Triage

**이슈 수행 목적**: `CMakeLists.txt` 의 포괄적 `-Wno-unused` 억제를 개별 플래그로 분해해 소규모 경고들이 다시 유입되지 않도록 `-Werror` 로 잠근다.

**이슈 수행 이유**: `-Wno-unused` 하나가 `unused-variable`, `unused-but-set-variable`, `unused-function`, `unused-value`, `unused-label`, `unused-const-variable` 등을 한꺼번에 가리고 있어, 이후 Wave 3(`-Wunused-function`)와 Wave 4(`-Wunused-variable`, `-Wunused-but-set-variable`)를 독립 분할하려면 먼저 `-Wno-unused` 를 세부 플래그로 쪼개고 수가 적은 경고군부터 정리해야 한다.

**영향**: 의도치 않은 미사용 라벨·표현식 값 무시·미사용 클래스 필드/상수·불필요한 파일 정적 변수가 컴파일 타임에 즉시 차단된다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 세부 경고별 처리 기준(`lea_heap.c`·`cubrid-cci` 범위 한정 유지 여부 포함)과 분할 PR 범위를 확정한다.

---

## Description

상위 [CBRD-28961](https://jira.cubrid.org/browse/CBRD-28961) 의 Wave 2 범위에 해당하는 작업이다.

### 작업 범위

1. **`CMakeLists.txt` `-Wno-unused` 분해**
   - 전역 C/C++ 플래그의 `-Wno-unused` 를 후속 Wave 대상인 `-Wno-unused-variable -Wno-unused-but-set-variable -Wno-unused-function -Wno-unused-parameter` 로 대체한다 (GCC 11.5 / Clang 22·23 차이를 고려해 세부 플래그 지원 여부를 확인한다).
   - 외부/서드파티 코드인 `src/heaplayers/lea_heap.c` (`-Wno-unused-value`) 및 `cubrid-cci` 타겟(`cascci`, `cascci_static`, `cci_applier`: `-Wno-unused`)에만 타겟·소스 단위의 좁은 억제를 유지하고 `APPEND PROPERTY COMPILE_OPTIONS` 로 기존 속성 덮어쓰기를 방지한다.
2. **소규모 unused 경고군 해소**
   - `-Wunused-value`: 의미 없는 반환 매크로(`!SERVER_MODE` 의 `pthread_mutex_lock(a)` 0 확장 등)는 인라인 무해 함수 또는 명시적 `(void)` 평가로 정리한다.
   - `-Wunused-label`, `-Wunused-private-field`, `-Wunused-lambda-capture`, `-Wunneeded-internal-declaration`, `-Wunused-but-set-global`, `-Wunused-const-variable` 노출 개소 정리 (`test_oos_sql_deferred_write` 의 `SA_MODE` 미사용 `m_thread_p` 포함).

### Acceptance Criteria

- `CMakeLists.txt` 전역 C/C++ 플래그에서 포괄적 `-Wno-unused` 가 제거되고 세부 4개 플래그(`unused-variable`, `unused-but-set-variable`, `unused-function`, `unused-parameter`)만 남는다.
- GCC 11.5 / GCC 16.2 / Clang 22.1 / Clang 23.1 (`Release` `-Werror` 및 `Debug`, unit tests 포함)에서 에러 및 새로운 unused 계열 경고 없이 빌드된다.
- CUBRID `gha-ci` 및 단위 테스트(`ctest`)가 통과한다.

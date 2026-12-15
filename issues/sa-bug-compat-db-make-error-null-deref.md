# [Bug][compat] db_method_static.cpp의 !return_val 분기가 API_ACTIVE_CHECKS 없는 인라인 db_make_error(NULL)를 호출해 역참조한다

**한 줄 요약**: dbtype.h 경유 인라인 db_make_error()에서는 CHECK_1ARG_ERROR(value)가 비활성화되어 !return_val 오류 처리 분기가 즉시 NULL을 역참조하는 결함이다.

## Issue Triage

**이슈 수행 목적**: return_val == NULL일 때 db_make_error(return_val, ...)를 호출하지 않거나 인라인/비인라인 계약을 일치시킨다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Cppcheck(nullPointerRedundantCheck)가 dbtype_function.i:1547-1550을 검출했고 dbtype.h와 db_method_static.cpp의 호출부를 확인했다.

**영향**: au_change_*_owner_method 계열 함수가 return_val == NULL로 호출되면 오류 처리 블록 진입 즉시 세그폴트로 비정상 종료된다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`dbtype_function.i`의 `db_make_error()` 1542행에는 `CHECK_1ARG_ERROR (value);`가 있으나, 이 가드는 `API_ACTIVE_CHECKS`가 정의된 `dbtype_function.c`에서만 활성화된다. `dbtype.h`를 통해 인라인으로 포함되는 `src/compat/db_method_static.cpp`에서는 `API_ACTIVE_CHECKS`가 정의되지 않아 `CHECK_1ARG_ERROR`가 빈 매크로로 확장된다. 그럼에도 `au_change_owner_method`(813~818행), `au_change_trigger_owner_method`(999~1004행), `au_change_serial_owner_method`(1200~1205행)은 `!return_val` 분기에서 `db_make_error (return_val, error)`를 호출해 1547~1550행에서 NULL을 즉시 역참조한다.

- **대상 함수**: `db_make_error(), au_change_owner_method(), au_change_trigger_owner_method(), au_change_serial_owner_method()`
- **소스 위치**: `src/compat/dbtype_function.i:1547, 1548, 1549, 1550 (호출부: src/compat/db_method_static.cpp:813-818, 999-1004, 1200-1205)` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Cppcheck (`nullPointerRedundantCheck`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

`return_val == NULL` 인자로 위 세 메서드가 호출되면 `if (!return_val || ...)` 분기가 실행되어 `db_make_error(NULL, error)` 내부에서 세그폴트가 발생한다.

### 정적 분석 재현 명령

- Cppcheck: `cppcheck --project=compile_commands.json --enable=warning,performance,portability --xml <source_file>`

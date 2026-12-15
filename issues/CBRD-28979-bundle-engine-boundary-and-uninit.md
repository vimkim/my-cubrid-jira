# [Bug][engine] 경계 조건·미초기화 변수·NULL 역참조 위생 결함 5건 수정

**한 줄 요약**: 엔진(query, base, compat)의 경계 검사·미초기화 스택 변수·파일/에러 핸들 NULL 처리 누락 5건을 소스 수정 단위 기준으로 묶어 정리한다.

## Issue Triage

**이슈 수행 목적**: dblink UPDATE prepare, TO_NUMBER 공백 스킵, 빈 호스트 목록, 메모리 모니터 덤프, 정적 메서드 에러 설정의 경계 및 방어 조건을 보완한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA와 Cppcheck이 검출하고 소스로 실존을 확인한 5건이 모두 소규모 방어/초기화 수정에 해당해 일괄 정비 대상으로 묶었다.

**영향**: 특정 SQL/dblink/설정 조합에서 미초기화 변수 참조, 1바이트 전방 OOB 접근, fopen() NULL 역참조, db_make_error(NULL) 역참조가 발생할 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

본 이슈는 `CUBRID/CUBRID` `develop` (`b6b1a0b827`) 정적 분석(`CBRD-28952`)에서 소스 검증으로 확인된 동일 모듈/패턴 결함 **5건**을 한 번의 PR 및 리뷰 단위로 묶어 수정하기 위한 번들 Sub-task다.

| # | 모듈 | 대상 함수 | 소스 위치 | 검출 도구 / 규칙 |
| --- | --- | --- | --- | --- |
| 1 | `query` | `do_prepare_update()` | `src/query/execute_statement.c:10970` | Clang-SA (`core.uninitialized.Assign`) |
| 2 | `query` | `db_to_number()` | `src/query/string_opfunc.c:16863` | Clang-SA (`core.uninitialized.Assign`) |
| 3 | `base` | `cfg_create_host_list()` | `src/base/databases_file.c:1528` | Clang-SA (`core.UndefinedBinaryOperatorResult`) |
| 4 | `base` | `cubmem::memory_monitor::finalize_dump()` | `src/base/memory_monitor_sr.cpp:315, 316, 317, 318, 320, 322` | Cppcheck, Clang-SA (`nullPointerOutOfResources, nullability.NullPassedToNonnull`) |
| 5 | `compat` | `db_make_error(), au_change_owner_method(), au_change_trigger_owner_method(), au_change_serial_owner_method()` | `src/compat/dbtype_function.i:1547, 1548, 1549, 1550 (호출부: src/compat/db_method_static.cpp:813-818, 999-1004, 1200-1205)` | Cppcheck (`nullPointerRedundantCheck`) |

### 1. do_prepare_update()가 remote_server_name 경로에서 미초기화 has_unique 값을 대입한다

10851행에서 `int has_unique;`를 초기화 없이 선언한다. 10955행에서 `statement->info.update.spec->info.spec.remote_server_name != NULL`이면 `update_check_for_constraints(..., &has_unique, ...)` 호출을 건너뛰고, 10970행에서 `statement->info.update.has_unique = (bool) has_unique;`를 실행해 미초기화 스택 값을 읽는다.

- **대상 함수**: `do_prepare_update()`
- **소스 위치**: `src/query/execute_statement.c:10970` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.uninitialized.Assign`)

### 2. db_to_number()가 N_END 공백 스킵 후 미초기화 next_fsp를 역참조한다

`char *next_fsp;`는 초기화되지 않은 상태다. `while (cs < last_cs)`(16784행) 안에서 `format_str_ptr == last_format`이면 `get_number_token`이 `*next_fsp`를 쓰지 않고 `N_END`를 반환한다. `case N_END:`(16844행)에서 `cs`의 후행 `WHITE_CHARS`를 소비해 `cs == last_cs`가 되면 `break` 후 16863행 `format_str_ptr = next_fsp;`를 실행하고 16866행에서 `*format_str_ptr`을 역참조한다.

- **대상 함수**: `db_to_number()`
- **소스 위치**: `src/query/string_opfunc.c:16863` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.uninitialized.Assign`)

### 3. cfg_create_host_list()에서 host_count가 0일 때 full_host_list 앞 1바이트를 역참조한다

`cfg_create_host_list()`에서 `host_ptr`은 `full_host_list` 시작 주소를 가리킨다. `include_local_host == false`이고 `primary_host_name` 또는 `PRM_ID_CFG_DB_HOSTS`에서 추출된 호스트가 하나도 없으면 `host_count == 0`인 채 1527행 `host_ptr--;`이 실행되어 `full_host_list - 1`을 가리키고, 1528행 `if (*host_ptr == CFG_HOST_SEPARATOR)`에서 힙 버퍼 앞 1바이트를 읽는다(우연히 구분자와 같으면 1530행에서 해당 위치에 `'\0'`까지 기록한다).

- **대상 함수**: `cfg_create_host_list()`
- **소스 위치**: `src/base/databases_file.c:1528` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.UndefinedBinaryOperatorResult`)

### 4. memory_monitor::finalize_dump()가 fopen() NULL 반환을 검사하지 않고 fprintf()를 호출한다

`memory_monitor::finalize_dump()` 310행에서 `FILE *outfile_fp = fopen ("finalize_dump.txt", "w+");`를 호출한 뒤 NULL 검사를 전혀 하지 않고 315~336행의 `fprintf()`, `fflush()`, `fclose()`에 전달한다. 같은 파일 352행의 `print_debug_result()`에는 `if (outfile_fp == NULL)` 검사가 있으나 `finalize_dump()`에는 빠져 있다.

- **대상 함수**: `cubmem::memory_monitor::finalize_dump()`
- **소스 위치**: `src/base/memory_monitor_sr.cpp:315, 316, 317, 318, 320, 322` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Cppcheck, Clang-SA (`nullPointerOutOfResources, nullability.NullPassedToNonnull`)

### 5. db_method_static.cpp의 !return_val 분기가 API_ACTIVE_CHECKS 없는 인라인 db_make_error(NULL)를 호출해 역참조한다

`dbtype_function.i`의 `db_make_error()` 1542행에는 `CHECK_1ARG_ERROR (value);`가 있으나, 이 가드는 `API_ACTIVE_CHECKS`가 정의된 `dbtype_function.c`에서만 활성화된다. `dbtype.h`를 통해 인라인으로 포함되는 `src/compat/db_method_static.cpp`에서는 `API_ACTIVE_CHECKS`가 정의되지 않아 `CHECK_1ARG_ERROR`가 빈 매크로로 확장된다. 그럼에도 `au_change_owner_method`(813~818행), `au_change_trigger_owner_method`(999~1004행), `au_change_serial_owner_method`(1200~1205행)은 `!return_val` 분기에서 `db_make_error (return_val, error)`를 호출해 1547~1550행에서 NULL을 즉시 역참조한다.

- **대상 함수**: `db_make_error(), au_change_owner_method(), au_change_trigger_owner_method(), au_change_serial_owner_method()`
- **소스 위치**: `src/compat/dbtype_function.i:1547, 1548, 1549, 1550 (호출부: src/compat/db_method_static.cpp:813-818, 999-1004, 1200-1205)` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Cppcheck (`nullPointerRedundantCheck`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 항목별 트리거 경로

- **(1) `src/query/execute_statement.c:10970`**: dblink 원격 서버 테이블을 대상으로 하는 `UPDATE` 문을 준비(`do_prepare_update`)할 때 발생한다.
- **(2) `src/query/string_opfunc.c:16863`**: 포맷 문자열 끝에 도달한 뒤 입력 문자열에 후행 공백 문자가 남아 있는 `TO_NUMBER()` 호출에서 `N_END` 분기가 `break`로 빠질 때 발생한다.
- **(3) `src/base/databases_file.c:1528`**: `include_local_host == false` 조건에서 구분자/공백 등으로 인해 `cfg_pop_host`가 `host_length == 0`만 반환하도록 호출하면 `host_ptr`이 0바이트 진행된 뒤 1바이트 후퇴한다.
- **(4) `src/base/memory_monitor_sr.cpp:315, 316, 317, 318, 320, 322`**: `!defined(NDEBUG)` 빌드에서 `enable_memory_monitoring`을 활성화한 뒤 읽기 전용 디렉터리 등에서 서버를 종료(`mmon_finalize()` -> `finalize_dump()`)하면 `fopen()`이 NULL을 반환하고 315행에서 크래시한다.
- **(5) `src/compat/dbtype_function.i:1547, 1548, 1549, 1550 (호출부: src/compat/db_method_static.cpp:813-818, 999-1004, 1200-1205)`**: `return_val == NULL` 인자로 위 세 메서드가 호출되면 `if (!return_val || ...)` 분기가 실행되어 `db_make_error(NULL, error)` 내부에서 세그폴트가 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`
- Cppcheck: `cppcheck --project=compile_commands.json --enable=warning,performance,portability --xml <source_file>`

# [Bug][broker] ux_execute_array()에서 srv_handle == NULL 오류 분기가 execute_array_error에서 NULL->prepare_flag를 역참조한다

**한 줄 요약**: 3275행에서 srv_handle == NULL을 검사해 execute_array_error로 분기해 놓고, 해당 레이블(3702행)에서 srv_handle->prepare_flag를 무조건 역참조하는 결함이다.

## Issue Triage

**이슈 수행 목적**: execute_array_error: 레이블에서 srv_handle != NULL 여부를 먼저 검사하도록 수정한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.NullDereference)가 3702행을 검출했고 3275~3702행 흐름을 확인했다.

**영향**: 유효하지 않거나 이미 닫힌 srv_h_id로 execute_array 요청이 들어오면 CAS 프로세스가 즉시 세그폴트한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`ux_execute_array()` 3275행에서 `if (srv_handle == NULL || srv_handle->schema_type >= CCI_SCH_FIRST)`를 검사하고 `goto execute_array_error;`(3278행)로 이동하지만, `execute_array_error:` 블록의 3702행이 `srv_handle != NULL` 확인 없이 `srv_handle->prepare_flag`를 직접 역참조한다.

- **대상 함수**: `ux_execute_array()`
- **소스 위치**: `src/broker/cas_execute.c:3702` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.NullDereference`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

`hm_find_srv_handle()`이 NULL을 반환하는 잘못된/종료된 `srv_h_id`로 `execute_array`가 호출되면 3702행에서 즉시 크래시한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

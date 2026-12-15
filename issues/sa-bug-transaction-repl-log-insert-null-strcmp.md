# [Bug][transaction] repl_log_insert_internal()이 LOG_REPLICATION_STATEMENT 경로에서 NULL인 class_name으로 strcmp()를 호출한다

**한 줄 요약**: LOG_REPLICATION_STATEMENT 경로에서는 class_name이 NULL로 남는데, flush 마킹 활성화 시 650행에서 strcmp(class_name, CT_SERIAL_NAME)을 호출해 크래시하는 결함이다.

## Issue Triage

**이슈 수행 목적**: class_name != NULL 검사를 추가하거나 LOG_REPLICATION_DATA일 때만 _db_serial 비교를 수행하도록 수정한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.NonNullParamChecker)가 650행을 검출했고 locator_sr.c:10808 호출 경로를 확인했다.

**영향**: statement 기반 복제 로그 삽입과 flush 마킹이 함께 동작할 때 strcmp(NULL, ...)로 서버가 세그폴트한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`class_name`은 `log_type == LOG_REPLICATION_DATA` 블록(470행)에서만 채워지고 그 외에는 `NULL`이다. 그러나 645행 `if (tdes->fl_mark_repl_recidx != -1 && !repl_is_oos_item (rcvindex))` 조건에서 `log_type`이나 `class_name != NULL`을 확인하지 않고 650행 `strcmp (class_name, CT_SERIAL_NAME)`을 호출한다.

- **대상 함수**: `repl_log_insert_internal()`
- **소스 위치**: `src/transaction/replication.c:650` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.NonNullParamChecker`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

`locator_sr.c:10808`이 `datayn == false`(`LOG_REPLICATION_STATEMENT`)로 `repl_log_insert()`를 호출하고 트랜잭션의 `fl_mark_repl_recidx != -1`일 때 650행에서 크래시한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

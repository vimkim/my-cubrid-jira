# [Bug][loaddb] ldr_compare_table_meta()가 마지막 속성 처리 시 NULL + 1 포인터 연산(UB)을 수행한다

**한 줄 요약**: for 루프 증감부에서 strchr(p, ',')가 NULL인 마지막 속성 처리 후 p = comma + 1(NULL + 1)을 평가하는 C 미정의 동작 결함이다.

## Issue Triage

**이슈 수행 목적**: comma == NULL인 경우 루프를 즉시 종료해 NULL + 1 포인터 연산 UB를 제거한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.NullPointerArithm)가 507행을 검출했고 494~507행 루프를 확인했다.

**영향**: 속성 메타데이터 비교 함수 실행마다 마지막 속성에서 포인터 산술 UB(NULL + 1)가 실행된다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

494행에서 `comma = strchr (p, ',');`가 마지막 속성에서 `NULL`이 되는데, 507행의 `for` 증감식 `p = comma + 1`이 조건식(`comma`) 검사보다 먼저 `NULL + 1`을 평가한다.

- **대상 함수**: `ldr_compare_table_meta()`
- **소스 위치**: `src/loaddb/load_db.c:507` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.NullPointerArithm`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

유효한 속성 목록에 대해 `ldr_compare_table_meta()`가 실행되어 마지막 속성을 처리할 때 항상 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

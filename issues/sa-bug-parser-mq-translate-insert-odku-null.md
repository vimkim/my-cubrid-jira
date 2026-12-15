# [Bug][parser] mq_translate_insert()가 pt_check_odku_assignments() NULL 반환을 검사하지 않고 insert.spec을 역참조한다

**한 줄 요약**: 뷰 INSERT ... ON DUPLICATE KEY UPDATE 변환 중 pt_check_odku_assignments()가 NULL을 반환해도 검사 전에 insert.spec을 읽어 크래시하는 결함이다.

## Issue Triage

**이슈 수행 목적**: pt_check_odku_assignments() 반환값의 NULL 및 파서 오류 여부를 역참조 이전에 확인하도록 수정한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.NullDereference)가 8696행을 검출했고 8701행의 뒤늦은 pt_has_error() 검사 순서를 확인했다.

**영향**: 뷰 대상 INSERT ... SELECT ... ON DUPLICATE KEY UPDATE 질의에서 ODKU 의미 검사 실패 시 파서가 세그폴트로 종료된다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

8692행에서 `insert_statement = pt_check_odku_assignments (parser, insert_statement);`를 호출한 뒤, 8701행의 `pt_has_error (parser)` 확인 및 NULL 검사보다 앞서 8696행에서 `insert_statement->info.insert.spec`을 먼저 역참조한다.

- **대상 함수**: `mq_translate_insert()`
- **소스 위치**: `src/parser/view_transform.c:8696` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.NullDereference`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

뷰에 대한 `INSERT ... SELECT ... ON DUPLICATE KEY UPDATE ...` 문에서 8692행의 `pt_check_odku_assignments()`가 의미 오류/OOM으로 NULL을 반환할 때 8696행에서 크래시한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

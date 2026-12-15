# [Bug][parser] 쿼리 변환·타입 검사 경로 NULL 역참조 3건 수정

**한 줄 요약**: parser 모듈의 재귀 식 콜레이션 검사와 뷰 INSERT/ODKU 변환 경로 3곳에서 NULL 포인터 검사 누락으로 크래시가 발생할 수 있는 결함을 묶어 수정한다.

## Issue Triage

**이슈 수행 목적**: pt_check_recursive_expr_collation(), mq_translate_insert(), mq_invert_assign_to_view() 루프에서 NULL 가드와 포인터 갱신 조건을 보완한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.NullDereference)가 src/parser/type_checking.c와 src/parser/view_transform.c에서 검출한 3건을 소스 추적 검증해 parser 모듈 PR 단위로 묶었다.

**영향**: 재귀 CTE 식, 뷰 INSERT ... ON DUPLICATE KEY UPDATE, 비가역 첫 열을 포함한 뷰 할당 변환 시 널 포인터 역참조로 질의 컴파일이 중단되거나 서버가 크래시한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

본 이슈는 `CUBRID/CUBRID` `develop` (`b6b1a0b827`) 정적 분석(`CBRD-28952`)에서 소스 검증으로 확인된 동일 모듈/패턴 결함 **3건**을 한 번의 PR 및 리뷰 단위로 묶어 수정하기 위한 번들 Sub-task다.

| # | 모듈 | 대상 함수 | 소스 위치 | 검출 도구 / 규칙 |
| --- | --- | --- | --- | --- |
| 1 | `parser` | `pt_check_recursive_expr_collation()` | `src/parser/type_checking.c:24624, 24684` | Clang-SA (`core.NullDereference`) |
| 2 | `parser` | `mq_translate_insert()` | `src/parser/view_transform.c:8696` | Clang-SA (`core.NullDereference`) |
| 3 | `parser` | `mq_invert_assign_to_view() (view_transform.c:10172-10184)` | `src/parser/view_transform.c:10184` | Clang-SA (`core.NullDereference`) |

### 1. pt_check_recursive_expr_collation()이 expr == NULL 검사 없이 PT_IS_RECURSIVE_EXPRESSION(expr)를 평가한다

`PT_IS_RECURSIVE_EXPRESSION(node)` 매크로(`type_checking.c:120`)는 NULL 검사 없이 `(node)->node_type`을 직접 읽는다(같은 파일 8141행에서는 `recurs_expr != NULL && PT_IS_RECURSIVE_EXPRESSION(recurs_expr)`로 방어한다). 그러나 `pt_check_recursive_expr_collation()`의 두 루프(24624, 24684행)는 24655·24710행에서 `arg2`가 NULL일 수 있음을 전제로 분기하면서도 24680행 `expr = arg2;` 이후 다음 반복 조건에서 `expr != NULL` 검사 없이 매크로를 평가한다.

- **대상 함수**: `pt_check_recursive_expr_collation()`
- **소스 위치**: `src/parser/type_checking.c:24624, 24684` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.NullDereference`)

### 2. mq_translate_insert()가 pt_check_odku_assignments() NULL 반환을 검사하지 않고 insert.spec을 역참조한다

8692행에서 `insert_statement = pt_check_odku_assignments (parser, insert_statement);`를 호출한 뒤, 8701행의 `pt_has_error (parser)` 확인 및 NULL 검사보다 앞서 8696행에서 `insert_statement->info.insert.spec`을 먼저 역참조한다.

- **대상 함수**: `mq_translate_insert()`
- **소스 위치**: `src/parser/view_transform.c:8696` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.NullDereference`)

### 3. view_transform.c:10184에서 column_prev == NULL인 첫 열 처리 후 (*column_prev)->next를 무조건 역참조한다

`inverted == NULL`일 때 10172행은 `if (column_prev != NULL) { ... } else { head = &column_next; }`로 분기하지만, 10184행 `column = &((*column_prev)->next);`는 `if/else` 바깥에 놓여 있어 `column_prev == NULL`인 `else` 경로에서도 무조건 실행된다.

- **대상 함수**: `mq_invert_assign_to_view() (view_transform.c:10172-10184)`
- **소스 위치**: `src/parser/view_transform.c:10184` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.NullDereference`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 항목별 트리거 경로

- **(1) `src/parser/type_checking.c:24624, 24684`**: `arg2 == NULL`로 끝나는 `PT_CASE` 또는 `PT_DECODE` 식 체인에 대해 `pt_check_recursive_expr_collation()`이 실행될 때 24624행(또는 `need_arg_coerc == true` 시 24684행)에서 NULL 역참조가 발생한다.
- **(2) `src/parser/view_transform.c:8696`**: 뷰에 대한 `INSERT ... SELECT ... ON DUPLICATE KEY UPDATE ...` 문에서 8692행의 `pt_check_odku_assignments()`가 의미 오류/OOM으로 NULL을 반환할 때 8696행에서 크래시한다.
- **(3) `src/parser/view_transform.c:10184`**: 첫 번째 대입 열(`column_prev == NULL`)에서 `pt_invert()`가 NULL을 반환하는 뷰 갱신 질의가 10177행 `else` 분기로 진입하면 10184행에서 즉시 크래시한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

# [Bug][parser] pt_check_recursive_expr_collation()이 expr == NULL 검사 없이 PT_IS_RECURSIVE_EXPRESSION(expr)를 평가한다

**한 줄 요약**: CASE/DECODE 체인 순회 중 expr = arg2로 NULL이 될 수 있음에도 루프 조건이 expr != NULL을 먼저 검사하지 않아 NULL 역참조가 발생하는 결함이다.

## Issue Triage

**이슈 수행 목적**: PT_IS_RECURSIVE_EXPRESSION(expr) 평가 전 expr != NULL 가드를 추가해 NULL 역참조 크래시를 방지한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.NullDereference)가 24624, 24684행을 검출했고 8141행의 정상 가드 패턴과 대조해 확인했다.

**영향**: arg2 == NULL로 끝나는 CASE/DECODE 연쇄 식의 콜레이션 검사 시 세그폴트가 발생할 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`PT_IS_RECURSIVE_EXPRESSION(node)` 매크로(`type_checking.c:120`)는 NULL 검사 없이 `(node)->node_type`을 직접 읽는다(같은 파일 8141행에서는 `recurs_expr != NULL && PT_IS_RECURSIVE_EXPRESSION(recurs_expr)`로 방어한다). 그러나 `pt_check_recursive_expr_collation()`의 두 루프(24624, 24684행)는 24655·24710행에서 `arg2`가 NULL일 수 있음을 전제로 분기하면서도 24680행 `expr = arg2;` 이후 다음 반복 조건에서 `expr != NULL` 검사 없이 매크로를 평가한다.

- **대상 함수**: `pt_check_recursive_expr_collation()`
- **소스 위치**: `src/parser/type_checking.c:24624, 24684` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.NullDereference`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

`arg2 == NULL`로 끝나는 `PT_CASE` 또는 `PT_DECODE` 식 체인에 대해 `pt_check_recursive_expr_collation()`이 실행될 때 24624행(또는 `need_arg_coerc == true` 시 24684행)에서 NULL 역참조가 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

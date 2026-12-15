# [Bug][query] do_replicate_statement()의 호스트 변수 오류 경로에서 미초기화 repl_stmt.sys_prm_context를 free()한다

**한 줄 요약**: repl_stmt 스택 구조체를 초기화하지 않은 상태에서 호스트 변수 처리 중 조기 종료하면 end: 레이블에서 미초기화 sys_prm_context를 free()하는 결함이다.

## Issue Triage

**이슈 수행 목적**: 함수 시작 시 repl_stmt 구조체를 0으로 초기화해 조기 오류 경로의 미초기화 free()를 방지한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.uninitialized.Branch)가 18807행을 검출했고 18457~18807행 흐름을 확인했다.

**영향**: 호스트 변수가 있는 SBR 복제 문장에서 sbr_text 할당 실패 또는 바인드 개수 불일치 시 미초기화 주소를 free()해 크래시할 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

18457행의 `REPL_INFO_SBR repl_stmt;`는 초기화되지 않고 `repl_stmt.sys_prm_context`는 18776/18780행에서야 설정된다. `parser->host_var_count != 0`일 때 18723행(`sbr_text == NULL`) 또는 18752행(`nth >= parser->host_var_count`)에서 `goto end;`하면 18807행 `if (repl_stmt.sys_prm_context) free (repl_stmt.sys_prm_context);`가 미초기화 값을 검사·해제한다.

- **대상 함수**: `do_replicate_statement()`
- **소스 위치**: `src/query/execute_statement.c:18807` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.uninitialized.Branch`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

호스트 변수를 포함한 문장 복제 중 18723행(OOM) 또는 18752행(`?` 개수 불일치) 오류 경로로 진입할 때 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

# [Bug][session] session_add_variable()이 var->name 할당 실패 시 미초기화 var->value로 pr_clear_value()를 호출한다

**한 줄 요약**: malloc()으로 할당한 SESSION_VARIABLE의 var->value를 초기화하기 전에 var->name 할당 실패로 goto error하면 pr_clear_value(var->value)가 쓰레기 포인터를 해제하는 결함이다.

## Issue Triage

**이슈 수행 목적**: var 할당 직후 var->value를 NULL로 초기화해 오류 정리 경로의 미초기화 역참조를 제거한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.CallAndMessage)가 1324행을 검출했고 1290~1324행 흐름을 확인했다.

**영향**: 세션 변수 추가 중 이름 문자열 malloc이 실패하면 미초기화 var->value에 대해 pr_clear_value()가 호출되어 크래시한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

1290행 `var = (SESSION_VARIABLE *) malloc (sizeof (SESSION_VARIABLE));` 이후 `var->value`는 1308행까지 초기화되지 않는다. 1299행 `var->name = malloc (len + 1)`이 실패해 `goto error;`하면 1324행에서 미초기화 `var->value`를 인자로 `pr_clear_value (var->value);`를 호출한다.

- **대상 함수**: `session_add_variable()`
- **소스 위치**: `src/session/session.c:1324` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.CallAndMessage`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

`session_add_variable()`에서 `var->name` 할당이 메모리 부족으로 실패할 때 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

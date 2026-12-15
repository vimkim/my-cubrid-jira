# [Bug][loaddb] ldr_exec_query_from_file() 오류 종료 경로에서 periodic_commit == 0일 때 0으로 나눈다

**한 줄 요약**: 주기적 커밋을 끈 상태(periodic_commit == 0)에서 SQL 실행·파싱 오류가 발생해 end:로 이동하면 1246행이 0으로 나누어 SIGFPE로 크래시하는 결함이다.

## Issue Triage

**이슈 수행 목적**: end: 오류 종료 경로에서도 args->periodic_commit != 0 검사를 추가해 0으로 나누기 크래시를 방지한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.DivideZero)가 1246행을 검출했고 1230행의 정상 가드와 대조해 확인했다.

**영향**: loaddb에서 periodic_commit=0으로 질의 파일 실행 중 오류가 나면 정상 오류 보고 대신 SIGFPE로 비정상 종료된다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

1230행은 `args->periodic_commit && ...`로 0을 허용하도록 가드하지만, `error < 0`으로 `end:` 레이블에 진입하면 1246행이 `args->periodic_commit != 0` 확인 없이 `(executed_cnt / args->periodic_commit) * args->periodic_commit`을 계산한다.

- **대상 함수**: `ldr_exec_query_from_file()`
- **소스 위치**: `src/loaddb/load_db.c:1246` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.DivideZero`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

`periodic_commit == 0` 설정으로 `ldr_exec_query_from_file()` 실행 중 문장 실행·파싱 오류가 발생하면 1246행에서 `SIGFPE`가 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

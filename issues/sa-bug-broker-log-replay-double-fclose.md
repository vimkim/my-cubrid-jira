# [Bug][broker] broker_log_replay의 open_file() 실패 시 log_replay() 종료 경로에서 FILE 포인터를 이중 fclose()한다

**한 줄 요약**: open_file()의 PROC_ERR 매크로가 포인터를 NULL로 비우지 않고 close_file()을 부른 뒤, log_replay()의 end:가 동일 포인터에 다시 fclose()를 호출하는 결함이다.

## Issue Triage

**이슈 수행 목적**: open_file() 오류 정리 후 호출자에게 닫힌 포인터가 남지 않도록 NULL 초기화 또는 단일 close를 적용한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(unix.Stream)가 1687행을 검출했고 210~375행 및 1623~1669행 호출 흐름을 확인했다.

**영향**: broker_log_replay 실행 중 입력 파일만 열리고 출력/보조 파일 열기에 실패하면 즉시 이중 fclose() UB로 크래시한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`open_file()`(1623~1669행)에서 `*infp`를 연 뒤 후속 파일(`outfp`, `br_tmpfp`, `cci_errfp`, `skip_sqlfp`) 열기에 실패하면 `PROC_ERR(ER_FAILED)`가 `close_file(*infp, *outfp, ...)`를 호출하지만 호출자 포인터를 `NULL`로 초기화하지 않는다. 이후 `log_replay()` 210행이 `if (open_file(...) < 0)`로 `goto end;`(375행)하여 `close_file(infp, ...)`를 재호출하므로 1687행에서 이미 닫힌 `FILE *`에 `fclose()`가 실행된다.

- **대상 함수**: `close_file(), open_file(), log_replay()`
- **소스 위치**: `src/broker/broker_log_replay.c:1687` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`unix.Stream`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

`broker_log_replay` 실행 시 입력 파일 열기는 성공하고 출력/오류 로그 파일 열기가 실패할 때 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

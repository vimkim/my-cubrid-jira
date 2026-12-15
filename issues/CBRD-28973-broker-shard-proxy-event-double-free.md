# [Bug][broker] shard_proxy_handler.c에서 CAS 오류 응답 처리 시 event_p를 이중 해제(double-free)한다

**한 줄 요약**: proxy_handler_process_cas_error()가 내부에서 proxy_event_free(event_p) 후 -1을 반환하면 호출자가 433행에서 동일 event_p를 다시 해제하는 결함이다.

## Issue Triage

**이슈 수행 목적**: CAS 오류 응답 처리 경로에서 event_p 소유권 계약을 단일화해 double-free를 제거한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(unix.Malloc)가 433행을 검출했고 525~540행과 대조해 이중 해제를 확인했다.

**영향**: 샤드 프록시에서 트랜잭션 밖이거나 func_code == 0 상태에서 CAS 오류 응답을 처리할 때 힙 이중 해제로 프록시가 크래시한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`proxy_handler_process_cas_error(event_p)`는 `ctx_p->is_in_tran && ctx_p->func_code`가 참인 525행만 `0`을 반환하고, 나머지 경로에서는 540행 `proxy_event_free (event_p);`를 호출한 뒤 `-1`을 반환한다. 그러나 호출자 `proxy_handler_process_cas_response()`는 431행 `if (error)` 분기에서 433행 `proxy_event_free (event_p);`를 다시 호출한다.

- **대상 함수**: `proxy_handler_process_cas_response(), proxy_handler_process_cas_error()`
- **소스 위치**: `src/broker/shard_proxy_handler.c:433` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`unix.Malloc`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

`!ctx_p->is_in_tran` 또는 `ctx_p->func_code == 0` 상태에서 CAS 오류 응답을 수신할 때 433행에서 double-free가 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

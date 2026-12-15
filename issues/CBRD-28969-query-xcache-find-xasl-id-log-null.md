# [Bug][query] xcache_find_xasl_id()에서 lock_object 실패로 *xcache_entry를 NULL로 비운 직후 로그 매크로가 역참조한다

**한 줄 요약**: 락 획득 실패 시 *xcache_entry = NULL;을 대입한 바로 다음 줄에서 XCACHE_LOG_ENTRY_ARGS(*xcache_entry)를 호출해 xcache_Log 활성화 시 즉시 크래시하는 결함이다.

## Issue Triage

**이슈 수행 목적**: 로그 매크로 호출을 *xcache_entry = NULL 이전으로 옮기거나 NULL 안전 인자를 전달하도록 수정한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.NullDereference)가 1278행을 검출했고 소스에서 바로 윗줄 NULL 대입을 확인했다.

**영향**: XASL 캐시 디버그 로깅이 켜진 상태에서 lock_object 실패(락 타임아웃/데드락)가 발생하면 서버가 즉시 세그폴트한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`xcache_find_xasl_id()`에서 `lock_object`가 실패하면 `xcache_unfix` 후 1277행에서 `*xcache_entry = NULL;`로 비우고, 바로 다음 1278~1283행에서 `xcache_log(...)` 인자로 `XCACHE_LOG_ENTRY_ARGS (*xcache_entry)`와 `XCACHE_LOG_ENTRY_OBJECT_ARGS (*xcache_entry, oid_index)`를 평가한다.

- **대상 함수**: `xcache_find_xasl_id()`
- **소스 위치**: `src/query/xasl_cache.c:1278` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.NullDereference`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

`xcache_Log` 활성화 상태에서 `xcache_find_xasl_id()`가 클래스 락 획득에 실패하면 1278행에서 즉시 NULL을 역참조한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

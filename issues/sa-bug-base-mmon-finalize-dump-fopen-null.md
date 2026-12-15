# [Bug][base] memory_monitor::finalize_dump()가 fopen() NULL 반환을 검사하지 않고 fprintf()를 호출한다

**한 줄 요약**: 디버그 메모리 모니터 종료 덤프에서 fopen("finalize_dump.txt", "w+") 결과를 검사하지 않아 파일 열기 실패 시 SIGSEGV로 종료되는 결함이다.

## Issue Triage

**이슈 수행 목적**: finalize_dump()에서 fopen() 실패 시 안전하게 오류를 처리하고 크래시를 방지한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Cppcheck(nullPointerOutOfResources)와 Clang-SA(nullability.NullPassedToNonnull)가 동일 함수를 중복 검출했고 print_debug_result()와 비교해 NULL 검사 누락을 확인했다.

**영향**: 디버그(!NDEBUG) 빌드에서 메모리 모니터링을 켜고 작업 디렉터리에 쓰기 권한이 없거나 FD/디스크가 부족하면 종료 시 세그폴트가 발생한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`memory_monitor::finalize_dump()` 310행에서 `FILE *outfile_fp = fopen ("finalize_dump.txt", "w+");`를 호출한 뒤 NULL 검사를 전혀 하지 않고 315~336행의 `fprintf()`, `fflush()`, `fclose()`에 전달한다. 같은 파일 352행의 `print_debug_result()`에는 `if (outfile_fp == NULL)` 검사가 있으나 `finalize_dump()`에는 빠져 있다.

- **대상 함수**: `cubmem::memory_monitor::finalize_dump()`
- **소스 위치**: `src/base/memory_monitor_sr.cpp:315, 316, 317, 318, 320, 322` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Cppcheck, Clang-SA (`nullPointerOutOfResources, nullability.NullPassedToNonnull`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

`!defined(NDEBUG)` 빌드에서 `enable_memory_monitoring`을 활성화한 뒤 읽기 전용 디렉터리 등에서 서버를 종료(`mmon_finalize()` -> `finalize_dump()`)하면 `fopen()`이 NULL을 반환하고 315행에서 크래시한다.

### 정적 분석 재현 명령

- Cppcheck: `cppcheck --project=compile_commands.json --enable=warning,performance,portability --xml <source_file>`
- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

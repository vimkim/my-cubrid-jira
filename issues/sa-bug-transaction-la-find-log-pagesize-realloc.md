# [Bug][transaction] la_find_log_pagesize()가 realloc 포인터 덮어쓰기 직후 NULL 검사 없이 hdr_page->area를 역참조한다

**한 줄 요약**: 로그 어플라이어가 act_log->hdr_page에 realloc() 결과를 직접 덮어쓴 뒤 NULL 검사 없이 다음 줄에서 hdr_page->area를 역참조하는 결함이다.

## Issue Triage

**이슈 수행 목적**: 임시 포인터로 realloc() 결과를 받아 OOM 시 기존 hdr_page를 해제하고 오류를 반환하도록 수정한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-Tidy(bugprone-suspicious-realloc-usage)가 2942행을 검출했고 2943행 즉시 역참조를 확인했다.

**영향**: 기본 로그 페이지 크기 초과 환경에서 realloc() 실패 시 기존 버퍼 누수와 함께 즉시 세그폴트가 발생한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

2942행 `act_log->hdr_page = (LOG_PAGE *) realloc (act_log->hdr_page, act_log->db_logpagesize);`가 반환값을 임시 변수나 NULL 확인 없이 바로 대입하고, 2943행 `act_log->log_hdr = (LOG_HEADER *) act_log->hdr_page->area;`에서 즉시 역참조한다.

- **대상 함수**: `la_find_log_pagesize()`
- **소스 위치**: `src/transaction/log_applier.c:2942, 2943` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-Tidy (`bugprone-suspicious-realloc-usage`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

`act_log->db_logpagesize > LA_DEFAULT_LOG_PAGE_SIZE`일 때 `realloc()`이 OOM으로 NULL을 반환하면 2943행에서 즉시 크래시한다.

### 정적 분석 재현 명령

- Clang-Tidy: `clang-tidy -p build_preset_debug_gcc -checks='-*,bugprone-*' <source_file>`

# [Bug][transaction] log_recovery.c의 last_checked_page_id가 32비트 int로 선언되어 48비트 log_lsa.pageid가 절단된다

**한 줄 요약**: 로그 복구 중 마지막 검사 페이지를 기록하는 last_checked_page_id가 32비트 int여서 LOG_PAGEID(48비트)가 INT_MAX를 넘으면 상위 비트가 잘리는 결함이다.

## Issue Triage

**이슈 수행 목적**: last_checked_page_id 타입을 LOG_PAGEID로 변경해 대용량 로그 복구 시 페이지 ID 절단을 방지한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 CodeQL(cpp/implicit-bitfield-downcast)이 2920행을 검출했고 2749행 선언과 2881행 비교를 확인했다.

**영향**: log_lsa.pageid가 INT_MAX를 넘는 대용량 로그 복구 시 last_checked_page_id != log_lsa.pageid 비교가 왜곡되어 손상 페이지 검사를 반복하거나 오동작한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

2749행에서 `int last_checked_page_id = NULL_PAGEID;`로 선언되어 있고, 2881행 비교(`last_checked_page_id != log_lsa.pageid`)와 2920행 대입(`last_checked_page_id = log_lsa.pageid;`)이 48비트 정수 `log_lsa.pageid`(`std::int64_t pageid:48`)를 32비트 `int`로 절단한다.

- **대상 함수**: `log_recovery_analysis()`
- **소스 위치**: `src/transaction/log_recovery.c:2749, 2920` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: CodeQL (`cpp/implicit-bitfield-downcast`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

로그 페이지 번호가 32비트 부호 있는 정수 범위를 넘는 DB에서 로그 복구 분석 단계가 실행될 때 발생한다.

### 정적 분석 재현 명령

- CodeQL: `codeql database create <db> --language=cpp --source-root=. && codeql database analyze <db> --format=sarif-latest`

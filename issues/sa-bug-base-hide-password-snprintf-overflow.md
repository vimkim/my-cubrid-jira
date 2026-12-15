# [Bug][base] hide_password::snprint_password()가 snprintf 반환값을 누적해 버퍼 초과 쓰기가 발생할 수 있다

**한 줄 요약**: snprint_password()가 snprintf()의 절단 시 반환값(필요 길이)을 누적해 size - length 언더플로 및 버퍼 초과 쓰기를 유발할 수 있는 결함이다.

## Issue Triage

**이슈 수행 목적**: 비밀번호 마스킹 문자열 조립 시 snprintf() 절단 상황에서도 버퍼 경계를 넘지 않도록 보완한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 CodeQL(cpp/overflowing-snprintf)이 src/base/hide_password.cpp:715-716을 검출했고 호출자 ddl_log.c와 대조해 버퍼 초과 가능성을 확인했다.

**영향**: 다중 SQL 문에 마스킹할 비밀번호가 여럿 포함되어 출력 버퍼가 부족해지면 size_t 언더플로 및 NUL 종단 쓰기 시 힙 버퍼 오버플로가 발생할 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

snprint_password()는 `length += snprintf (msg + length, size - length, ...);` 형태로 반환값을 그대로 누적한다. C 표준의 `snprintf()`는 버퍼가 잘릴 경우 실제 쓴 길이가 아니라 전체 필요 길이를 반환하므로, 한 번 절단이 일어나면 `length >= size`가 되어 다음 `snprintf()` 호출에서 `size - length`가 음수(`size_t`로 거대한 양수)로 변환되고 `msg + length`가 할당 범위를 벗어난다. 호출자 `logddl_set_sql_text()`(`src/base/ddl_log.c:316, 373`)는 패스워드 보정치 `append_pwd_len`(16바이트)을 한 번만 더해 할당하며, `:377, :380`에서 `sql_text[sql_text_len] = '\0'`을 수행한다.

- **대상 함수**: `hide_password::snprint_password()`
- **소스 위치**: `src/base/hide_password.cpp:715, 716` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: CodeQL (`cpp/overflowing-snprintf`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

DDL 로그 대상 다중 SQL 문자열에 마스킹할 비밀번호 절이 여러 개 포함되어 할당된 버퍼 크기를 초과할 때 발생한다.

### 정적 분석 재현 명령

- CodeQL: `codeql database create <db> --language=cpp --source-root=. && codeql database analyze <db> --format=sarif-latest`

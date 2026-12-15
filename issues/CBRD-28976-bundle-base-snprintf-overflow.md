# [Bug][base] snprintf 반환값 누적으로 인한 버퍼 초과 쓰기 2건 수정

**한 줄 요약**: base 모듈의 snprintf() 반환값 누적 패턴 2곳(snprint_password, prm_rewrite_int_list)에서 출력 절단 시 버퍼 경계 초과 쓰기가 발생할 수 있는 결함을 묶어 수정한다.

## Issue Triage

**이슈 수행 목적**: snprintf()가 버퍼 절단 시 실제 쓴 길이가 아닌 전체 필요 길이를 반환하는 표준 동작을 고려해, 두 누적 루프 모두 버퍼 경계를 넘지 않도록 보완한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 CodeQL(cpp/overflowing-snprintf)이 src/base/hide_password.cpp와 src/base/system_parameter.c의 동일 패턴 결함 2건을 검출했고 호출부 검증으로 실제 초과 쓰기 가능성을 확인했다.

**영향**: 긴 SQL 비밀번호 마스킹 또는 다수의 정수 시스템 파라미터 재기록 시 버퍼 크기 언더플로(size_t) 및 힙/버퍼 경계 밖 쓰기를 유발할 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

본 이슈는 `CUBRID/CUBRID` `develop` (`b6b1a0b827`) 정적 분석(`CBRD-28952`)에서 소스 검증으로 확인된 동일 모듈/패턴 결함 **2건**을 한 번의 PR 및 리뷰 단위로 묶어 수정하기 위한 번들 Sub-task다.

| # | 모듈 | 대상 함수 | 소스 위치 | 검출 도구 / 규칙 |
| --- | --- | --- | --- | --- |
| 1 | `base` | `hide_password::snprint_password()` | `src/base/hide_password.cpp:715, 716` | CodeQL (`cpp/overflowing-snprintf`) |
| 2 | `base` | `prm_rewrite_int_list()` | `src/base/system_parameter.c:8381` | CodeQL (`cpp/overflowing-snprintf`) |

### 1. hide_password::snprint_password()가 snprintf 반환값을 누적해 버퍼 초과 쓰기가 발생할 수 있다

snprint_password()는 `length += snprintf (msg + length, size - length, ...);` 형태로 반환값을 그대로 누적한다. C 표준의 `snprintf()`는 버퍼가 잘릴 경우 실제 쓴 길이가 아니라 전체 필요 길이를 반환하므로, 한 번 절단이 일어나면 `length >= size`가 되어 다음 `snprintf()` 호출에서 `size - length`가 음수(`size_t`로 거대한 양수)로 변환되고 `msg + length`가 할당 범위를 벗어난다. 호출자 `logddl_set_sql_text()`(`src/base/ddl_log.c:316, 373`)는 패스워드 보정치 `append_pwd_len`(16바이트)을 한 번만 더해 할당하며, `:377, :380`에서 `sql_text[sql_text_len] = '\0'`을 수행한다.

- **대상 함수**: `hide_password::snprint_password()`
- **소스 위치**: `src/base/hide_password.cpp:715, 716` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: CodeQL (`cpp/overflowing-snprintf`)

### 2. prm_rewrite_int_list()가 snprintf 반환값을 누적해 긴 정수 리스트 출력 시 버퍼를 넘어 쓸 수 있다

`prm_rewrite_int_list()` 내부 루프에서 `n = snprintf (s, len, "%d,", int_list[i]); s += n; len -= n;`을 수행한다. 정수 리스트는 최대 `PRM_MAX_INT_LIST_COUNT`(1023)개 원소를 가질 수 있으나(`system_parameter.c:1000`), 호출자(`prm_print`, `sysprm_print_parameters_for_qry_string`, `sysprm_print_parameters_for_ha_repl`, `sysprm_make_default_values`)는 `LINE_MAX`(2048) 또는 잔여 크기를 전달한다. 한 번 `n >= len`으로 잘리면 `s`가 버퍼 끝을 넘고 `len`이 0 이하로 내려가 이후 `snprintf()`에 거대한 `size_t`가 전달된다.

- **대상 함수**: `prm_rewrite_int_list()`
- **소스 위치**: `src/base/system_parameter.c:8381` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: CodeQL (`cpp/overflowing-snprintf`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 항목별 트리거 경로

- **(1) `src/base/hide_password.cpp:715, 716`**: DDL 로그 대상 다중 SQL 문자열에 마스킹할 비밀번호 절이 여러 개 포함되어 할당된 버퍼 크기를 초과할 때 발생한다.
- **(2) `src/base/system_parameter.c:8381`**: 문자열 표현 길이가 출력 버퍼(예: 2048바이트)를 넘는 정수 리스트 시스템 파라미터를 포맷팅할 때 발생한다.

### 정적 분석 재현 명령

- CodeQL: `codeql database create <db> --language=cpp --source-root=. && codeql database analyze <db> --format=sarif-latest`

# [Bug][base] prm_rewrite_int_list()가 snprintf 반환값을 누적해 긴 정수 리스트 출력 시 버퍼를 넘어 쓸 수 있다

**한 줄 요약**: prm_rewrite_int_list()가 snprintf() 절단 시에도 포인터 s와 남은 길이 len을 반환값 그대로 갱신해 버퍼 오버플로를 일으킬 수 있는 결함이다.

## Issue Triage

**이슈 수행 목적**: 정수 리스트 파라미터 직렬화 함수가 버퍼 포화 시 안전하게 중단되도록 수정한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 CodeQL(cpp/overflowing-snprintf)이 src/base/system_parameter.c:8381을 검출했고 호출자의 고정 버퍼 크기와 리스트 상한을 확인했다.

**영향**: 원소가 많은 정수 리스트 파라미터를 출력할 때 스택 버퍼(LINE_MAX 2048바이트 등)를 초과해 메모리를 손상시킬 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`prm_rewrite_int_list()` 내부 루프에서 `n = snprintf (s, len, "%d,", int_list[i]); s += n; len -= n;`을 수행한다. 정수 리스트는 최대 `PRM_MAX_INT_LIST_COUNT`(1023)개 원소를 가질 수 있으나(`system_parameter.c:1000`), 호출자(`prm_print`, `sysprm_print_parameters_for_qry_string`, `sysprm_print_parameters_for_ha_repl`, `sysprm_make_default_values`)는 `LINE_MAX`(2048) 또는 잔여 크기를 전달한다. 한 번 `n >= len`으로 잘리면 `s`가 버퍼 끝을 넘고 `len`이 0 이하로 내려가 이후 `snprintf()`에 거대한 `size_t`가 전달된다.

- **대상 함수**: `prm_rewrite_int_list()`
- **소스 위치**: `src/base/system_parameter.c:8381` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: CodeQL (`cpp/overflowing-snprintf`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

문자열 표현 길이가 출력 버퍼(예: 2048바이트)를 넘는 정수 리스트 시스템 파라미터를 포맷팅할 때 발생한다.

### 정적 분석 재현 명령

- CodeQL: `codeql database create <db> --language=cpp --source-root=. && codeql database analyze <db> --format=sarif-latest`

# [Bug][storage] tde_validate_keys_file()이 sizeof(CUBRID_MAGIC_MAX_LENGTH)로 4바이트만 비교해 잘못된 키 파일을 허용한다

**한 줄 요약**: TDE 마스터 키 파일 매직 헤더 비교 길이에 정수 상수 자체가 아닌 sizeof(CUBRID_MAGIC_MAX_LENGTH)(=4)를 넘겨 앞 4바이트("CUBR")만 검사하는 결함이다.

## Issue Triage

**이슈 수행 목적**: CUBRID_MAGIC_MAX_LENGTH 전체 길이 또는 sizeof(CUBRID_MAGIC_KEYS)를 비교하도록 수정해 키 파일 검증 무결성을 복구한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-Tidy(bugprone-sizeof-expression)가 394행을 검출했고 소스에서 sizeof(25) 오용을 확인했다.

**영향**: "CUBR"로 시작하는 다른 CUBRID 파일(볼륨·로그 등)이나 손상된 키 파일도 유효한 TDE 키 파일로 오인될 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

394행이 `if (memcmp (magic, CUBRID_MAGIC_KEYS, sizeof (CUBRID_MAGIC_MAX_LENGTH)) != 0)`로 작성되어 있다. `CUBRID_MAGIC_MAX_LENGTH`는 정수 매크로(25)이므로 `sizeof(25)`는 `sizeof(int)` = 4바이트만 비교하여 `"CUBR"` 이후 매직 문자열(`"ID/TDE_KEYS"` 등)을 전혀 검증하지 못한다.

- **대상 함수**: `tde_validate_keys_file()`
- **소스 위치**: `src/storage/tde.c:394` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-Tidy (`bugprone-sizeof-expression`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

TDE 마스터 키 파일 위치에 `"CUBR"`로 시작하는 비-키 파일이나 뒷부분이 손상된 키 파일이 있어도 `tde_validate_keys_file()`이 통과한다.

### 정적 분석 재현 명령

- Clang-Tidy: `clang-tidy -p build_preset_debug_gcc -checks='-*,bugprone-*' <source_file>`

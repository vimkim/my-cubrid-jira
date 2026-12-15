# [Bug][broker] shard_metadata_read_key()와 shard_metadata_read_conn()이 정상 반환 경로에서 FILE 핸들을 닫지 않고 누수한다

**한 줄 요약**: 두 샤드 메타데이터 읽기 함수 모두 error_return:에만 fclose(file)가 있고 정상 return 0; 경로에 fclose(file)가 빠져 매 호출 FD가 누수되는 결함이다.

## Issue Triage

**이슈 수행 목적**: shard_metadata_read_key()와 shard_metadata_read_conn()의 정상 반환 경로에 fclose(file)를 추가해 파일 디스크립터 누수를 막는다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(unix.Stream)가 248행과 337행을 검출했고 두 함수의 정상/오류 반환 경로를 확인했다.

**영향**: 샤드 키/연결 메타데이터를 반복 조회·재적재할 경우 프로세스 FD가 고갈될 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`shard_metadata_read_key()`는 `fopen(path, "r")`로 연 `file`을 루프 파싱 후 248행 `return 0;`으로 반환하면서 `fclose(file)`을 호출하지 않는다(`fclose(file)`은 253행 `error_return:`에만 존재). 같은 파일 `shard_metadata_read_conn()`(278행 `fopen`, 337행 `return 0;`, 342행 `error_return:`)도 동일하게 정상 반환 경로에서 `fclose(file)`이 누락되어 있다.

- **대상 함수**: `shard_metadata_read_key(), shard_metadata_read_conn()`
- **소스 위치**: `src/broker/shard_metadata.c:248, 337` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`unix.Stream`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

`shard_metadata_read_key()` 또는 `shard_metadata_read_conn()`이 정상적으로 파일을 읽고 반환할 때마다 열린 `FILE *` 및 FD가 1개씩 누수된다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

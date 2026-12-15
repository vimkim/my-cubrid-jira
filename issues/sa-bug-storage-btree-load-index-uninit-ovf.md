# [Bug][storage] btree_load_index()의 초기 오류 경로에서 미초기화 load_args->ovf_dir_entries를 해제한다

**한 줄 요약**: load_args_info 구조체의 ovf_dir_entries만 1601행까지 미초기화로 남아, 1504~1594행 조기 goto error 시 쓰레기 포인터에 free_and_init()을 호출하는 결함이다.

## Issue Triage

**이슈 수행 목적**: 함수 시작 초기화 블록(1356~1382행)에 load_args->ovf_dir_entries = NULL 초기화를 추가한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.CallAndMessage)가 1867행을 검출했고 1356~1601행 초기화 누락을 확인했다.

**영향**: 인덱스 생성 초반에 필터/함수 인덱스 언팩, 파일 생성 또는 할당이 실패하면 정리 경로에서 크래시한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`load_args`는 초기화되지 않은 지역 변수 `load_args_info`를 가리킨다. 1356~1382행에서 `error:` 정리 블록이 사용하는 포인터들을 명시적으로 초기화하지만 `load_args->ovf_dir_entries`만 빠져 1601행에서야 `NULL`이 대입된다. 1504, 1525, 1553, 1559, 1585, 1594행 등에서 `goto error;`하면 1867행 `free_and_init (load_args->ovf_dir_entries);`가 쓰레기 포인터를 해제한다.

- **대상 함수**: `btree_load_index()`
- **소스 위치**: `src/storage/btree_load.c:1867` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.CallAndMessage`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

`btree_load_index()`에서 1601행 도달 전 오류로 `goto error`를 탈 때 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

# [Bug][base] area_alloc_blockset()에서 memset 크기 이중 sizeof로 items 배열이 8바이트만 초기화된다

**한 줄 요약**: area_alloc_blockset()이 memset 크기에 sizeof(sizeof(...))를 전달해 포인터 배열 256개 중 첫 원소(8바이트)만 0으로 초기화되는 결함이다.

## Issue Triage

**이슈 수행 목적**: 새로 할당한 AREA_BLOCKSET_LIST의 items[0..255] 전체가 의도대로 0으로 초기화되도록 수정한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 CodeQL(cpp/suspicious-call-to-memset)과 Clang-Tidy(bugprone-sizeof-expression)가 동일 지점을 중복 검출했고 소스에서 이중 sizeof를 확인했다.

**영향**: items[1..255]에 힙 쓰레기 포인터가 남아 블록셋 탐색·해제 시 미초기화 포인터 역참조 및 크래시 위험이 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

area_alloc_blockset()에서 new_blockset->items를 0으로 초기화할 때 `memset ((void *) new_blockset->items, 0, sizeof (sizeof (AREA_BLOCK *) * AREA_BLOCKSET_SIZE));`로 작성되어 있다. 바깥쪽 `sizeof`가 안쪽 곱셈 결과의 타입 크기(`sizeof(size_t)` = 8바이트)만 반환하므로 `256 * sizeof(AREA_BLOCK *)`(2048바이트) 대신 첫 8바이트만 초기화된다.

- **대상 함수**: `area_alloc_blockset()`
- **소스 위치**: `src/base/area_alloc.c:347` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: CodeQL, Clang-Tidy (`cpp/suspicious-call-to-memset, bugprone-sizeof-expression`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

area_alloc_blockset()이 호출되어 새 AREA_BLOCKSET_LIST를 할당한 뒤 items[1..255]를 참조하는 모든 경로에서 미초기화 힙 메모리를 읽는다.

### 정적 분석 재현 명령

- CodeQL: `codeql database create <db> --language=cpp --source-root=. && codeql database analyze <db> --format=sarif-latest`
- Clang-Tidy: `clang-tidy -p build_preset_debug_gcc -checks='-*,bugprone-*' <source_file>`

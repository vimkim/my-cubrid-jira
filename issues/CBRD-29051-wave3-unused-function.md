# [Build] -Wno-unused-function 억제 제거 및 미사용 정적 함수 정리

**한 줄 요약**: 상위 [CBRD-28961](https://jira.cubrid.org/browse/CBRD-28961) 의 3단계로, 생성 문법/렉서(`csql_grammar.y`, `csql_lexer.l`)와 엔진 전역의 `-Wunused-function` 경고를 해소하고 `-Wno-unused-function` 억제를 제거하는 Sub-task다.

## Issue Triage

**이슈 수행 목적**: `storage`, `query`, `parser`, `optimizer`, `object`, `transaction`, `base`, `communication`, `session`, `executables` 및 Flex/Bison 생성 코드에 남아 있는 미사용 정적 함수를 정리해 `-Wno-unused-function` 플래그를 제거한다.

**이슈 수행 이유**: Wave 2에서 분해된 `-Wno-unused-function` 아래 약 190~225건의 미사용 정적 함수와 생성 렉서/문법 경고가 가려져 있다. 더 이상 호출되지 않는 레거시 static 함수나 잘못된 `#if` 가드(`SERVER_MODE`, `SA_MODE`, `CUBRID_DEBUG`, `!NDEBUG`, `ENABLE_UNUSED_FUNCTION` 등)가 빌드 설정별로 죽은 코드를 남기고 있다.

**영향**: 죽은 정적 함수 및 잘못된 조건부 컴파일 가드를 정리해 코드 가독성과 유지보수성을 개선하며, 향후 미사용 `static` 함수가 남아 있는 변경을 `-Werror` 로 조기에 잡아낸다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 생성 파서/렉서(`csql_grammar.y`, `csql_lexer.l`) 처리 방식과 모듈별 분할 커밋/PR 단위 및 삭제 vs `#if` 가드 기준을 확정한다.

---

## Description

상위 [CBRD-28961](https://jira.cubrid.org/browse/CBRD-28961) 의 Wave 3 범위에 해당하는 작업이다.

### 작업 범위

1. **Flex/Bison 생성 파서·렉서 경고 해소**
   - `csql_lexer.l` 의 `%option nounput`, `%option noyywrap` 등 생성 코드에서 발생하는 `-Wunused-function` 경고 정리.
   - `csql_grammar.y` 및 관련 생성 파일의 미사용 static 함수 정리.
2. **엔진 모듈별 미사용 static 함수 정리**
   - `src/storage`, `src/query`, `src/parser`, `src/optimizer`, `src/object`, `src/transaction`, `src/base`, `src/communication`, `src/session`, `src/executables`, `src/broker`, `src/compat`, `src/loaddb`, `src/method`, `src/sp`, `src/thread` 에서 노출되는 `-Wunused-function` 정리.
   - 완전히 호출처가 없는 레거시 함수는 제거하고, `SERVER_MODE` / `SA_MODE` / `CS_MODE` / `CUBRID_DEBUG` / `NDEBUG` / `WINDOWS` 조건부 빌드에서만 쓰이는 함수는 호출 조건과 일치하는 `#if` 가드를 맞춘다.
3. **컴파일러 플래그 제거**
   - `CMakeLists.txt` 에서 `-Wno-unused-function` 제거 (`Debug` 및 `RelWithDebInfo`/`Release` `-Werror` 검증).

### Acceptance Criteria

- `CMakeLists.txt` 에서 `-Wno-unused-function` 이 제거된다.
- GCC 11.5 / GCC 16.2 / Clang 22.1 / Clang 23.1 (`Release` `-Werror` 및 `Debug`, `SERVER_MODE`/`SA_MODE`/`CS_MODE` 타겟 전체)에서 `-Wunused-function` 0건으로 빌드된다.
- CUBRID `gha-ci` 및 `ctest` 가 통과한다.

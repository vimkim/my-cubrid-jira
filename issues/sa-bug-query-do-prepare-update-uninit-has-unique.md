# [Bug][query] do_prepare_update()가 remote_server_name 경로에서 미초기화 has_unique 값을 대입한다

**한 줄 요약**: 원격(dblink) 테이블 UPDATE 준비 시 제약 조건 검사를 건너뛰면서 미초기화 지역 변수 has_unique를 statement->info.update.has_unique에 대입하는 결함이다.

## Issue Triage

**이슈 수행 목적**: has_unique 선언 시 기본값(0/false)으로 초기화해 원격 UPDATE 경로의 미초기화 값 읽기를 제거한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.uninitialized.Assign)가 10970행을 검출했고 remote_server_name 분기 구조를 확인했다.

**영향**: dblink 원격 서버 테이블 UPDATE 시 스택 쓰레기 값에 따라 has_unique 플래그가 비결정적으로 설정될 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

10851행에서 `int has_unique;`를 초기화 없이 선언한다. 10955행에서 `statement->info.update.spec->info.spec.remote_server_name != NULL`이면 `update_check_for_constraints(..., &has_unique, ...)` 호출을 건너뛰고, 10970행에서 `statement->info.update.has_unique = (bool) has_unique;`를 실행해 미초기화 스택 값을 읽는다.

- **대상 함수**: `do_prepare_update()`
- **소스 위치**: `src/query/execute_statement.c:10970` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.uninitialized.Assign`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

dblink 원격 서버 테이블을 대상으로 하는 `UPDATE` 문을 준비(`do_prepare_update`)할 때 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

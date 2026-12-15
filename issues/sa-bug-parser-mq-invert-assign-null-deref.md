# [Bug][parser] view_transform.c:10184에서 column_prev == NULL인 첫 열 처리 후 (*column_prev)->next를 무조건 역참조한다

**한 줄 요약**: 뷰 갱신 열 역변환 루프에서 첫 열이 비가역적일 때 column_prev == NULL인 else 분기를 탄 뒤 바깥에서 *column_prev를 역참조해 크래시하는 결함이다.

## Issue Triage

**이슈 수행 목적**: else 분기를 탄 뒤에도 column_prev가 NULL일 때 (*column_prev)->next를 역참조하지 않도록 루프 포인터 갱신을 분리한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.NullDereference)가 10184행을 검출했고 소스의 제어 흐름 오류를 직접 확인했다.

**영향**: 첫 번째 열 할당이 역변환 불가인 뷰 UPDATE 실행 시 즉시 NULL 포인터 역참조 세그폴트가 발생한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`inverted == NULL`일 때 10172행은 `if (column_prev != NULL) { ... } else { head = &column_next; }`로 분기하지만, 10184행 `column = &((*column_prev)->next);`는 `if/else` 바깥에 놓여 있어 `column_prev == NULL`인 `else` 경로에서도 무조건 실행된다.

- **대상 함수**: `mq_invert_assign_to_view() (view_transform.c:10172-10184)`
- **소스 위치**: `src/parser/view_transform.c:10184` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.NullDereference`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

첫 번째 대입 열(`column_prev == NULL`)에서 `pt_invert()`가 NULL을 반환하는 뷰 갱신 질의가 10177행 `else` 분기로 진입하면 10184행에서 즉시 크래시한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

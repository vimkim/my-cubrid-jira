# [Bug][object] classobj_make_descriptor() 실패 시 classobj_free_descriptor()가 미초기화 desc->name/valid를 해제한다

**한 줄 요약**: classobj_make_descriptor()가 malloc() 후 name/valid 필드를 초기화하기 전에 할당 실패 시 classobj_free_descriptor()를 호출해 쓰레기 포인터를 해제하는 결함이다.

## Issue Triage

**이슈 수행 목적**: malloc 직후 desc의 포인터 필드를 0으로 초기화해 실패 정리 경로의 미초기화 해제를 방지한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.UndefinedBinaryOperatorResult)가 8080행과 8085행을 검출했고 소스 대조로 확인했다.

**영향**: SM_DESCRIPTOR 생성 중 OOM 발생 시 정리 함수가 미초기화 포인터를 free_and_init / ml_ext_free에 넘겨 크래시한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`classobj_make_descriptor()` 8111행에서 `desc`를 `malloc`으로 할당한 뒤 `desc->valid`는 8161행까지 초기화하지 않고 `desc->name`도 `comp == NULL`이면 초기화되지 않는다. 8139행(`classobj_make_desclist` 실패) 또는 8149행(`SM_VALIDATION` `malloc` 실패)에서 `classobj_free_descriptor(desc)`를 호출하면, 8080행(`desc->name != NULL`)과 8085행(`desc->valid != NULL`)이 미초기화 메모리를 검사해 잘못된 주소를 해제한다.

- **대상 함수**: `classobj_free_descriptor(), classobj_make_descriptor()`
- **소스 위치**: `src/object/class_object.c:8080, 8085` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.UndefinedBinaryOperatorResult`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

`classobj_make_descriptor()` 수행 중 `classobj_make_desclist` 또는 `SM_VALIDATION` 할당이 실패할 때 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

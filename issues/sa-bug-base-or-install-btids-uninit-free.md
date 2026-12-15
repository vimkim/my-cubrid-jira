# [Bug][base] or_install_btids_filter_pred()와 or_install_btids_function_info()가 strdup 실패 경로에서 미초기화 포인터를 해제한다

**한 줄 요약**: malloc()으로 할당한 구조체의 스트림 포인터를 초기화하지 않은 채 strdup() 실패 시 정리 블록으로 점프해 쓰레기 포인터를 free()하는 결함이다.

## Issue Triage

**이슈 수행 목적**: 오류 정리 블록에서 참조하는 모든 포인터 필드를 할당 직후 NULL로 초기화하도록 수정한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.uninitialized.Branch)가 1878행과 4288행을 검출했고 소스에서 동일 패턴의 미초기화 해제 결함을 확인했다.

**영향**: OOM 등으로 strdup()이 실패하면 정리 경로에서 미초기화된 포인터에 free_and_init()을 호출해 힙 손상 및 크래시가 발생한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

1838행(`or_install_btids_filter_pred`)에서 `malloc (sizeof (OR_PREDICATE))`로 할당한 `filter_predicate->pred_stream`을 초기화하지 않은 상태에서 1846행 `strdup`이 실패하면 `err:`(1878행)로 이동해 `if (filter_predicate->pred_stream)` 분기 후 `free_and_init`을 호출한다. 같은 파일 4238행(`or_install_btids_function_info`)에서도 `fi_info->expr_stream`을 초기화하지 않아 4245행 `strdup` 실패 시 4288행에서 미초기화 포인터를 검사·해제한다.

- **대상 함수**: `or_install_btids_filter_pred(), or_install_btids_function_info()`
- **소스 위치**: `src/base/object_representation_sr.c:1878, 4288` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.uninitialized.Branch`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

필터 인덱스 또는 함수 인덱스 설치 중 `strdup`이 메모리 부족으로 NULL을 반환할 때 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

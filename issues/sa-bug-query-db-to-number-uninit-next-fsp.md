# [Bug][query] db_to_number()가 N_END 공백 스킵 후 미초기화 next_fsp를 역참조한다

**한 줄 요약**: TO_NUMBER 평가 루프에서 get_number_token()이 N_END 시 next_fsp를 채우지 않는데, 잔여 공백 소비로 cs == last_cs가 되면 루프를 빠져나가 미초기화 next_fsp를 역참조하는 결함이다.

## Issue Triage

**이슈 수행 목적**: next_fsp를 NULL/초기화하고 N_END 경로에서 next_fsp가 비갱신 상태일 때 대입·역참조를 건너뛰도록 수정한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.uninitialized.Assign)가 16863행을 검출했고 case N_END 제어 흐름을 확인했다.

**영향**: 특정 공백/포맷 조합의 TO_NUMBER() 호출 시 쓰레기 포인터 역참조로 세그폴트가 발생할 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`char *next_fsp;`는 초기화되지 않은 상태다. `while (cs < last_cs)`(16784행) 안에서 `format_str_ptr == last_format`이면 `get_number_token`이 `*next_fsp`를 쓰지 않고 `N_END`를 반환한다. `case N_END:`(16844행)에서 `cs`의 후행 `WHITE_CHARS`를 소비해 `cs == last_cs`가 되면 `break` 후 16863행 `format_str_ptr = next_fsp;`를 실행하고 16866행에서 `*format_str_ptr`을 역참조한다.

- **대상 함수**: `db_to_number()`
- **소스 위치**: `src/query/string_opfunc.c:16863` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.uninitialized.Assign`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

포맷 문자열 끝에 도달한 뒤 입력 문자열에 후행 공백 문자가 남아 있는 `TO_NUMBER()` 호출에서 `N_END` 분기가 `break`로 빠질 때 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

# [Bug][cm_common] nv_read_from_file()이 개행 없는 마지막 줄에서 NULL + 1 포인터 연산(UB)을 수행한다

**한 줄 요약**: strchr(p, '\n')가 NULL을 반환해 end = 1을 설정한 뒤에도 루프 끝에서 p = next + 1(NULL + 1)을 무조건 평가하는 C 미정의 동작 결함이다.

## Issue Triage

**이슈 수행 목적**: next == NULL일 때 next + 1 포인터 산술을 건너뛰어 UB를 제거한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.NullPointerArithm)가 421행을 검출했고 403~421행 루프를 확인했다.

**영향**: 개행으로 끝나지 않는 설정 파일의 마지막 줄을 읽을 때마다 매번 포인터 산술 UB(NULL + 1)가 실행된다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

403~407행에서 `next = strchr (p, '\n'); if (next == NULL) end = 1;`을 설정하고도 루프 본문 끝 421행에서 조건 없이 `p = next + 1;`을 계산한다.

- **대상 함수**: `nv_read_from_file()`
- **소스 위치**: `src/cm_common/cm_nameval.c:421` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.NullPointerArithm`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

마지막 줄에 개행 문자가 없는 name-value 파일을 `nv_read_from_file()`로 파싱할 때 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

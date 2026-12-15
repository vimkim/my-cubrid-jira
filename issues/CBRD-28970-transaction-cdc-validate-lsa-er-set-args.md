# [Bug][transaction] cdc_validate_lsa()의 er_set() 호출 3곳이 인자 개수 2를 빠뜨려 pageid 절단 및 가변인자 손상이 발생한다

**한 줄 요약**: ER_CDC_INVALID_LOG_LSA 오류 설정 3곳에서 num_args 인자(2)를 누락해 48비트 pageid가 int num_args로 들어가고 va_arg가 어긋나는 결함이다.

## Issue Triage

**이슈 수행 목적**: cdc_validate_lsa()의 er_set() 호출 3곳에 num_args 인자 2를 추가해 정상 오류 메시지를 출력하고 가변인자 UB를 제거한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 CodeQL(cpp/implicit-bitfield-downcast)이 17308, 17314, 17356행을 모두 검출했고 flashback.c:958 정상 호출과 대조해 확인했다.

**영향**: CDC LSA 검증 실패 시 pageid 값에 따라 er_set()가 임의 개수의 인자를 스택/레지스터에서 읽어 크래시하거나 잘못된 오류 메시지를 만든다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`cdc_validate_lsa()`의 17308, 17314, 17356행은 `er_set (ER_ERROR_SEVERITY, ARG_FILE_LINE, ER_CDC_INVALID_LOG_LSA, LSA_AS_ARGS (lsa));`를 호출해 4번째 매개변수인 `int num_args`(값 `2`)를 빠뜨렸다. `LSA_AS_ARGS(lsa)`가 `(long long int) lsa->pageid, (int) lsa->offset`으로 확장되므로 `pageid`가 `int num_args`로 절단 전달되고 실제 `va_arg`는 인자 1개만 남아(메시지 1290은 2개 기대) 범위 밖 가변인자를 읽는다.

- **대상 함수**: `cdc_validate_lsa()`
- **소스 위치**: `src/transaction/log_manager.c:17308, 17314, 17356` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: CodeQL (`cpp/implicit-bitfield-downcast`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

CDC LSA 유효성 검사(`cdc_validate_lsa()`)가 NULL LSA, `LOGPAGEID_MAX` 초과, 또는 레코드 미발견으로 실패할 때 발생한다.

### 정적 분석 재현 명령

- CodeQL: `codeql database create <db> --language=cpp --source-root=. && codeql database analyze <db> --format=sarif-latest`

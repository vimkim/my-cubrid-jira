# [Bug][base] cfg_create_host_list()에서 host_count가 0일 때 full_host_list 앞 1바이트를 역참조한다

**한 줄 요약**: cfg_create_host_list()가 추출된 호스트가 없을 때도 host_ptr--를 수행해 할당 버퍼 앞 1바이트(full_host_list[-1])를 읽고 조건부로 덮어쓰는 결함이다.

## Issue Triage

**이슈 수행 목적**: host_count == 0일 때 버퍼 앞 경계를 역참조하지 않도록 경계 조건을 수정한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.UndefinedBinaryOperatorResult)가 1528행을 검출했고 소스 대조로 언더런을 확인했다.

**영향**: 구분자만 있거나 유효 호스트 길이가 0인 호스트 목록 입력 시 힙 버퍼 앞 1바이트 OOB 읽기 및 조건 일치 시 1바이트 OOB 쓰기가 발생한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`cfg_create_host_list()`에서 `host_ptr`은 `full_host_list` 시작 주소를 가리킨다. `include_local_host == false`이고 `primary_host_name` 또는 `PRM_ID_CFG_DB_HOSTS`에서 추출된 호스트가 하나도 없으면 `host_count == 0`인 채 1527행 `host_ptr--;`이 실행되어 `full_host_list - 1`을 가리키고, 1528행 `if (*host_ptr == CFG_HOST_SEPARATOR)`에서 힙 버퍼 앞 1바이트를 읽는다(우연히 구분자와 같으면 1530행에서 해당 위치에 `'\0'`까지 기록한다).

- **대상 함수**: `cfg_create_host_list()`
- **소스 위치**: `src/base/databases_file.c:1528` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.UndefinedBinaryOperatorResult`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

`include_local_host == false` 조건에서 구분자/공백 등으로 인해 `cfg_pop_host`가 `host_length == 0`만 반환하도록 호출하면 `host_ptr`이 0바이트 진행된 뒤 1바이트 후퇴한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

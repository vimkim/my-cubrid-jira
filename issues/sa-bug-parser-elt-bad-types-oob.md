# [Bug][parser] pt_eval_function_type_aggregate()의 F_ELT 분기에서 switch break가 for 루프를 빠져나가지 못해 bad_types[4] 스택 버퍼를 넘어 쓴다

**한 줄 요약**: ELT() 타입 검사 루프에서 bad_types[4]가 찼을 때 break가 바깥 for가 아닌 내부 switch만 탈출해 5번째 미지원 타입부터 스택 OOB 쓰기가 발생하는 결함이다.

## Issue Triage

**이슈 수행 목적**: bad_types 배열 상한 도달 시 바깥 for 루프를 탈출하거나 인덱스를 방어해 스택 버퍼 오버플로를 막는다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Cppcheck(arrayIndexOutOfBoundsCond)가 1740행을 검출했고 SQL 실행으로 즉시 재현 가능한 구조임을 확인했다.

**영향**: ELT()에 서로 다른 미지원 타입 5개 이상을 넘기는 SQL 질의만으로 스택 버퍼 오버플로 및 서버/클라이언트 크래시를 유발할 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

`case F_ELT:` 내부 1687행의 `for (int i = 0; i < DIM (has_arg_type); i++)` 루프 안에 `switch (PT_TYPE_MIN + i)`가 있고, `default:`(1728행)에서 `PT_TYPE_ENUM bad_types[4]`에 `bad_types[num_bad++] = ...`(1740행)로 기록한 뒤 1742행에서 `if (num_bad == DIM (bad_types)) { break; }`를 실행한다. 이 `break`는 `for` 루프가 아니라 `switch` 문만 빠져나가므로 루프가 계속 돌며 5번째 미지원 타입부터 `bad_types[4]` 이후 스택을 덮어쓴다.

- **대상 함수**: `pt_eval_function_type_aggregate()`
- **소스 위치**: `src/parser/func_type.cpp:1740` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Cppcheck (`arrayIndexOutOfBoundsCond`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

서로 다른 미지원 타입 5종 이상(예: SET, MULTISET, SEQUENCE, BIT, VARBIT 등)을 인자로 넘긴 `SELECT ELT(1, ...)` 질의를 파싱/타입 평가할 때 즉시 재현된다.

### 정적 분석 재현 명령

- Cppcheck: `cppcheck --project=compile_commands.json --enable=warning,performance,portability --xml <source_file>`

# [Bug][broker] broker의 send_error_to_driver()와 restart_appl_server()가 미초기화 스택 변수(driver_info, old_pid)를 읽는다

**한 줄 요약**: 'X' 취소 패킷 처리 시 driver_info 일부 바이트를 초기화하지 않고 CAS_MAKE_PROTO_VER을 계산하며, 빈 PID 파일 시 fscanf 반환값을 확인하지 않고 old_pid를 사용하는 결함이다.

## Issue Triage

**이슈 수행 목적**: driver_info 스택 배열 0 초기화 및 fscanf() 반환값 검증을 추가해 미초기화 스택 읽기를 제거한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(core.UndefinedBinaryOperatorResult, core.CallAndMessage)가 756, 1758행을 검출했고 소스를 확인했다.

**영향**: 비표준 취소 패킷 처리 시 미초기화 프로토콜 버전 바이트가 포함되고, 빈/손상 PID 파일 시 쓰레기 PID를 kill/조회할 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

(1) 1050~1054행 `'X'` 취소 요청 처리에서 `char driver_info[SRV_CON_CLIENT_INFO_SIZE];`를 초기화 없이 두 바이트만 채워 `send_error_to_driver()`로 넘기므로, `CAS_PROTO_INDICATOR` 비트가 꺼진 경우 756행 `CAS_MAKE_PROTO_VER(driver_info)`가 미초기화 `MAJOR/MINOR/PATCH` 바이트를 OR 연산한다. (2) 1748~1758행 `restart_appl_server()`는 `int old_pid;`를 초기화하지 않고 `fscanf(fp, "%d", &old_pid)` 반환값을 확인하지 않아, PID 파일이 비었거나 숫자가 아니면 1758행 `getsize(old_pid)`에 쓰레기 PID가 전달된다.

- **대상 함수**: `send_error_to_driver(), restart_appl_server()`
- **소스 위치**: `src/broker/broker.c:756, 1758` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.UndefinedBinaryOperatorResult, core.CallAndMessage`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

(1) `cas_req_header[2]`에 `CAS_PROTO_INDICATOR`가 없는 `'X'` 취소 패킷 수신, (2) `as_info_p->psize <= 1`이고 PID 파일이 비어 있거나 손상된 경우 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

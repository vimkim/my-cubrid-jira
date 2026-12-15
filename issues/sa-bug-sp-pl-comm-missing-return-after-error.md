# [Bug][sp] pl_connect_server_uds()와 pl_open_tcp_client()가 소켓·호스트 해석 실패 후 반환하지 않고 진행해 크래시한다

**한 줄 요약**: UDS socket() 실패 시 -1로 connect()를 호출하고, TCP gethostbyname_uhost() NULL 반환 시 반환하지 않고 hp->h_addr을 역참조하는 결함이다.

## Issue Triage

**이슈 수행 목적**: 두 함수의 실패 분기에서 즉시 반환하도록 수정해 INVALID_SOCKET 호출과 NULL 역참조 세그폴트를 방지한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA(unix.StdCLibraryFunctions, core.NullDereference)가 272, 331행을 검출했고 소스를 확인했다.

**영향**: FD 고갈/권한 오류나 PL 서버 호스트 이름 해석 실패 시 정상 오류 반환 대신 즉시 세그폴트 또는 잘못된 connect(-1)가 발생한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

(1) `pl_connect_server_uds()`(262~272행)는 `socket(AF_UNIX, ...)` 실패 시 `out = INVALID_SOCKET;`만 설정하고 `return`하지 않아 `sockfd == -1`인 채 272행 `connect()`를 호출한다. (2) `pl_open_tcp_client()`(325~331행)는 `gethostbyname_uhost(server_host)`가 `NULL`을 반환하면 오류 설정과 `out = INVALID_SOCKET`만 수행한 뒤 `return`하지 않아 331행 `memcpy(..., hp->h_addr, hp->h_length)`에서 즉시 NULL을 역참조한다.

- **대상 함수**: `pl_connect_server_uds(), pl_open_tcp_client()`
- **소스 위치**: `src/sp/pl_comm.c:272, 331` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`unix.StdCLibraryFunctions, core.NullDereference`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 트리거 경로

`socket(AF_UNIX, ...)` 실패 또는 해석 불가능한 `server_host`로 `pl_open_tcp_client()`가 호출될 때 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

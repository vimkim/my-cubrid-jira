# [Bug][util/sp] cm_common·loaddb·sp 오류·경계 경로 UB 및 누락 반환 4건 수정

**한 줄 요약**: cm_common, loaddb, sp 모듈의 파일 파싱·/proc 통계·소켓 연결 실패 경로에서 발생하는 NULL + 1 포인터 연산(UB), 미초기화 합산, 오류 후 반환 누락 4건을 묶어 수정한다.

## Issue Triage

**이슈 수행 목적**: 개행/콤마 없는 마지막 토큰 처리 시 NULL + 1 UB 제거, /proc 읽기 실패 시 초기값 보장, SP 소켓/호스트 해석 실패 시 조기 반환을 추가한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA가 src/cm_common/, src/loaddb/, src/sp/에서 검출한 소규모 경계/오류 처리 결함 4건을 공통 유틸·통신 정비 단위로 묶었다.

**영향**: 개행 없는 마지막 name-val/메타데이터 처리 시 UB, /proc 누락 시 오염된 통계 계산, PL 서버 소켓/호스트 실패 시 잘못된 connect(-1) 및 NULL 역참조 크래시가 발생한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

본 이슈는 `CUBRID/CUBRID` `develop` (`b6b1a0b827`) 정적 분석(`CBRD-28952`)에서 소스 검증으로 확인된 동일 모듈/패턴 결함 **4건**을 한 번의 PR 및 리뷰 단위로 묶어 수정하기 위한 번들 Sub-task다.

| # | 모듈 | 대상 함수 | 소스 위치 | 검출 도구 / 규칙 |
| --- | --- | --- | --- | --- |
| 1 | `cm_common` | `cm_get_proc_stat(), cm_get_host_stat()` | `src/cm_common/cm_mem_cpu_stat.c:828, 930` | Clang-SA (`core.UndefinedBinaryOperatorResult`) |
| 2 | `cm_common` | `nv_read_from_file()` | `src/cm_common/cm_nameval.c:421` | Clang-SA (`core.NullPointerArithm`) |
| 3 | `loaddb` | `ldr_compare_table_meta()` | `src/loaddb/load_db.c:507` | Clang-SA (`core.NullPointerArithm`) |
| 4 | `sp` | `pl_connect_server_uds(), pl_open_tcp_client()` | `src/sp/pl_comm.c:272, 331` | Clang-SA (`unix.StdCLibraryFunctions, core.NullDereference`) |

### 1. cm_get_proc_stat()과 cm_get_host_stat()이 /proc 읽기 실패·누락 시 미초기화 변수로 통계를 계산한다

`cm_get_proc_stat()` 799~800행의 `vmem_pages`, `rmem_pages`가 미초기화 상태에서 827행 `fscanf(memfp, "%lu%lu", ...)` 반환값을 확인하지 않아 읽기 실패 시 828~829행이 쓰레기 값을 곱한다. `cm_get_host_stat()` 843~844행의 `buffers`, `cached`도 미초기화이고 `n_memitem` 카운트에서 빠져 있어 `/proc/meminfo`에 `Buffers:`나 `Cached:`가 없으면 930행 `stat->mem_physical_free += (buffers + cached);`가 미초기화 값을 더한다.

- **대상 함수**: `cm_get_proc_stat(), cm_get_host_stat()`
- **소스 위치**: `src/cm_common/cm_mem_cpu_stat.c:828, 930` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.UndefinedBinaryOperatorResult`)

### 2. nv_read_from_file()이 개행 없는 마지막 줄에서 NULL + 1 포인터 연산(UB)을 수행한다

403~407행에서 `next = strchr (p, '\n'); if (next == NULL) end = 1;`을 설정하고도 루프 본문 끝 421행에서 조건 없이 `p = next + 1;`을 계산한다.

- **대상 함수**: `nv_read_from_file()`
- **소스 위치**: `src/cm_common/cm_nameval.c:421` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.NullPointerArithm`)

### 3. ldr_compare_table_meta()가 마지막 속성 처리 시 NULL + 1 포인터 연산(UB)을 수행한다

494행에서 `comma = strchr (p, ',');`가 마지막 속성에서 `NULL`이 되는데, 507행의 `for` 증감식 `p = comma + 1`이 조건식(`comma`) 검사보다 먼저 `NULL + 1`을 평가한다.

- **대상 함수**: `ldr_compare_table_meta()`
- **소스 위치**: `src/loaddb/load_db.c:507` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.NullPointerArithm`)

### 4. pl_connect_server_uds()와 pl_open_tcp_client()가 소켓·호스트 해석 실패 후 반환하지 않고 진행해 크래시한다

(1) `pl_connect_server_uds()`(262~272행)는 `socket(AF_UNIX, ...)` 실패 시 `out = INVALID_SOCKET;`만 설정하고 `return`하지 않아 `sockfd == -1`인 채 272행 `connect()`를 호출한다. (2) `pl_open_tcp_client()`(325~331행)는 `gethostbyname_uhost(server_host)`가 `NULL`을 반환하면 오류 설정과 `out = INVALID_SOCKET`만 수행한 뒤 `return`하지 않아 331행 `memcpy(..., hp->h_addr, hp->h_length)`에서 즉시 NULL을 역참조한다.

- **대상 함수**: `pl_connect_server_uds(), pl_open_tcp_client()`
- **소스 위치**: `src/sp/pl_comm.c:272, 331` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`unix.StdCLibraryFunctions, core.NullDereference`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 항목별 트리거 경로

- **(1) `src/cm_common/cm_mem_cpu_stat.c:828, 930`**: 대상 프로세스가 `fopen`~`fscanf` 사이 종료되거나 `/proc/meminfo`에 `Buffers`/`Cached` 항목이 없는 환경에서 발생한다.
- **(2) `src/cm_common/cm_nameval.c:421`**: 마지막 줄에 개행 문자가 없는 name-value 파일을 `nv_read_from_file()`로 파싱할 때 발생한다.
- **(3) `src/loaddb/load_db.c:507`**: 유효한 속성 목록에 대해 `ldr_compare_table_meta()`가 실행되어 마지막 속성을 처리할 때 항상 발생한다.
- **(4) `src/sp/pl_comm.c:272, 331`**: `socket(AF_UNIX, ...)` 실패 또는 해석 불가능한 `server_host`로 `pl_open_tcp_client()`가 호출될 때 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`

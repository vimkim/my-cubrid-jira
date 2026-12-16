# [Bug][engine] 경고 억제 제거 중 발견된 미등록 실결함 4건 수정

**한 줄 요약**: 상위 [CBRD-28961](https://jira.cubrid.org/browse/CBRD-28961) 에서 컴파일러 경고 억제(`-Wno-unused`)를 제거하던 중 드러난 미사용 변수·미사용 반환값 4건을 점검해, 아직 JIRA에 등록되지 않은 실제 논리·오류전파 결함 4건을 한 번의 수정 단위로 묶어 해결하는 Sub-task다.

## Issue Triage

**이슈 수행 목적**: 복구 로그 스캔 위치 계산 누락, 집합 도메인 타입명 선택 정렬 비교 오식, 임시 파일 해제 오류 반환 누락, CAS 헤더 전송 오류 반환 누락 등 4건의 실제 결함을 수정한다.

**이슈 수행 이유**: `-Wno-unused-but-set-variable`, `-Wno-unused-variable` 경고를 활성화하는 과정에서 변수값이 대입되지만 실제 계산·비교·반환에 쓰이지 않는 5개 결함 후보를 확인했다. 기존 `CBRD-28952` (`[EPIC] CUBRID Static Analysis`) 및 JIRA 검색 대조 결과 `src/storage/page_buffer.c` 의 `pgbuf_rv_dealloc_undo_compensate()` 미초기화 `VPID` 로깅 결함은 이미 [CBRD-27265](https://jira.cubrid.org/browse/CBRD-27265) (`Confirmed`)로 추적 중이므로 제외하고, 미등록 4건을 `develop` (`264aad6038`) 소스 기준으로 검증해 본 Sub-task에 등록한다.

**영향**: 미사용 변수 경고 제거 작업에서 드러난 이 4건은 단순 불필요 변수가 아니라 실제 런타임 동작을 왜곡하거나 I/O·해제 오류를 삼키는 결함이다. 조건에 따라 복구 시 다음 로그 레코드 위치 오계산, 3개 이상 복합 집합 타입 설명 문자열 정렬 오류, 임시 파일 해제 실패 미전파, CAS 프록시 핸드셰이크 헤더 전송 오류 미감지가 발생할 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다. (각 항목은 `CBRD-28961` PoC에서 컴파일·회귀 검증용 수정 후보를 확인했으며, 최종 수정 형태와 단위·회귀 테스트 추가 여부는 ANALYSIS에서 결정한다.)

---

## Description

본 이슈는 상위 [CBRD-28961](https://jira.cubrid.org/browse/CBRD-28961) (`[Epic] CUBRID remove warning flags`) 작업 중 `-Wno-unused` 계열 억제를 해제했을 때 드러난 실제 코드 결함 4건을 다룬다. 관련 정적 분석 에픽 [CBRD-28952](https://jira.cubrid.org/browse/CBRD-28952) 의 하위 이슈 및 기존 JIRA와 대조해 중복 여부를 확인하였다.

- 이미 추적 중인 결함 (본 Sub-task 제외): `src/storage/page_buffer.c` 의 `pgbuf_rv_dealloc_undo_compensate()` 에서 `!NDEBUG` TDE 로그용 `VPID vpid` 를 초기화 없이 `VPID_AS_ARGS (&vpid)` 로 출력하는 결함은 [CBRD-27265](https://jira.cubrid.org/browse/CBRD-27265) (`[PGBUF] debug 빌드 전용 결함 2건을 수정한다`, `Confirmed`)에서 이미 다루므로 제외한다.

| # | 모듈 | 대상 함수 | 소스 위치 (`origin/develop` `264aad6038`) | 노출 경고 |
|---|---|---|---|---|
| 1 | `transaction` | `log_startof_nxrec()` | `src/transaction/log_recovery.c:6446-6466` | `-Wunused-but-set-variable` (`undo_size`) |
| 2 | `query` | `qexec_schema_get_type_desc()` | `src/query/query_executor.c:39387` | `-Wunused-but-set-variable` (`min`) |
| 3 | `query` | `qmgr_free_list_temp_file()` | `src/query/query_manager.c:3481-3528` | `-Wunused-but-set-variable` (`rc`) |
| 4 | `broker` | `net_write_header()` | `src/broker/cas_network.c:342-350` | `-Wunused-but-set-variable` (`retval`) |

### 1. `log_startof_nxrec()` 가 `LOG_SYSOP_END` 의 `undo_size` 만큼 로그 위치를 전진시키지 않는다

- **대상 함수**: `log_startof_nxrec()`
- **소스 위치**: `src/transaction/log_recovery.c:6446-6466` (`origin/develop` `264aad6038`)

`case LOG_SYSOP_END:` 에서 `sysop_end->type` 이 `LOG_SYSOP_END_LOGICAL_UNDO` 또는 `LOG_SYSOP_END_LOGICAL_MVCC_UNDO` 일 때 가변 길이 undo 페이로드 크기 `undo_size` 를 계산한다(6456~6463행). 그러나 6464행에서 `LOG_READ_ADD_ALIGN (thread_p, sizeof (LOG_REC_SYSOP_END), &log_lsa, log_pgptr);` 만 호출한 채, 바로 위 `case LOG_SYSOP_START_POSTPONE:` (6442행)과 달리 `LOG_READ_ADD_ALIGN (thread_p, undo_size, &log_lsa, log_pgptr);` 를 호출하지 않는다.

따라서 `canuse_forwaddr` 가 거짓이거나 `LOG_SYSOP_END` 의 `forwaddr` 없이 순차 스캔으로 다음 로그 레코드 시작 LSA를 구해야 하는 경로에서 `undo_size` 만큼의 페이로드가 건너뛰어지지 않아 잘못된 오프셋이 반환될 위험이 있다.

### 2. `qexec_schema_get_type_desc()` 의 선택 정렬 비교가 `min` 대신 `ordered_names[i]` 를 사용한다

- **대상 함수**: `qexec_schema_get_type_desc()`
- **소스 위치**: `src/query/query_executor.c:39380-39398` (`origin/develop` `264aad6038`)

`SET`/`MULTISET`/`SEQUENCE` 등 집합 도메인의 원소 타입 이름을 사전순으로 정렬하는 선택 정렬 루프에서 39383행 `min = ordered_names[i];` 로 최솟값 후보를 초기화하고 39389행에서 `min = ordered_names[j];` 로 갱신한다. 그러나 39387행 비교 조건이 `strcmp (ordered_names[i], ordered_names[j]) > 0` 으로 작성되어 `min` 이 비교에 사용되지 않는다.

원소가 3개 이상이고 `ordered_names[i]` 보다 사전순으로 앞선 값이 둘 이상 존재할 때(예: `(VARCHAR, INTEGER, BIGINT)` 순서), 최솟값이 아니라 `ordered_names[i]` 보다 작은 마지막 원소가 선택되어 스키마 타입 설명 문자열 정렬 결과가 어긋난다.

### 3. `qmgr_free_list_temp_file()` 이 `rc = ER_FAILED` 를 대입하고도 무조건 `NO_ERROR` 를 반환한다

- **대상 함수**: `qmgr_free_list_temp_file()`
- **소스 위치**: `src/query/query_manager.c:3481-3528` (`origin/develop` `264aad6038`)

임시 파일 정리 시 `file_temp_retire_preserved()` 또는 `file_temp_retire()` 가 실패하면 `/* stop; return error */` 주석과 함께 `rc = ER_FAILED;` 를 기록한다(3488~3498행). 그러나 함수 끝 3527행이 `return rc;` 가 아닌 `return NO_ERROR;` 로 고정되어 있어 임시 파일 반납 실패가 호출자에게 전달되지 않는다.

### 4. `net_write_header()` 가 `net_write_stream()` 반환값을 버리고 항상 `0` 을 반환한다

- **대상 함수**: `net_write_header()` (호출부: `src/broker/cas.c:1711` `cas_register_to_proxy()`)
- **소스 위치**: `src/broker/cas_network.c:342-350` (`origin/develop` `264aad6038`)

`net_write_header()` 는 `retval = net_write_stream (sock_fd, header->buf, MSG_HEADER_SIZE);` 를 호출해 소켓 쓰기 성공(`0`) 또는 실패(`-1`)를 `retval` 에 저장한 뒤, 349행에서 `retval` 을 반환하지 않고 무조건 `return 0;` 을 반환한다.

샤드 환경의 CAS-프록시 핸드셰이크(`src/broker/cas.c:1711`)에서 `if (net_write_header (proxy_sock_fd, &proxy_msg_header))` 로 헤더 전송 실패를 검사하지만 `net_write_header()` 가 항상 `0` 을 반환하므로 소켓 쓰기 실패가 감지되지 않고 후속 `func_code` 쓰기까지 진행된다.

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`264aad6038`)
- **확인 환경**: Linux x86_64 GCC 11.5 / GCC 16.2.1 / Clang 22.1.8 / Clang 23.1 (`RelWithDebInfo` 및 `Debug` 빌드에서 `-Wno-unused-variable`, `-Wno-unused-but-set-variable` 억제 해제 시 노출 확인)

## Repro

1. `log_startof_nxrec()`: `LOG_SYSOP_END_LOGICAL_UNDO` 또는 `LOG_SYSOP_END_LOGICAL_MVCC_UNDO` 레코드에서 `undo.length > 0` 인 경우 `forwaddr` 없이 `log_startof_nxrec()` 를 호출하면 `log_lsa` 가 `undo_size` 를 건너뛰지 못한다.
2. `qexec_schema_get_type_desc()`: 3개 이상의 서로 다른 원소 타입이 뒤섞인 집합 도메인(예: 첫 원소가 최솟값이 아니고 두 번째 이후에 더 작은 원소가 여럿 있는 순서)의 타입 설명을 출력하면 두 번째 이후 원소가 사전순 최솟값으로 swap 되지 않는다.
3. `qmgr_free_list_temp_file()`: `file_temp_retire()` 또는 `file_temp_retire_preserved()` 가 오류를 반환할 때 `qmgr_free_list_temp_file()` 반환값이 여전히 `NO_ERROR` 이다.
4. `net_write_header()`: 닫힌 소켓 또는 쓰기 오류가 발생하는 `proxy_sock_fd` 에 대해 `net_write_stream()` 이 `-1` 을 반환해도 `net_write_header()` 가 `0` 을 반환해 `cas_register_to_proxy()` 의 헤더 오류 분기에 진입하지 않는다.

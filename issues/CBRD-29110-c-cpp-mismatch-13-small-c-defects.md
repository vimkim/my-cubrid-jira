# [C/C++] 서베이에서 드러난 소규모 C 결함 묶음 (realloc 결과 덮어쓰기, va_list 처리, 불필요한 __cplusplus 조건)

**한 줄 요약**: `.c`-as-C++ 서베이 중 C++ 모드 cppcheck 와 코드 확인으로 찾은 소규모 C 결함(`p = realloc (p, n)` 으로 실패 시 원래 버퍼를 잃는 4곳, 표준에 맞지 않는 `va_list` 복사와 재사용, 항상 참인 `__cplusplus` 조건)을 한 번에 정리하는 Sub-task 다.

## Issue Triage

**이슈 수행 목적**: 메모리 부족 시 원래 버퍼를 잃는 `realloc` 사용을 고치고, `va_list` 를 표준 방식(`va_copy`/`va_end`)으로 다루며, 의미 없는 `__cplusplus` 조건을 지워 코드가 실제 컴파일 언어와 맞게 한다.

**이슈 수행 이유**: `p = realloc (p, n)` 은 실패하면 `p` 가 NULL 로 덮여 원래 블록을 해제할 수 없다. cub_master heartbeat 2곳과 parser 2곳에 이 패턴이 있다. 이 중 `master_heartbeat.c:1452` 는 CI cppcheck 가 파일을 C 로 파싱하다가 C++ 구문(`cuberr::context`)에서 syntax error 로 멈춰 분석하지 못한 곳이고, `--language=c++` 로 돌리면 `memleakOnRealloc` 로 보고된다. `va_list` 는 `memcpy` 로 복사하거나 소비한 뒤 다시 쓰는 곳이 있다.

**영향**: 모두 메모리 부족이나 디버그 전용 빌드 같은 드문 조건에서만 드러나고, 정상 경로의 동작은 바뀌지 않는다. `realloc` 실패 시에는 작은 버퍼가 새고, `hb_kill_all_heartbeat_process` 는 이미 모은 프로세스의 등록 해제를 건너뛴다. `va_list` 의 `memcpy` 복사는 x86-64 Linux 와 Windows 에서는 동작하지만 C/C++ 표준이 보장하지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 항목별 후보는 각 절에 적었다.

---

## Description

상위 Epic [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) (`[Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리`)의 Sub-task 13이다. 서베이에서 함께 드러난 작은 결함을 묶어 다룬다. 동작 영향이 큰 항목은 없다.

| # | 모듈 | 대상 함수 | 소스 위치 | 근거/검출 도구 |
|---|---|---|---|---|
| 1a | executables (cub_master heartbeat) | `hb_cluster_job_failback` | `src/executables/master_heartbeat.c:1452` | cppcheck `--language=c++` `memleakOnRealloc`, 코드 확인 |
| 1b | executables (cub_master heartbeat) | `hb_kill_all_heartbeat_process` | `src/executables/master_heartbeat.c:6415` | cppcheck `--language=c++` `memleakOnRealloc`, 코드 확인 |
| 1c | parser | `pt_alloc_packing_buf` | `src/parser/parser_support.c:4703` | cppcheck `--language=c++` `memleakOnRealloc`, 코드 확인 |
| 1d | parser | `remote_tbl_cols::alloc_attr_buffer` (같은 구조체의 이름 버퍼 포함) | `src/parser/name_resolution.c:352` (`:334`) | cppcheck `--language=c++` `memleakOnRealloc` (`:334` 는 코드 확인) |
| 2a | base (error manager) | `er_estimate_size`, `er_vsprintf`, `er_set_internal` | `src/base/error_manager.c:3311,3698,1544` | 코드 확인 |
| 2b | transaction (log page buffer) | `logpb_fatal_error_internal` | `src/transaction/log_page_buffer.c:12243,12294` | 코드 확인 |
| 3 | query (numeric) | 파일 수준 include | `src/query/numeric_opfunc.c:45-47` | 코드 확인 |

### 1. `p = realloc (p, n)` 으로 실패 시 원래 버퍼를 잃는다

- **1a** `hb_cluster_job_failback` (`master_heartbeat.c:1452`): `pids = (pid_t *) realloc (pids, size);` 가 실패하면 그때까지 모은 `pids` 배열이 샌다. 이후 코드는 `emergency_kill_enabled = true` 로 모든 서버 프로세스를 `SIGKILL` 하는 경로로 가므로 동작 결과는 같고 버퍼만 샌다.
- **1b** `hb_kill_all_heartbeat_process` (`master_heartbeat.c:6415`): 같은 패턴이다. 실패하면 mutex 를 풀고 바로 return하므로 버퍼가 새고, 이미 모은 applylogdb/copylogdb 프로세스의 `hb_deregister_by_pid` 도 건너뛴다.
- **1c** `pt_alloc_packing_buf` (`parser_support.c:4703`): 정적 배열 `packing_heap` 을 `realloc` 결과로 덮는다. 실패하면 기존 heap ID 배열을 잃고, `packing_heap_num_slot` 은 이미 늘어난 상태로 남는다. 다음 호출은 `packing_heap == NULL` 분기에서 다시 할당하므로 크래시는 없고, 기존 packing heap 들을 해제할 수 없게 된다.
- **1d** `remote_tbl_cols::alloc_attr_buffer` (`name_resolution.c:352`): `m_attr = realloc (m_attr, ...)` 가 실패하면 기존 배열이 새고, 같은 구조체의 `:334` `m_nm_buf = (m_nm_buf ? realloc (m_nm_buf, m_nm_alloc) : malloc (...))` 도 같은 패턴이다. 호출자는 false 를 받는다.
- C++ 모드 cppcheck 의 `memleakOnRealloc` 보고는 위 4곳이 전부다. CI 의 C 모드 cppcheck 는 `master_heartbeat.c` 를 `master_heartbeat.c:4714: Code 'cuberr::context' is invalid C code. [syntaxError]` 에서 멈추고, 이 오류는 CI suppression 목록에 있다.
- 후보: 임시 포인터에 `realloc` 결과를 받고 성공했을 때만 원래 포인터를 바꾼다.

### 2. `va_list` 를 `memcpy` 로 복사하거나 소비 후 재사용한다

- **2a** error manager: `er_set_internal` 은 `va_list *ap_ptr` 를 받아 `er_estimate_size` (`error_manager.c:3311` `memcpy (&args, ap, sizeof (args));`)와 `er_vsprintf` (`:3698` 같은 코드)에 넘긴다. 두 함수는 각각 `va_list` 를 `memcpy` 로 복사한 뒤 `va_arg` 로 읽고, `va_end` 를 부르지 않는다. 표준 방식은 `va_copy` 와 짝을 이루는 `va_end` 다. x86-64 SysV 에서는 `va_list` 가 구조체 배열이라 `memcpy` 가 `va_copy` 와 같은 결과를 내므로 현재 플랫폼에서는 동작한다. 또 `er_set_internal` 의 `:1544` `memcpy (&ap, ap_ptr, sizeof (ap));` 는 복사한 `ap` 를 이후 어디에서도 쓰지 않는 불필요한 코드다.
  - 서베이 리포트는 이 항목을 `error_manager.c:1543` 의 `va_list` 복사로 적었으나, 재확인한 결과 그 줄(현재 `:1544`)은 쓰이지 않는 복사이고, 실제로 `va_list` 를 복사해 읽는 곳은 `:3311` 과 `:3698` 이다.
- **2b** `logpb_fatal_error_internal` (`log_page_buffer.c:12243`): `vsnprintf (msg, LINE_MAX, fmt, ap);` 로 `ap` 를 소비한 뒤, `CUBRID_DEBUG` 가 정의되면 `:12294` 에서 같은 `ap` 로 `vfprintf (stderr, fmt, ap);` 를 다시 호출한다. 소비한 `va_list` 를 `va_copy` 없이 다시 쓰는 것은 UB 다. CMake 설정과 `build.sh` 어디에서도 `CUBRID_DEBUG` 를 정의하지 않으므로 공식 빌드에는 컴파일되지 않는 코드다.
- 후보: `va_copy`/`va_end` 를 쓰고, `CUBRID_DEBUG` 경로는 `va_copy` 로 고치거나 이미 만든 `msg` 를 출력한다. 쓰이지 않는 `:1544` 복사는 지운다.

### 3. 항상 참인 `__cplusplus` 조건

- `src/query/numeric_opfunc.c:45-47` 의 `#if defined (__cplusplus)` / `#include <cmath>` / `#endif` 는 이 파일이 `cubrid`, `cubridsa`, `cubridcs` 모든 타깃에서 C++ 로 빌드되므로 항상 참이다. 파일은 이미 `std::fpclassify`, `std::numeric_limits` 등 C++ 전용 기능을 12곳에서 쓰고 있어 C 로는 컴파일되지 않는다. 조건이 "이 파일은 C 로도 빌드될 수 있다"는 잘못된 인상을 준다. `8ec9a96f4d` (2017-11-06, CBRD-21522)에서 들어왔다.
- 후보: 조건을 지우고 `#include <cmath>` 만 남긴다.

### C/C++ 불일치와의 관계

1번은 C/C++ 의미 차이에서 생긴 결함이 아니라 일반적인 C 결함이다. 다만 `master_heartbeat.c` 처럼 C++ 구문이 섞인 `.c` 파일은 CI cppcheck 가 C 로 파싱하다 멈춰 분석되지 않으므로, `.c` 를 C++ 로 빌드하는 구조 때문에 놓쳐 온 결함이다. 2번도 언어 차이와 무관한 표준 위반이고, 3번은 `.c` 파일이 C 로도 빌드된다는 가정이 남긴 흔적이다.

### 제외 범위

- CCI 의 `stristr` (`cubrid-cci/src/base/porting.c`)가 검색 문자열의 끝을 NUL 대신 문자 `'0'` 과 비교하는 결함은 cubrid-cci 저장소의 코드이므로 이 이슈에서 다루지 않고 별도로 등록한다.
- C++ 모드 cppcheck 의 나머지 지적(`nullPointerRedundantCheck` 등) 트리아지는 상위 Epic 의 10번(CI cppcheck C++ 모드 전환)에서 다룬다.

### 관련 이슈

- [CBRD-29001](https://jira.cubrid.org/browse/CBRD-29001) (Open, CBRD-28952 하위): 다중 정적 분석 캠페인에서 `master_heartbeat.c:1452,6415` 를 Clang-Tidy 와 Clang-SA 가 함께 검출한 Tier 2 사례로 언급했다. Wave 1 Sub-task(CBRD-28966..28981)에는 들어 있지 않다. 이 항목을 CBRD-28952 의 이후 Wave 로 옮길지는 담당자와 정한다.
- [CBRD-28977](https://jira.cubrid.org/browse/CBRD-28977) (Confirmed): `realloc` 결과를 바로 역참조하는 다른 위치(`log_applier.c:2942-2943` 등)를 다룬다. 위치가 겹치지 않는다.

## Test Build

- develop `ee957d8b63`, Linux x86-64, GCC 11.5, `build_preset_debug_gcc` (Debug)
- cppcheck 결과는 서베이에서 로컬 cppcheck 2.22 로 측정했다(CI 는 2.13).

## Repro

결함 모두 메모리 부족이나 정의되지 않는 매크로에서만 드러나므로 실행 재현은 하지 않았다. 1번의 검출은 CI 의 cppcheck 옵션(`.github/workflows/check.yml:185`)에서 suppression 목록만 뺀 다음 명령으로 재현한다. 서베이는 C++ 로 빌드되는 `.c` 파일 338개에 파일별로 같은 명령을 실행했다.

```bash
# CI 와 같은 C 모드: syntaxError 에서 멈춘다
cppcheck --force --inline-suppr --quiet --enable=warning src/executables/master_heartbeat.c
# C++ 모드: memleakOnRealloc 가 보고된다
cppcheck --force --inline-suppr --quiet --enable=warning --language=c++ src/executables/master_heartbeat.c
```

## Expected Result

- `--language=c++` 로 실행하면 `master_heartbeat.c:1452`, `:6415` 에 `memleakOnRealloc` 가 보고되지 않는다(수정 후).
- `va_list` 를 복사해 쓰는 곳은 `va_copy`/`va_end` 를 쓴다.

## Actual Result

- 서베이의 C++ 모드 결과: `src/executables/master_heartbeat.c:1452:4: error: Common realloc mistake: 'pids' nulled but not freed upon failure [memleakOnRealloc]` (같은 규칙으로 `:6415`, `parser_support.c:4703`, `name_resolution.c:352` 도 보고됨)
- 서베이의 C 모드 결과: `src/executables/master_heartbeat.c:4714:3: error: Code 'cuberr::context' is invalid C code. [syntaxError]` 에서 분석이 멈추고 `memleakOnRealloc` 는 보고되지 않는다.

## Acceptance Criteria

- 위 표의 7개 항목이 수정되거나, 수정하지 않는 항목은 사유가 이슈에 기록된다.
- C++ 모드 cppcheck 에서 4곳의 `memleakOnRealloc` 가 사라진다.
- CUBRID GitHub Actions CI 가 통과한다.

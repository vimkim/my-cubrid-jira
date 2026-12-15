# [CI] GitHub Actions(check.yml 등)에 다중 정적 분석 도구 추가 및 기존 cppcheck 검사 강화 제안

**한 줄 요약**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`) 4종 정적 분석 캠페인([CBRD-28952](https://jira.cubrid.org/browse/CBRD-28952))에서 현행 GitHub Actions CI(`.github/workflows/check.yml`의 변경 파일 단위 `cppcheck`)가 거르지 못한 Tier 1 결함 39건(신규 34건, 기존 5건)과 Tier 2 결함 약 135개 위치가 확인됨에 따라, PR 빠른 게이트 강화, 야간/정기 다중 정적 분석 도입, 그리고 CI와 개발자 로컬 환경이 공유하는 실행 스크립트(`check-static.sh`) 제공을 제안한다.

## Issue Triage

**이슈 수행 목적**: PR 단계와 정기(야간/주간) GitHub Actions CI에 강화된 `cppcheck` 검사 및 다중 정적 분석(`Clang-Tidy`, `Clang Static Analyzer`, `CodeQL`)을 단계적으로 도입하고, 개발자가 로컬 노트북에서도 동일 규칙을 사전 검증할 수 있는 공용 스크립트(`check-static.sh`) 구성을 검토해 메모리/FD 누수, NULL 역참조, 버퍼 초과 쓰기, 가변인자·타입 절단 결함이 `develop`에 유입·누적되는 것을 조기에 차단한다.

**이슈 수행 이유**: 현행 `.github/workflows/check.yml`은 PR 변경 파일에만 컴파일 DB·컴파일러 매크로 없이 `cppcheck-2.13.0 --enable=warning`을 실행하고 `error:` 문자열만 실패로 판정하며, `.github/workflows/gha-ci.yml`은 빌드·회귀 테스트만 수행하고 정적 분석 잡이 전혀 없다. `develop` (`b6b1a0b827`) `src/` 560개 번역 단위(TU) 실측에서 확인된 Tier 1 결함 39건 중 92.3%(36건)가 단일 도구 단독 검출이었고, `Cppcheck`의 단독·교차 검출 비율은 10.3%(4/39)에 그쳐 현행 CI의 구조적 사각지대가 확인되었다.

**영향**: 엔진·브로커·유틸리티(`src/`)의 크래시, 이중 해제, 스택 OOB, 0 나눗셈, 48비트 `pageid` 절단 같은 심각 결함이 코드 리뷰와 기존 CI를 통과해 누적될 위험을 줄이고 사후 트리아지 비용을 낮춘다. 반면 컴파일 DB·오탐 억제가 정교하지 않으면 PR 게이트 지연이나 자가 호스팅 빌드 러너(`cubrid-arc-build`) 자원 경합을 유발할 수 있으므로, PR 게이트와 비동기 정기 분석의 분리 및 오탐 억제 기준을 ANALYSIS에서 확정해야 한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

본 이슈는 [CBRD-28952](https://jira.cubrid.org/browse/CBRD-28952)(`[EPIC] CUBRID Static Analysis`)의 직속 Sub-task로, 도구 서베이([CBRD-28953](https://jira.cubrid.org/browse/CBRD-28953)) 및 `src/` 4종 전체 스캔([CBRD-28954](https://jira.cubrid.org/browse/CBRD-28954) `CodeQL`, [CBRD-28955](https://jira.cubrid.org/browse/CBRD-28955) `Clang-SA`, [CBRD-28956](https://jira.cubrid.org/browse/CBRD-28956) `Clang-Tidy`, [CBRD-28957](https://jira.cubrid.org/browse/CBRD-28957) `Cppcheck`)에서 도출한 실측 근거를 바탕으로 CUBRID GitHub Actions CI 정적 분석 체계 개선을 제안한다.

### 1. 현행 CUBRID GitHub Actions CI 정적 분석 현황 및 한계

`CUBRID/CUBRID` `develop` (`b6b1a0b827`) 기준 `.github/workflows/` 구성을 직접 확인한 결과, 현재 저장소 CI에서 수행하는 정적 분석은 `.github/workflows/check.yml`의 `cppcheck` 잡이 유일하다.

#### 1.1 현행 워크플로 실코드 현황

| 워크플로 / 파일 | 트리거 및 러너 | 현재 수행 내용 및 정적 분석 관련 설정 | 한계 및 누락 영역 |
| --- | --- | --- | --- |
| `.github/workflows/check.yml` (`github-checks`) | `pull_request` (`develop`, `release/11.**`, `feature/**`) / GitHub-hosted `ubuntu-24.04` (컴파일 단계 없음) | `license`, `pr-style`, `code-style` (`indent-2.2.11`, `astyle`, `google-java-format-1.7`), `cppcheck`, `memory-monitor-check` 실행 | `push`/`schedule` 트리거 부재. 빌드 환경이나 `compile_commands.json`이 없어 컴파일러·AST 기반 분석기 실행 불가 |
| `.github/workflows/check.yml` `cppcheck` 잡 (`L131-L215`) | PR 변경 파일(`.github/actions/changed-files` `added_modified` 중 `.c/.h/.cpp/.hpp` 대소문자, `^src/heaplayers/.*` 제외) | 매 PR마다 `CUBRID/3rdparty`에서 `cppcheck-2.13.0` 소스를 내려받아 `make -j4` 빌드 후 파일별 실행: `cppcheck --force -j4 --inline-suppr --suppressions-list=.github/workflows/cppcheck-spr-list --quiet --enable=warning $f 2>>$result_file`. 판정: `! cat $result_file \| grep " error: " 1>/dev/null` | `--project=compile_commands.json`, `-I`, `-D` 컴파일러/모드 매크로(`__GNUC__`, `SERVER_MODE`, `CS_MODE`, `SA_MODE`) 부재. `warning:` 결과는 게이트 실패·PR 코멘트 트리거에 포함되지 않음(`error:` 있을 때만 실패 및 코멘트). `--enable=warning`만 사용(`performance`, `portability` 제외) |
| `.github/workflows/cppcheck-spr-list` (`L1-L5`) | `check.yml` `cppcheck` 억제 목록 | `syntaxError`, `objectIndex`, `unknownMacro`, `internalAstError`, `preprocessorErrorDirective` 5개 항목 일괄 억제 | 헤더·매크로 미지정으로 `#error` 가드나 매크로 구문 오류가 발생해도 오류를 숨기고 해당 파일/경로를 조용히 건너뜀 |
| `.github/workflows/gha-ci.yml` 및 `gha-ci-suite.yml` | `issue_comment` (`/run ...`), `push` (`develop`), `schedule` (`20 15 * * *`), `workflow_dispatch` / `cubrid-arc-build`, `cubrid-arc`, `cubrid-arc-light` | `release` 및 `debug`(`-m optdebug`) 빌드 후 `shell`, `sql`, `medium`, `sql_by_cci` CTP 회귀 테스트만 실행 | 정적 분석 잡 0건. `schedule`은 야간 회귀 배치만 디스패치하며, `Clang-Tidy`, `Clang-SA`, `CodeQL` 워크플로는 저장소에 존재하지 않음 |

#### 1.2 이번 4종 정적 분석 결함이 기존 CI에서 걸러지지 않은 이유

1. **PR diff 한정 및 정기 전수 스캔 부재**: `check.yml`은 `pull_request`에서 추가·수정된 파일(`git diff --name-only --diff-filter=d "${sha}^1" "$sha"`)만 검사한다. 기존 `src/` 파일에 누적된 결함이나 헤더·매크로 변경으로 간접 노출된 결함은 전혀 검사되지 않는다.
2. **컴파일 DB·매크로 부재와 침묵형 억제 목록**: `cppcheck-spr-list`가 `preprocessorErrorDirective`, `syntaxError`, `unknownMacro`, `internalAstError`를 모두 억제하고 있어, `-D__GNUC__` 등 컴파일러 매크로와 인클루드 경로가 빠진 상태에서도 실패 없이 넘어간다. 실제로 파일럿(`src/transaction/`)에서 `Cppcheck 2.22.0`을 컴파일러 매크로 없이 실행했을 때 헤더 `#error` 가드에 막혀 전 TU를 건너뛴 사실이 확인되었다.
3. **`warning` 비차단 및 제한된 검사 레벨**: `check.yml`은 `cppcheck --enable=warning`만 켜고 최종 판정도 `grep " error: "`만 실패 처리한다. `warning`·`performance`·`portability` 카테고리의 실제 버그가 출력되더라도 CI는 통과(PASS)한다.
4. **단일 도구(`Cppcheck`)의 검출 한계**: 컴파일 DB·컴파일러 매크로·`--enable=warning,performance,portability`를 모두 갖춘 `Cppcheck 2.22.0` 환경에서도 검증된 Tier 1 결함 39건 중 4건(10.3%)만 포착했다. 경로 민감 NULL 역참조, 이중 해제, `FILE*`/`malloc` 누수, 48비트 `pageid` 절단, `er_set()` 가변인자 손상, `realloc` 포인터 덮어쓰기 등 핵심 결함 대다수가 단일 도구 사각지대에 있었다.
5. **컴파일러·데이터플로우 기반 분석기 부재**: `.github/workflows/` 전체에 `Clang-Tidy`, `Clang Static Analyzer`, `CodeQL`이 도입되어 있지 않아 AST 패턴, 경로 민감 메모리/자원 추적, 타입/비트필드 데이터플로우 검사가 CI에서 전혀 동작하지 않는다.

---

### 2. 정적 분석 4종 검출 결함 현황 (`develop` `b6b1a0b827` 기준)

`CUBRID/CUBRID` `develop` (`b6b1a0b827`)의 `src/` 인스코프 560개 TU(`SERVER_MODE` 329, `SA_MODE` 128, `CS_MODE` 16, `OTHER` 87; `src/heaplayers/` 및 `src/win_tools/` 제외)를 대상으로 4종 도구를 실행하고 우선 후보 700건을 소스 컨텍스트로 직접 검증했다.

#### 2.1 도구별 실행·검증 통계 (`b6b1a0b827`)

| 도구 / 버전 | 실행 시간 | TU 완료 | Raw 경고 | 필터 후 대상 | 검증 대상 | Tier 1 (기존) | Tier 2 | Suspicious | FP |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **CodeQL `2.27.4`** (traced DB, `cubrid-bugs.qls` 59쿼리) | DB 5m18.7s + 분석 6m03.7s | 560 / 560 | 50 | 50 | 50 | 10 (2) | 16 | 0 | 24 |
| **Clang-SA `23.1.5`** (`clang++ --analyze`) | 319.40s (32w) | 556 / 560 (4 timeout) | 1,681 | 470 (`DeadStores` 1,181 제외) | 470 | 35 (0) | 86 | 21 | 328 |
| **Clang-Tidy `23.1.5`** (선별 `bugprone-*`) | 68.08s (32w) | 560 / 560 | 956 | 956 | 114 (고신뢰) | 4 (0) | 18 | 1 | 91 |
| **Cppcheck `2.22.0`** (`--enable=warning,performance,portability`) | 59.24s (`-j32`) | 560 / 560 | 1,638 | 98 (규칙 필터) | 66 (고신뢰) | 12 (0) | 36 | 0 | 18 |

- **Clang-SA 180초 타임아웃 4개 파일**: `src/parser/xasl_generation.c`, `src/query/query_executor.c`, `src/storage/btree.c`, `src/storage/heap_file.c` (대형 단일 C 파일).

#### 2.2 도구별 단독 vs 교차 검출 통계 (단일 도구 한계 근거)

도구 간 중복 제거 및 파일·메커니즘 기준 클러스터링 결과, 확인된 Tier 1 결함은 총 **39개 클러스터**(순신규 34건 + 기존 추적 5건)이며 도구 분포는 다음과 같다.

- **단독 검출: 36 / 39건 (92.3%)** — 순신규 34건 기준 32건(94.1%)
  - `Clang-SA` 단독: **25건** (순신규 23건 + 기존 2건)
  - `CodeQL` 단독: **6건** (순신규 4건 + 기존 2건)
  - `Clang-Tidy` 단독: **3건** (순신규 3건)
  - `Cppcheck` 단독: **2건** (순신규 2건)
- **교차 검출: 3 / 39건 (7.7%)** — 순신규 34건 기준 2건(5.9%)
  - `CodeQL + Clang-Tidy`: **1건** (`src/base/area_alloc.c:347`, 이중 `sizeof` `memset`)
  - `Cppcheck + Clang-SA`: **2건** (`src/base/memory_monitor_sr.cpp:315-322` `fopen` NULL 미검사, `src/method/method_query_util.cpp:473` `std::string(NULL)`)
- **도구별 Tier 1 전체 커버리지(단독+교차)**: `Clang-SA` 27/39(69.2%), `CodeQL` 7/39(17.9%), `Clang-Tidy` 4/39(10.3%), `Cppcheck` 4/39(10.3%). 가장 많이 잡은 `Clang-SA`조차 Tier 1 결함 12건을 놓쳤고, 현행 CI의 유일한 도구 계열인 `Cppcheck`는 전체의 89.7%(35건)를 검출하지 못했다.
- **Tier 2 교차 검출 사례**: `src/broker/broker_access_list.c:90` (`Cppcheck + Clang-Tidy + Clang-SA` 3종 교차), `src/broker/cas_execute.c:8649`·`src/executables/master_heartbeat.c:1452,6415`·`src/transaction/log_applier.c:3045,9671` (`Clang-Tidy + Clang-SA` 교차)에서 교차 검출 시 매우 높은 정밀도를 확인했다.

#### 2.3 Wave 1 발행 완료 Sub-task 전체 목록 (`CBRD-28966..28981`, 16건 / 순신규 Tier 1 34건)

| JIRA | 구분 | 모듈 | 건수 | 위치 | 검출 도구 | 요약 |
| --- | --- | --- | ---: | --- | --- | --- |
| [CBRD-28966](https://jira.cubrid.org/browse/CBRD-28966) | 단독 | `base` | 1 | `src/base/area_alloc.c:347` | CodeQL, Clang-Tidy | `[Bug][base] area_alloc_blockset()에서 memset 크기 이중 sizeof로 items 배열이 8바이트만 초기화된다` |
| [CBRD-28967](https://jira.cubrid.org/browse/CBRD-28967) | 단독 | `storage` | 1 | `src/storage/tde.c:394` | Clang-Tidy | `[Bug][storage] tde_validate_keys_file()이 sizeof(CUBRID_MAGIC_MAX_LENGTH)로 4바이트만 비교해 잘못된 키 파일을 허용한다` |
| [CBRD-28968](https://jira.cubrid.org/browse/CBRD-28968) | 단독 | `parser` | 1 | `src/parser/func_type.cpp:1740` | Cppcheck | `[Bug][parser] pt_eval_function_type_aggregate()의 F_ELT 분기에서 switch break가 for 루프를 빠져나가지 못해 bad_types[4] 스택 버퍼를 넘어 쓴다` |
| [CBRD-28969](https://jira.cubrid.org/browse/CBRD-28969) | 단독 | `query` | 1 | `src/query/xasl_cache.c:1278` | Clang-SA | `[Bug][query] xcache_find_xasl_id()에서 lock_object 실패로 *xcache_entry를 NULL로 비운 직후 로그 매크로가 역참조한다` |
| [CBRD-28970](https://jira.cubrid.org/browse/CBRD-28970) | 단독 | `transaction` | 1 | `src/transaction/log_manager.c:17308, 17314, 17356` | CodeQL | `[Bug][transaction] cdc_validate_lsa()의 er_set() 호출 3곳이 인자 개수 2를 빠뜨려 pageid 절단 및 가변인자 손상이 발생한다` |
| [CBRD-28971](https://jira.cubrid.org/browse/CBRD-28971) | 단독 | `transaction` | 1 | `src/transaction/log_recovery.c:2749, 2920` | CodeQL | `[Bug][transaction] log_recovery.c의 last_checked_page_id가 32비트 int로 선언되어 48비트 log_lsa.pageid가 절단된다` |
| [CBRD-28972](https://jira.cubrid.org/browse/CBRD-28972) | 단독 | `transaction` | 1 | `src/transaction/replication.c:650` | Clang-SA | `[Bug][transaction] repl_log_insert_internal()이 LOG_REPLICATION_STATEMENT 경로에서 NULL인 class_name으로 strcmp()를 호출한다` |
| [CBRD-28973](https://jira.cubrid.org/browse/CBRD-28973) | 단독 | `broker` | 1 | `src/broker/shard_proxy_handler.c:433` | Clang-SA | `[Bug][broker] shard_proxy_handler.c에서 CAS 오류 응답 처리 시 event_p를 이중 해제(double-free)한다` |
| [CBRD-28974](https://jira.cubrid.org/browse/CBRD-28974) | 단독 | `broker` | 1 | `src/broker/cas_execute.c:3702` | Clang-SA | `[Bug][broker] ux_execute_array()에서 srv_handle == NULL 오류 분기가 execute_array_error에서 NULL->prepare_flag를 역참조한다` |
| [CBRD-28975](https://jira.cubrid.org/browse/CBRD-28975) | 단독 | `loaddb` | 1 | `src/loaddb/load_db.c:1246` | Clang-SA | `[Bug][loaddb] ldr_exec_query_from_file() 오류 종료 경로에서 periodic_commit == 0일 때 0으로 나눈다` |
| [CBRD-28976](https://jira.cubrid.org/browse/CBRD-28976) | 묶음 | `base` | 2 | `src/base/hide_password.cpp:715, 716; src/base/system_parameter.c:8381` | CodeQL | `[Bug][base] snprintf 반환값 누적으로 인한 버퍼 초과 쓰기 2건 수정` |
| [CBRD-28977](https://jira.cubrid.org/browse/CBRD-28977) | 묶음 | `engine` | 6 | `src/base/object_representation_sr.c:1878, 4288; src/object/class_object.c:8080, 8085; src/query/execute_statement.c:18807; src/session/session.c:1324; src/storage/btree_load.c:1867; src/transaction/log_applier.c:2942, 2943` | Clang-SA, Clang-Tidy | `[Bug][engine] 초기 할당·오류 경로의 미초기화 해제 및 realloc NULL 역참조 6건 수정` |
| [CBRD-28978](https://jira.cubrid.org/browse/CBRD-28978) | 묶음 | `parser` | 3 | `src/parser/type_checking.c:24624, 24684; src/parser/view_transform.c:8696; src/parser/view_transform.c:10184` | Clang-SA | `[Bug][parser] 쿼리 변환·타입 검사 경로 NULL 역참조 3건 수정` |
| [CBRD-28979](https://jira.cubrid.org/browse/CBRD-28979) | 묶음 | `engine` | 5 | `src/query/execute_statement.c:10970; src/query/string_opfunc.c:16863; src/base/databases_file.c:1528; src/base/memory_monitor_sr.cpp:315-322; src/compat/dbtype_function.i:1547-1550` (호출부: `src/compat/db_method_static.cpp:813-818, 999-1004, 1200-1205`) | Clang-SA, Cppcheck | `[Bug][engine] 경계 조건·미초기화 변수·NULL 역참조 위생 결함 5건 수정` |
| [CBRD-28980](https://jira.cubrid.org/browse/CBRD-28980) | 묶음 | `broker` | 4 | `src/broker/shard_metadata.c:248, 337; src/broker/broker_log_replay.c:1687; src/broker/broker.c:756, 1758; src/broker/cas_runner.c:330, 340` | Clang-SA, Clang-Tidy | `[Bug][broker] 브로커·샤드·유틸 파일 핸들 누수·이중 fclose·미초기화 결함 4건 수정` |
| [CBRD-28981](https://jira.cubrid.org/browse/CBRD-28981) | 묶음 | `util/sp` | 4 | `src/cm_common/cm_mem_cpu_stat.c:828, 930; src/cm_common/cm_nameval.c:421; src/loaddb/load_db.c:507; src/sp/pl_comm.c:272, 331` | Clang-SA | `[Bug][util/sp] cm_common·loaddb·sp 오류·경계 경로 UB 및 누락 반환 4건 수정` |

#### 2.4 이미 추적 중이던 Tier 1 결함 5건

| JIRA | 모듈 | 위치 | 검출 도구 | 결함 요약 |
| --- | --- | --- | --- | --- |
| [CBRD-28083](https://jira.cubrid.org/browse/CBRD-28083) | `parser` | `src/parser/type_checking.c:21205` | CodeQL | 괄호 없는 비교 결과 대입을 조건식으로 사용 (`cpp/ambiguous-assignment-of-comparison`) |
| [CBRD-28084](https://jira.cubrid.org/browse/CBRD-28084) | `object` | `src/object/schema_manager.c:724` | CodeQL | 중첩 `for` 루프에서 동일 루프 변수 `i` 재사용 (`cpp/nested-loops-with-same-variable`) |
| [CBRD-28511](https://jira.cubrid.org/browse/CBRD-28511) | `base` | `src/base/packer.cpp:205, 765` | Clang-SA | `unpack_bool`/`unpack_string_to_memblock`에서 `check_range` 실패 후 `m_error_code` 미확인으로 미초기화 `int_val`/`len` 사용 및 `extend_to(len + 1)` |
| [CBRD-28080](https://jira.cubrid.org/browse/CBRD-28080) | `method` | `src/method/method_query_util.cpp:473` | Cppcheck, Clang-SA | `db_value_coerce` 실패 또는 `DB_NULL` 원소에서 `val_str == NULL`일 때 `std::string(NULL)` 호출 |
| [CBRD-28433](https://jira.cubrid.org/browse/CBRD-28433) | `transaction` | `src/transaction/locator_sr.c:15808` | Clang-SA | 초기 `goto exit` 시 `is_part_scancache_started` 미확인으로 미초기화 `scan_cache.page_watcher.pgptr` 검사 |

#### 2.5 Wave 2 백로그 `Confirmed Tier 2` 7개 묶음 (`W2-1..W2-7`, ~135개 위치)

| 묶음 | 모듈 | 패턴 / 결함 | 대표 위치 |
| --- | --- | --- | --- |
| W2-1 | `broker` | `realloc` OOM 포인터 덮어쓰기 누수 + `malloc` NULL 미검사(`cas_cgw_odbc.c:3556`) + 오류/정상 경로 `malloc`/`FILE*` 누수 | `broker_access_list.c:90`, `broker_admin_so.c:895`, `cas_execute.c:8649,9363`, `cas_network.c:428`, `shard_proxy_io.c:314`, `cas_cgw_odbc.c:1026,1271,3556`, `broker_log_top_tran.c:280`, `broker_monitor.c:736,2798`, `broker_tester.c:2804`, `cas.c:898`, `cas_common_main.c:108`, `broker_log_converter.c:64`, `cas_query_info.c:135` |
| W2-2 | `broker` + `cm_common` + `connection` | `printf`/`fscanf` 서식 지정자 부호 불일치 (`%d` vs `unsigned int`/`uint32_t`, `%lu` vs `long`) | `broker_acl.c:395..451` (5건), `shard_statement.c:1020`, `broker_tester.c:2772,2784`, `broker_monitor.c:2575`, `cm_mem_cpu_stat.c:827`, `coordinator.cpp:292,293` |
| W2-3 | `storage` + `transaction` + `base` | 디버그 로그(`_er_log_debug`) 포맷 불일치 (`UINT64`/`INT64`/`size_t`/`long long`에 `%d`) | `page_buffer.c:4739,4740`, `log_tran_table.c:6246`, `log_page_buffer.c:6610,6780`, `log_recovery.c:4683,4684`, `resources.cpp:168` |
| W2-4 | `connection` | `assert_release(false)` release 빌드 fall-through 역참조 + `css_free_conn` `NULL - array` + `malloc` 누수 | `coordinator.cpp:745-751`, `connection_worker.cpp:2915-2921`, `master_connector.cpp:1323`, `connection_sr.c:923`, `connection_list_cl.cpp:498` |
| W2-5 | `compat` + `object` + `parser` + `query` + `transaction` | `realloc` OOM 포인터 덮어쓰기 및 `malloc` 오류 경로 누수 | `db_query.c:1130`, `db_macro.c:2194..2543`, `schema_manager.c:6304`, `transform_cl.c:477`, `class_description.cpp:350..504`, `trigger_*`, `parser_support.c:4703`, `xasl_to_stream.c:9313`, `execute_statement.c:7112,16055,18350`, `partition.c:651`, `locator.c:1030,1702`, `locator_cl.c:2789`, `log_applier.c:3045,9671`, `log_manager.c:14780`, `log_tran_table.c:240`, `sp_catalog.cpp:674`, `extendible_hash.c:3515`, `session.c:1393`, `locale_support.c:7965`, `util_func.c:277`, `cm_dep_tasks.c:2834` |
| W2-6 | `executables` | 유틸리티 종료·오류 경로 `FILE*`/`malloc` 누수, `genlocale` `strlen(NULL)`, `unload_schema.c:5175` `query_user` 오타, `master_heartbeat.c` 미사용 함수 및 뮤텍스 내 `popen` 블로킹 | `checksumdb.c:557,862`, `util_cs.c:4809`, `compactdb.c:148`, `unload_object_file.c:951`, `unload_schema.c:5192`, `master_heartbeat.c:1491,6418,6927,7130,7182`, `util_sa.c:2731,2743`, `csql.c:875,3046`, `csql_support.c:1030` |
| W2-7 | `parser` + `object` + `query` + `storage` + `transaction` | 오류/예외 경로 NULL 역참조, `StackAddressEscape`, 미초기화 디버그/오류 읽기, `PT_ERRORf` 잉여 인자 `ER_DBLINK` | `parse_dbi.c:962`, `name_resolution.c:402,1356,14444,14460`, `semantic_check.c:10676`, `schema_manager.c:15398`, `transform_cl.c:3514`, `query_rewrite_term.c:3063`, `list_file.c:6726`, `query_manager.c:222,223`, `query_aggregate.cpp:3969,4001`, `query_hash_scan.c:2299`, `disk_manager.c:2349`, `catalog_class.c:5322`, `file_io.c:1271`, `file_io_backup.c:2958,4634`, `page_buffer.c:16696`, `boot_sr.c:6015`, `locator_sr.c:9022`, `log_2pc.c:1843`, `load_common.cpp:1550`, `load_server_loader.cpp:484`, `px_scan.cpp:2106`, `network_interface_sr.cpp:11083`, `tz_compile.c:856`, `xml_parser.c:131,966`, `perf_monitor.c:4248`, `databases_file.c:424`, `cm_nameval.c:477` |

---

### 3. GitHub Actions CI 정적 분석 강화 방향 제안 (ANALYSIS 검토 후보)

아래 방안은 실측 데이터를 바탕으로 한 **ANALYSIS 검토 후보**이며, 최종 도입 범위·차단 정책·러너 배치는 ANALYSIS 단계에서 확정한다.

#### 3.1 PR 빠른 게이트: `.github/workflows/check.yml` 강화 및 선별 도구 추가

1. **변경 파일(diff) 기반 `Cppcheck` 강화**
   - **도구 최신화 및 캐싱**: 매 PR `cppcheck-2.13.0` 소스를 내려받아 컴파일하는 대신 2.22.x 이상 사전 빌드 바이너리/컨테이너 이미지 또는 GitHub Actions 캐시를 사용해 설치 지연과 네트워크 의존성을 제거한다.
   - **컴파일러 매크로·경로 주입**: `-D__GNUC__=11 -D__GNUC_MINOR__=5 -D__SIZEOF_INT128__=16 -D__x86_64__=1 -D__LP64__=1 -D__linux__=1 -D__unix__=1` 및 빌드 모드 매크로(`SERVER_MODE` 등), 인클루드 경로(`-I`) 또는 `compile_commands.json`을 전달해 헤더 `#error` 가드로 인한 조용한 스킵을 해소한다.
   - **억제 목록 및 심각도 정비**: `.github/workflows/cppcheck-spr-list`에서 `syntaxError`, `preprocessorErrorDirective`, `unknownMacro`, `internalAstError`를 무조건 숨기는 구성을 재검토하고, `--enable=warning,performance,portability`로 넓히되 고노이즈 규칙(`uninitMemberVar*`, `dangerousTypeCast`, `assertWithSideEffect`)을 분리한다. 기존 라인 경고를 일괄 실패시키지 않도록 PR diff 변경 라인 기준 필터링 또는 고신뢰 규칙 화이트리스트 차단을 검토한다. (`Cppcheck 2.22.0`의 `--output-format=sarif`가 `warning`을 `level: "error"`로 역전 기록하는 문제가 있으므로 XML v2 파싱 또는 ruleId 화이트리스트 정규화를 권장한다.)
2. **변경 파일(diff) 기반 선별 `Clang-Tidy` 추가**
   - **고신뢰 규칙 subset**: `cert-*`(파일럿 기준 96.3% 노이즈)는 일괄 제외하고, `CBRD-28966`, `CBRD-28967`, `CBRD-28977` 등을 포착한 선별 `bugprone-*` 규칙(`bugprone-suspicious-realloc-usage`, `bugprone-sizeof-expression`, `bugprone-not-null-terminated-result`, `bugprone-suspicious-string-compare`, `bugprone-branch-clone`, `bugprone-unchecked-string-to-number-conversion`, `bugprone-signed-char-misuse` 등)을 PR 변경 `.c/.cpp` 파일에 한정 적용한다.
   - **ANALYSIS 검토 포인트 (컴파일 DB 확보)**: `Clang-Tidy`는 유효한 `compile_commands.json`과 `3rdparty`/생성 헤더가 필요하다. 컴파일 단계가 없는 GitHub-hosted `check.yml`(`ubuntu-24.04`)에서 경량 `cmake` configure + 캐시로 처리할지, `gha-ci.yml`의 자가 호스팅 `cubrid-arc-build`(`cubridci/cubridci:develop`) 빌드 산출물/ccache와 연계해 별도 경량 잡으로 실행할지 비교 결정해야 한다.

#### 3.2 주기적/야간(scheduled) 또는 별도 전수 분석 워크플로

1. **`Clang Static Analyzer` (`clang++ --analyze`) 야간/주간 전수 스캔**
   - 이번 스캔에서 Tier 1 결함 69.2%(27/39)를 포착한 핵심 경로 민감 분석기로, `develop` 대상 야간 또는 주간 스케줄 워크플로로 분리 실행한다.
   - **필수 제외 및 오탐 억제**: `deadcode.DeadStores`(전체 1,681건 중 1,181건, 70.3%)를 기본 제외하고, `src/base/memory_wrapper.hpp` 인라인 `operator new[]` 모델링으로 발생하는 `unix.MismatchedDeallocator`(28건) 및 `MONITOR_WAITING_THREAD(elapsed_time)` 연속 파라미터 조회 오탐(11건)을 억제한다.
   - **대형 파일 타임아웃 분리**: 파일당 180초 타임아웃에 걸린 4개 파일(`src/parser/xasl_generation.c`, `src/query/query_executor.c`, `src/storage/btree.c`, `src/storage/heap_file.c`)은 타임아웃 상향 또는 별도 분할 잡으로 처리한다.
   - SARIF 2.1.0 아티팩트 또는 GitHub Code Scanning으로 결과를 적재해 직전 스냅샷 대비 신규 경고 증가분만 트리아지 대상으로 추출한다.
2. **`CodeQL` (`cubrid-bugs.qls` 커스텀 쿼리 스위트) 정기 스캔**
   - 기본 대규모 스위트(`cpp-code-scanning` OOM, `cpp-security-and-quality` transitive closure 크래시 이력) 대신, 완주성과 100%에 가까운 정밀도(`er_set()` 가변인자 손상, 48비트 `pageid` 절단, `snprintf` 누적 OOB, 이중 `sizeof`)가 검증된 `cubrid-bugs.qls`(59개 쿼리)를 저장소에 버전 관리해 야간/주간 스케줄(또는 `develop` push) 워크플로로 실행한다.
   - 실측 기준 traced DB 생성 약 5m19s + 분석 약 6m04s(총 약 11m23s)와 높은 메모리(피크 수십 GiB 수준)가 필요하므로 GitHub-hosted 러너 메모리 한계 초과 여부를 확인하고 `cubrid-arc-build` 또는 전용 러너 배치를 ANALYSIS에서 확정한다.

#### 3.3 오탐 억제 기준 및 PR 지연 시간·러너 자원 영향 고려사항

- **공통 제외 경로**: `src/heaplayers/`, `src/win_tools/`, `3rdparty/`, 자동 생성 parser/lexer 출력물.
- **Clang-Tidy 제외 규칙(파일럿·전수 실측 기반)**: `-*,bugprone-*`에서 `cert-*`와 고노이즈 9개 규칙(`bugprone-signed-bitwise`, `bugprone-narrowing-conversions`, `bugprone-implicit-widening-of-multiplication-result`, `bugprone-easily-swappable-parameters`, `bugprone-macro-parentheses`, `bugprone-reserved-identifier`, `bugprone-multi-level-implicit-pointer-conversion`, `bugprone-assignment-in-if-condition`, `bugprone-throwing-static-initialization`) 및 `unhandled-code-paths`/`suspicious-missing-comma`/`too-small-loop-variable`/`pointer-arithmetic-on-polymorphic-object` 억제 여부를 검토한다.
- **단계적 게이트 전환(Observe → Diff-Block)**: 신규 규칙·도구는 초기 일정 기간 비차단(PR 코멘트 또는 SARIF 업로드)으로 운영해 오탐률과 기존 코드 간섭을 측정한 뒤, 검증된 규칙만 PR 변경 라인 차단(blocking)으로 승격한다.
- **PR 지연 시간 및 러너 자원 영향**:
  - `check.yml` PR 게이트는 변경 파일(diff)만 검사하고 사전 빌드 도구·캐시를 사용해 수 분 내 완료를 유지한다.
  - 무거운 전수 `Clang-SA`(32워커 319.4s)와 `CodeQL`(traced 약 11m23s, 고메모리)은 PR 경로 및 15:20 UTC(`cron: '20 15 * * *'`) 야간 회귀 배치 시간대와 겹치지 않는 비동기 스케줄에 배치해 `cubrid-arc-build` 경합을 피한다.
  - 1차 대표 모드(560 TU)와 `SERVER_MODE`/`CS_MODE`/`SA_MODE` 전수 모드(1,511 엔트리) 간 실행 시간·커버리지(`#ifdef CS_MODE` 전용 `log_applier.c` 등) 트레이드오프도 ANALYSIS에서 확정한다.

#### 3.4 CI·로컬 단일 진입점(`check-static.sh`) 및 개인 개발자 노트북 실행 검토

CI YAML(`.github/workflows/check.yml`) 안에 검사 명령을 직접 내장하면 개발자는 PR을 올린 뒤에야 실패를 확인하고 push를 반복하게 된다. `.github/workflows/check.yml`은 `check-static.sh --ci`를 호출하고, 개발자는 로컬 노트북·개발 서버에서 `./check-static.sh`를 직접 실행해 push 전 동일한 검사를 사전 검증하는 **Single Source of Truth** 구조를 `ANALYSIS`에서 함께 검토한다.

1. **도구별 노트북 로컬 실행 적합성**:

| 도구 | 노트북 실행 적합성 | 변경 1~5개 파일 소요 | 핵심 제약 |
| --- | --- | --- | --- |
| **Cppcheck** | **적합 (기본 포함)** | ~2~10초 | `compile_commands.json` 없이도 `-D`/`-I`로 동작 가능. OS별 버전 차이(예: `2.13` vs `2.22`)로 경고 편차 발생 가능 |
| **Clang-Tidy** (`bugprone-*`) | **적합 (빌드 DB 존재 시)** | ~5~20초 | 1회 빌드된 `compile_commands.json`과 3rdparty·생성 헤더가 필수(미빌드 체크아웃에서는 스킵·안내 필요) |
| **Clang-SA** (`clang++ --analyze`) | **선택적 (`--deep`, 변경 파일 한정)** | 파일당 ~5~30초 *(대형 4파일 제외)* | 전체 `src/`는 무겁지만 수정한 1~3개 파일 한정으로는 노트북에서도 실용적 (`DeadStores`/`MismatchedDeallocator` 억제 내장 필수) |
| **CodeQL** (`cubrid-bugs.qls`) | **부적합 (CI/서버 전용)** | ~11분+, **피크 RAM ~35 GiB 수준** | 일반 노트북 메모리 한계 및 CLI 설치 부담으로 로컬 스크립트 대상에서 제외하고 CI 정기 실행 전용으로 유지 |

2. **`ANALYSIS` 단계 검토 포인트 5가지**:
   - **실행 티어와 기본 동작 (`fast` vs `--deep` vs `--ci`)**: 기본 `./check-static.sh`는 현재 브랜치의 변경 파일(`git diff origin/develop...HEAD`)만 빠르게 검사(`Cppcheck` + `compile_commands.json` 존재 시 `Clang-Tidy`)해 수십 초 내 완료를 목표로 하고, `./check-static.sh --deep`은 `Clang-SA` 추가, `./check-static.sh --ci`는 CI용 엄격 모드(도구·빌드 DB 누락 시 스킵 없이 실패), `./check-static.sh <file...>`는 직접 지정 실행으로 분리하는 방안 검토.
   - **변경 라인(diff hunk) 기준 필터링**: 레거시 대형 `.c` 파일에서 몇 줄만 수정했을 때 기존 파일 전체 경고가 쏟아지는 문제를 막기 위해, 로컬 기본값과 PR 게이트 모두 변경 라인 범위에서 새로 발생한 경고만 표시·차단하고 전체 파일 점검은 `--full-file` 옵션으로 분리하는 방식 검토.
   - **개발자 OS·도구 버전 편차 대응 (`--native` + `--docker`)**: 로컬 기본(`--native`)은 설치된 도구와 `compile_commands.json`을 자동 탐색해 미설치 항목은 안내만 출력하고 건너뛰되, `--docker` 옵션(예: CI 동일 컨테이너 이미지 실행)을 두어 macOS/WSL2/상이한 Linux 배포판에서도 CI와 동일한 결과를 재현할 수 있게 할지 검토.
   - **설정 파일 분리 및 IDE(`clangd`/VSCode/CLion) 간섭 방지**: 억제 목록과 규칙을 스크립트에 하드코딩하지 않고 저장소 파일로 관리하되, 저장소 루트에 `.clang-tidy`를 두어 개발자 에디터(`clangd`)에 경고가 일괄 노출되는 부작용을 피하기 위해 `tools/static-analysis/clang-tidy.yml` 등 별도 경로 + `--config-file=` 방식을 쓸지 비교 결정.
   - **스크립트 위치 및 기존 `check.yml` 검사 통합 범위**: 루트 `build.sh`·`.github/workflows/codestyle.sh`·`.github/workflows/check.yml` 인라인 검사(`license`, `memory-monitor-check`)와의 관계를 고려해 스크립트 위치(`check-static.sh` vs `scripts/check-static.sh`)와 순수 정적 분석 전용 vs PR 전 원스톱 점검 스크립트 확장 여부를 확정.

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **점검한 CI 워크플로**: `.github/workflows/check.yml`, `.github/workflows/cppcheck-spr-list`, `.github/workflows/gha-ci.yml`, `.github/workflows/gha-ci-suite.yml`, `.github/actions/changed-files/action.yml`
- **정적 분석 실측 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB (`src/` 인스코프 560 TU), `CodeQL 2.27.4`, `Clang Static Analyzer 23.1.5`, `Clang-Tidy 23.1.5`, `Cppcheck 2.22.0`

## Repro

### 1. 현행 CI 정적 분석 설정 확인

```bash
sed -n '131,215p' .github/workflows/check.yml
cat .github/workflows/cppcheck-spr-list
```

### 2. 컴파일 DB 생성 및 4종 정적 분석 재현 (`develop` `b6b1a0b827` 기준)

```bash
# 1) 사전 빌드 및 컴파일 DB 생성
cmake --preset debug_gcc
cmake --build --preset debug_gcc

# 2) CodeQL (traced DB + cubrid-bugs.qls 59개 쿼리)
codeql database create "$OUT/codeql-db" --language=cpp \
  --source-root=. --command="cmake --build --preset debug_gcc" --threads=32
codeql database analyze "$OUT/codeql-db" cubrid-bugs.qls \
  --format=sarif-latest --output="$OUT/codeql.sarif" --threads=32 --ram=64000 --timeout=300

# 3) Clang Static Analyzer (단일 TU 예시)
clang++ --analyze -Xanalyzer -analyzer-output=sarif \
  -Wno-unknown-warning-option -Wno-error \
  <compile_flags_from_compile_commands_json> src/query/xasl_cache.c \
  -o "$OUT/xasl_cache.sarif"

# 4) Clang-Tidy (선별 bugprone-* 예시)
clang-tidy -p build_preset_debug_gcc \
  -checks='-*,bugprone-*,-bugprone-signed-bitwise,-bugprone-narrowing-conversions,-bugprone-implicit-widening-of-multiplication-result,-bugprone-easily-swappable-parameters,-bugprone-macro-parentheses,-bugprone-reserved-identifier,-bugprone-multi-level-implicit-pointer-conversion,-bugprone-assignment-in-if-condition,-bugprone-throwing-static-initialization' \
  --extra-arg=-Wno-unknown-warning-option --extra-arg=-Wno-error \
  src/storage/tde.c

# 5) Cppcheck (컴파일러 매크로 명시 + XML v2 출력)
cppcheck --project=build_preset_debug_gcc/compile_commands.json \
  -D__GNUC__=11 -D__GNUC_MINOR__=5 -D__SIZEOF_INT128__=16 \
  -D__x86_64__=1 -D__LP64__=1 -D__linux__=1 -D__unix__=1 \
  --enable=warning,performance,portability --inline-suppr \
  --suppressions-list=.github/workflows/cppcheck-spr-list \
  -i src/heaplayers -i src/win_tools -j16 --xml --xml-version=2 2> "$OUT/cppcheck.xml"
```

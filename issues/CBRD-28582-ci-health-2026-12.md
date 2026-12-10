# [관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)

**현재 상태는 [develop TC P/F 현황 댓글](https://jira.cubrid.org/browse/CBRD-28582?focusedCommentId=4780196#comment-4780196)을 보세요.** 이 댓글은 매 근무일 갱신되며, TC별 해결 담당 이슈와 최근 14일·72시간 통과/실패 횟수를 담고 있습니다. 이 본문은 판정 기준과 Sub-task 등록·처리 기록이며, 등록 당시 내용이라 현재 상태와 다를 수 있습니다.

**한 줄 요약**: develop CI에서 최근 14일 동안 간헐적으로 실패하거나(flaky) 여러 PR에서 반복해서 실패하지만(seems-broken) 대응 CBRD 이슈가 없는 테스트케이스를 TC별 Sub-task로 등록하고 이 이슈 아래에서 추적한다.

## Issue Triage

**이슈 수행 목적**: 개발자가 PR CI에서 실패한 TC 이름으로 JIRA를 검색했을 때, 그 TC가 알려진 flaky인지 또는 이미 반복 실패 중인(seems-broken) TC인지와 담당 이슈를 바로 찾을 수 있게 한다.

**이슈 수행 이유**: 2026-12-03 기준으로 strict flaky 판정을 받은 TC 35개 중 30개에 대응 이슈가 없었다. 같은 날 14:39 KST 기준으로 여러 PR에서 반복해서 실패하는 TC는 6개이고 그중 5개에 대응 이슈가 없다. 이 TC들은 여러 PR의 CI를 반복해서 실패시키지만, 실패한 PR의 작성자는 그 실패가 자기 변경 때문인지 기존 문제인지를 매번 따로 확인해야 한다.

**영향**: PR 작성자와 리뷰어가 같은 실패를 반복해서 조사하고 재실행한다. seems-broken TC는 재실행해도 다시 실패하므로 해당 스위트가 사실상 계속 실패 상태가 되고, 그 TC가 지키려던 수정도 CI에서 검증되지 않는다. 실제 회귀가 이런 실패 사이에 묻힐 위험도 있다.

---

## 판정 기준

관측 범위는 최근 14일 동안의 CUBRID CI(PR CI 포함)다. 이미 대응 CBRD 이슈가 연결된 TC는 Sub-task를 만들지 않는다.

| 유형 | Sub-task 제목 태그 | 기준 | 권장 대응 |
|---|---|---|---|
| flaky | `[TC][flaky]` | 같은 엔진 커밋·같은 TC 커밋·같은 빌드 모드로 실행했는데 한 실행에서는 실패하고 다른 실행에서는 성공했다 (strict flaky) | 재실행으로 우회할 수 있다. 간헐 실패의 원인을 찾는다 |
| seems-broken | `[TC][seems-broken]` | flaky가 아니고 서로 다른 PR 3개 이상에서 실패했다. 그리고 14일 실패율이 20% 이상이거나 다른 PR의 통과가 3회 미만이다. 최근 72시간에 실패가 있으면 72시간 실패율이 20% 이상이거나 통과가 0회인 경우도 포함한다 | 재실행으로는 해결되지 않는다. TC·엔진·CI 환경 중 어디를 고칠지 정한다 |

- seems-broken은 실패 기록만 보고 붙인 분류다. 원인(TC 결함, 엔진 결함, CI 환경)은 Sub-task 본문과 아래 표의 구분 열에 적는다.
- 제목 태그는 등록 시점의 분류다. 이후 실패율이 바뀌어도 태그는 바꾸지 않는다. 현재 통과·실패 횟수는 이 이슈의 "develop TC P/F 현황" 댓글에서 갱신한다.
- 기준 스냅샷: 2026-12-03 03:51 KST, develop HEAD `09a34bf50c` (flaky 최초 등록 기준)

## 운영 방식

- TC 하나에 Sub-task 하나를 만든다. Sub-task 제목에는 유형 태그와 TC 파일명을 넣어 TC 이름으로 검색되게 한다.
- 같은 CI run에서 함께 실패했거나 원인이 같은 TC들은 Sub-task끼리 `relates`로 연결한다.
- 매월 새 추적 이슈를 만들고 이전 달 이슈와 `relates`로 연결한다. 이미 열린 Sub-task가 있는 TC는 새로 만들지 않고 기존 Sub-task를 참조한다.
- 담당자는 이 이슈의 담당자가 Sub-task별로 배분한다.

## 하위 이슈 (Sub-task 31건)

트리아지 참고용 초기 분류: **엔진 의심**(6건, core/assert/Internal error·출력 오염 의심), **경계**(10건, 엔진·TC 원인 미확정), **TC 수정**(13건, TC 스크립트·정답 결함 유력), **CI 환경 의심**(2건, CI 러너에서만 재현되는 실행 환경 문제 유력).

| 이슈 | 유형 | 구분 | TC | 증상 |
|---|---|---|---|---|
| CBRD-28579 | seems-broken | CI 환경 의심 | `cbrd_27139.sh` | CI에서 gdb inferior call이 `Couldn't write extended state status`로 실패해 `qo_plan_cmp`를 호출하지 못하고, 모든 PR의 test_shell을 실패시킨다. `cbrd_27494.sh`(CBRD-28606)와 같은 오류 |
| CBRD-28584 | flaky | 엔진 의심 | `24_error_viewtable_percent_type_parameter.sql` | PL/CSQL 프로시저의 둘째 DBMS_OUTPUT 줄에 첫째 줄의 문자열 리터럴이 간헐적으로 찍힌다 |
| CBRD-28585 | flaky | 경계 | `bug_bts_5492.sh` | CAS가 1개인 브로커에서 실행 중 CAS가 재시작된 뒤 요청이 시간 초과되고 60초 동안 CAS가 다시 뜨지 않는다 |
| CBRD-28586 | flaky | 엔진 의심 | `bug_bts_7452.sh` | CBRD-27581 이후 checkdb를 SIGINT로 중단하면 서버 로그에 인덱스 OID 개수 불일치 Internal error가 남는다 |
| CBRD-28587 | flaky | 경계 | `bug_bts_8907.sh` | 서버 재시작 뒤 10초 동안 CCI 클라이언트가 -224만 받고 다시 prepare하지 못한다 |
| CBRD-28588 | flaky | TC 수정 | `cbrd_21737.sh` | statdump를 종료한 직후 확인한 stat.log가 비어 있다 |
| CBRD-28589 | flaky | TC 수정 | `cbrd_23768.sh` | PID 부분 문자열 grep이 다른 프로세스와 맞아 Test 1.2가 잠금 경합으로 오판한다 |
| CBRD-28590 | flaky | TC 수정 | `cbrd_24642.sh` | 잘못된 비밀번호 로그인의 expect 로그에서 오류 문장 끝의 마침표나 줄바꿈이 빠진다 |
| CBRD-28591 | flaky | 경계 | `cbrd_25369.sh` | 같은 NET_BUF_SIZE 값의 단위 표기 8개 중 하나에서 fetch 횟수가 0으로 집계된다 |
| CBRD-28592 | flaky | TC 수정 | `cbrd_26896_b.sh` | TC 전용 브로커 포트(474xx)에 연결하지 못해 질의 대체 검사가 모두 NOK가 된다 |
| CBRD-28593 | flaky | 엔진 의심 | `cbrd_27099.sh` | 원격 DML이 페이지 래치 대기 시간 초과로 실패해 커밋 직후 가시성 검사가 NOK가 된다 |
| CBRD-28594 | flaky | 엔진 의심 | `cbrd_27286.sh` | 서버 기동 중 PL 서버 감시 상태 assert로 cub_server가 core를 남기고 기동에 실패한다 |
| CBRD-28595 | flaky | 엔진 의심 | `cbrd_28061.sh` | fault_injection_ids를 끈 직후 vacuum 스레드가 sysprm_find_fi_code_in_integer_list에서 core를 남긴다 |
| CBRD-28596 | flaky | 경계 | `cbrd_28307.sh` | 첫 라운드에서 CDC 클라이언트가 4초 동안 로그 항목을 하나도 추출하지 못한다 |
| CBRD-28597 | flaky | TC 수정 | `code_coverage/2.sh` | 고정 sleep 뒤 두 번째 세션 csql이 아직 남아 있어 잠금 시나리오 하나가 Failed가 된다 |
| CBRD-28598 | flaky | 경계 | `tran_info.sh` | loaddb 실행 중 트랜잭션 목록에 loaddb가 아닌 행이 섞여 판정이 실패한다 |
| CBRD-28606 | seems-broken | CI 환경 의심 | `cbrd_27494.sh` | CI에서 gdb가 붙잡은 cub_master 스레드에서 함수를 호출하지 못해 판정 8개 중 6개가 매번 NOK가 된다 |
| CBRD-28607 | flaky | TC 수정 | `01_fetch_gate_probes.sql` | 재실행 CI에서 앞선 TC들이 남긴 세션 변수가 20개 한도를 채워 set @p가 -1071로 실패한다 |
| CBRD-28608 | flaky | 경계 | `bug_bts_5452.sh` | broker status 출력에 NUL 바이트가 섞이면 grep이 0건으로 세어 CAS 10개 확인이 NOK가 된다 |
| CBRD-28646 | flaky | TC 수정 | `bug_bts_8363.sh` | broker 로그 재생 뒤 broker1_1.sql.log에서 auto_commit 기록을 찾지 못해 간헐적으로 NOK가 된다 |
| CBRD-28729 | flaky | 경계 | `cbrd_28403.sh` | S2에서 holder 롤백 뒤 비상 경로가 3~6회 실행되어 `cbrd_28403-23`이 간헐적으로 실패한다 |
| CBRD-28730 | flaky | 경계 | `02_hash_join_mode.sql` | 재실행 CI의 TC 3-3-1에서 런타임 필터 유지와 Phase 2 역할 반전(`reversed: true`)이 간헐적으로 바뀐다 |
| CBRD-28731 | flaky | 엔진 의심 | `cbrd_22509.sh` | 온라인 인덱스 생성 중 서버 종료 시 `vacuum_finalize`에서 어서션 코어가 간헐 발생한다 |
| CBRD-28732 | flaky | 경계 | `view03.sh` | CDC 클라이언트 `view03.c`가 5회 추출 루프 안에 19개 이벤트를 모두 받지 못하고 성공 종료한다 |
| CBRD-28733 | flaky | TC 수정 | `02_rebuild_lib.sh` | 백그라운드 backupdb 대기 루프의 PID grep 결함으로 비교와 복구가 경쟁 상태로 실패한다 |
| CBRD-28777 | seems-broken | TC 수정 | `cbrd_27239_roundtrip.sh` | 2026-12-08에 추가된 unloaddb 경고 검사(판정 20~24)가 경고를 t_par, t_ref, t_any 순으로 기대하지만 엔진은 t_any, t_par, t_ref 순으로 내서 매번 NOK가 된다 |
| CBRD-28778 | flaky | TC 수정 | `bug_bts_7456_1.sh` | 고정 sleep 뒤 PID 부분 문자열 grep으로 한 csql 잔존 판정이 간헐적으로 Failed가 되어 Locks Check Test 하나가 NOK가 된다. CBRD-28597, CBRD-28589와 같은 결함 유형 |
| CBRD-28826 | seems-broken | TC 수정 | `cbrd_28399.sh` | CBRD-28312(#9033) 이후 서버 DML이 12400바이트 행을 스레드별 16KB 레코드 버퍼에 담아, failsize로 주입하려던 12400/12404바이트 malloc이 일어나지 않고 시나리오 2~6과 8~12가 매번 NOK가 된다 |
| CBRD-28827 | seems-broken | TC 수정 | `cbrd_28680.sql` | CBRD-27980(#8992)의 NATURAL JOIN 공통 컬럼 병합 뒤 Case 10의 `SELECT * ... ORDER BY 1, 4`가 3열 결과에 대해 -494로 실패한다. 같은 날 갱신된 NATURAL JOIN TC 묶음(cubrid-testcases #4817)에서 빠졌다 |
| CBRD-28828 | flaky | TC 수정 | `6670.sql`, `num_minmax.sql`, `test_to_number_QA.sql` (medium `_02_xtests`) | CTP 출력 형식 변경(cubrid-testtools #820, 2026-12-10) 뒤 FLOAT·NUMERIC 표기가 medium 답지의 지수 표기와 달라 새 CTP에서는 매번 NOK가 된다. sql 답지만 갱신(cubrid-testcases #4938)되었다 |
| CBRD-28829 | flaky | 경계 | `cbrd_22721.sql` | BENCHMARK 실행 시간을 0이나 다른 BENCHMARK 결과와 비교하는 판정이 드물게 NOK가 된다 |

## 기존 이슈로 대응 중인 TC (30건)

Sub-task를 만들지 않고 TC 레지스트리에 기존 이슈를 연결했다. CBRD-28380, CBRD-27773, CBRD-28578, CBRD-27240은 이 이슈와 `relates`로 연결했다. CBRD-28579는 처음에 기존 이슈로 연결했으나 2026-12-04에 이 이슈의 Sub-task로 옮겼다.

| 대응 이슈 | 유형 | TC | 비고 |
|---|---|---|---|
| CBRD-28380 | flaky | `01_normal_grant_revoke.sql`, `07_permission_with_recursive.sql`, `12_db_stored_procedure_view_permission.sql`, `1061.sql`, `1009.sql`, `cbrd_27927.sql` | 같은 shard에서 먼저 실행된 cbrd_27742_02.sql이 cub_server를 중단시킨 뒤 함께 실패했다 |
| CBRD-27773 | flaky | `cbrd_21506_dml_07.sh` | 같은 assert(0) 분기 |
| CBRD-28426 | flaky | `cbrd_26431.sql`, `invisible_plcsql.sql`, `cbrd_27742_02.sql` | 수정됨(2026-12-02, 2026-12-04). 실패한 엔진 커밋에는 수정이 없었다. `cbrd_27742_02.sql`의 실패는 CBRD-28380으로 보고됐고, CBRD-28380은 이 이슈의 중복으로 해결됐다 |
| CBRD-28288 | flaky | `cbrd_27650.sh` | TC 수정(2026-11-26) 후 423회 통과, 실패 0회 |
| CUBRIDQA-1136 | flaky | `bug_xdbms_sus1468.sh` | TC 회귀. TC #5331(2026-12-02)로 수정됨. 2026-12-04 실패(PR #8404)는 수정 전에 만든 PR별 TC 브랜치에서 실행된 것이다 |
| CBRD-28578 | flaky | `cbrd_26659_oos_insert_select.sql`, `cbrd_26659_oos_large_keys.sql`, `cbrd_26659_oos_read_relations.sql`, `cbrd_26659_oos_schema.sql`, `cbrd_26659_oos_schema_materialize.sql`, `cbrd_26659_oos_record_boundaries.sql`, `cbrd_26659_oos_representation.sql`, `cbrd_26659_oos_schema_rewrites.sql`, `cbrd_26659_oos_storage_policy.sql`, `cbrd_26659_oos_string_compression.sql`, `cbrd_26659_oos_transactions.sql`, `cbrd_26659_oos_triggers.sql` | `cbrd_26659_oos_fk_actions.sql`과 `cbrd_26659_oos_read_relations.sql`이 OOS 파일 페이지 할당 중 `pgbuf_fix` NEW_PAGE assert로 cub_server를 중단시킨 뒤 같은 shard(sql/09)의 뒤 OOS 케이스들이 함께 실패했다. 수정 PR #8903 머지 전까지 재발할 수 있다 |
| CBRD-27240 | seems-broken | `cbrd_27240.sh` | TC(cubrid-testcases-private-ex #5352)가 엔진 PR #8886보다 먼저 머지되어 수정 전 엔진에서 매번 실패했다. TC #5404(2026-12-04)로 되돌렸고, 되돌리기 전에 만든 PR별 TC 브랜치에서는 계속 실패할 수 있다 |
| CBRD-28239 | seems-broken | `cbrd_28239.sql` | 해시 조인 `show trace` 출력 변경(CBRD-28345, #8863)에 맞춘 정답 갱신(cubrid-testcases #4755, 2026-12-08 머지)으로 해결됨 |
| CBRD-28520 | flaky | `bug_bts_12516.sh` | TC 수정(cubrid-testcases-private-ex #5513, 2026-12-07 머지)으로 `DB_CLASS` 3-way 조인 조회를 경량화해 해결됨. 수정 커밋 이후 실패 0회 |
| CBRD-28643 | seems-broken | `cbrd_28643.sql` | CBRD-28642 엔진 변경(#8947, 2026-12-09 머지)이 타입 검사에서 잘린 outer join의 ON 조건을 `ON 1 <> 0`으로 출력하게 바꿔, Case 5 실행 계획의 질의문 줄이 정답(cubrid-testcases #4722)과 달라졌다. 이 변경을 포함한 엔진에서는 51회 모두 실패해 develop 기반 PR마다 `test_sql`이 실패한다. 정답 갱신 PR cubrid-testcases #4912로 대응 중(2026-12-10 기준 미머지) |
| CBRD-27966 | seems-broken | `cbrd_27966.sh`, `cbrd_27966_1.sh` | TC를 엔진 수정 #8534와 함께 다시 넣었다(cubrid-testcases-private-ex #5490, 2026-12-09). 이후 실패는 수정 전 develop에 기반한 PR 엔진 1건뿐이고, 수정을 포함한 엔진에서는 14회 모두 통과했다. 해당 PR을 develop에 rebase하면 해소된다 |

## 추적 대상에서 뺀 TC (158건)

`_016_insert.sql`, `_017_md5.sql`, `_018_space.sql`, `_019_elt.sql`: PR 기준 커밋이 오래되어, 새로 추가된 회귀 TC(`sql/_13_issues/_26_2h`)가 그 엔진 수정이 없는 PR 빌드에서 cub_server를 중단시켰고, 같은 shard의 이 TC들이 함께 실패했다. 해당 PR을 develop에 rebase하면 해소된다. 2026-12-03의 `_016_insert.sql` 실패(PR #8886)도 같은 방식으로, CBRD-28500 수정(#8872)이 없는 엔진에서 `cbrd_28500.sql`이 cub_server를 중단시킨 뒤 함께 실패했다.

`_014_repeat.sql`, `_015_substring_index.sql`, 그리고 `sql/_13_issues/_26_2h`의 `cbrd_28242.sql`, `cbrd_28249.sql`, `cbrd_28255.sql`, `cbrd_28283.sql`, `cbrd_28295.sql`, `cbrd_28298.sql`, `cbrd_28321.sql`, `cbrd_28325.sql`, `cbrd_28365.sql`, `cbrd_28372.sql`, `cbrd_28413.sql`, `cbrd_28426.sql`, `cbrd_28452.sql`, `cbrd_28455.sql`, `cbrd_28532.sql`, `cbrd_28549.sql`, `cbrd_28551.sql`, `cbrd_28552.sql`: 같은 방식이다(2026-12-04, 2026-12-08, 2026-12-09, 2026-12-10 재확인). 실패한 run마다 새 회귀 TC가 그 엔진 수정이 없는 PR 빌드에서 cub_server를 중단시켰고, 같은 shard의 뒤 TC들이 -581/-493/-494/-995로 함께 실패했다. 중단시킨 TC는 시기별로 `cbrd_28413.sql`(CBRD-28413 수정 #8791 없음), `cbrd_28500.sql`(#8872 없음), `cbrd_28394.sql`(#8828 없음), `cbrd_28426.sql`(#8887 없음), `cbrd_28237.sql`(CBRD-28237 수정 #8904 없음), `cbrd_28451.sql`(CBRD-28451 수정 #8862 없음), `cbrd_28447.sql`(CBRD-28447 수정 #8859 없음), `cbrd_28566.sql`(CBRD-28566 수정 #8893 없음), `cbrd_28569.sql`(CBRD-28569 수정 #9027 없음), `cbrd_28561.sql`(CBRD-28561 수정 #8888 없음), `cbrd_28629.sql`(CBRD-28629 수정 #8938 없음), `cbrd_28680.sql`(CBRD-28680 수정 #9053 없음)이다. 해당 PR을 develop에 rebase하면 해소된다.

`cbrd_28371.sql`, `cbrd_28390.sql`, `cbrd_28454.sql`: `cbrd_28371.sql`은 1건의 수정 전 엔진, 59건의 정답 갱신(cubrid-testcases #4535, 11-27) 이전 TC 브랜치, 최근 6건의 `cbrd_28232`/`cbrd_28206`/`cbrd_28345_spill_exchange`/`cbrd_28237` 코어 직후 `-581/-493/-677` 동반 실패로만 구성되었다. `cbrd_28454.sql`은 5건의 수정(#8802) 미반영 PR과 4건의 동반 실패, `cbrd_28390.sql`은 4건 모두 `cbrd_28345_spill_exchange`/`cbrd_28237` 코어 직후 동반 실패다.

`cbrd_28271.sh`: TC 수정(cubrid-testcases-private-ex #5343, 2026-12-02) 전의 TC 커밋으로 실행한 CI에서만 `NOK page : free 1152`로 실패했다. 2026-12-02 밤의 실패는 수정 전 develop 커밋을 다시 검증한 실행이다. 수정 후 TC 커밋으로는 77개 엔진 커밋에서 86회 모두 통과했다. 원래 이슈 CBRD-28271은 해결됨.

**CTP 답지 통합 이후 오래된 PR별 TC 브랜치 (sql TC 130개, 2026-12-11 확인)**: CUBRID/cubrid-testtools #820과 cubrid-testcases #4938(`bfe6a0dcd`, CUBRIDQA-1704, sql `.answer_cci` 삭제와 답지 수정)이 2026-12-10 07:56Z에 함께 머지됐다. 그 뒤 `bfe6a0dcd` 이전 develop에 기반한 PR별 TC 브랜치(`tc/pr-N`)로 실행한 sql CI가 옛 답지와 비교되어 실패했다. 러너마다 새 CTP를 받은 시점이 달라 같은 커밋에서 통과와 실패가 섞였고, 그래서 flaky로 분류됐다. 130개 TC의 머지 이후 실패 1,762회는 모두 `bfe6a0dcd`가 없는 TC 브랜치에서 났고, `bfe6a0dcd`를 포함한 TC 브랜치에서는 실패 0회, 통과 3,609회다. 대상은 `sql/_04_operator_function`(형 변환·산술·집계 함수 1xxx 계열), `sql/_27_banana_qa/issue_5765_timezone_support`, `sql/_17_sql_extension2`(alter change type, 날짜 함수), `sql/_22_news_service_mysql_compatibility`(zero date, hex, ascii), `sql/_13_issues`의 `bug_3203.sql`, `bug_4220.sql`, `bug_bts_4679.sql`, `bug_bts_6247.sql`, `bug_bts_7435.sql`, `bug_bts_12960.sql`, `bug_bts_13090.sql`, `cbrd_26518.sql`, `cbrd_27337.sql`, `cbrd_28321.sql`, 그리고 `cbrd_28289.sql`, `cbrd_27819.sql`, `413-2.sql` 등이다. 엔진·TC 결함이 아니며, 실패한 PR의 `tc/pr-N` 브랜치를 최신 cubrid-testcases develop 위로 rebase하면 해소된다. `cbrd_28325.sql`의 2026-12-10 실패 1회는 develop이나 PR에 없는 실험용 엔진을 수동으로 전체 실행한 run(같은 shard 87개 실패)이다.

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

## 하위 이슈 (Sub-task 43건)

트리아지 참고용 초기 분류: **엔진 의심**(6건, core/assert/Internal error·출력 오염 의심), **경계**(15건, 엔진·TC 원인 미확정), **TC 수정**(20건, TC 스크립트·정답 결함 유력), **CI 환경 의심**(2건, CI 러너에서만 재현되는 실행 환경 문제 유력).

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
| CBRD-28869 | flaky | TC 수정 | `_enhance_csql03.sh` | csql `;k`로 트랜잭션을 끝낸 뒤 검사 4에서 `2(...)` 행이 기준(2개)보다 하나 더 세어져 간헐적으로 NOK가 된다. 백그라운드 csql 종료를 기다리지 않는 TC 경쟁 상태로 추정 |
| CBRD-28870 | flaky | TC 수정 | `bug_bts_6279.sh` | `ps \| grep 6279`로 찾은 프로세스를 `kill -9`할 때, 이름에 6279가 들어간 CI 러너의 임시 실행 스크립트까지 종료해 결과가 비어 실패한다. CBRD-28589와 같은 PID grep 결함 유형 |
| CBRD-28871 | flaky | TC 수정 | `check_option.sh` | CBRD-28240 이후 unloaddb fetcher와 ALTER를 함께 돌리는 케이스 62가 rc 파일 수정 시각 비교(`-nt`)에서 간헐적으로 NOK가 된다. unloaddb가 잠금을 푼 뒤 종료하기 전에 DDL 쪽 파일이 먼저 쓰이는 경쟁 상태로 추정 |
| CBRD-28872 | flaky | TC 수정 | `joins10.sql`, `joins12.sql` (medium `_02_xtests`) | ORDER BY 없는 조인 결과의 두 행 순서가 CI의 케이스 단위 재실행에서만 뒤바뀌어 NOK가 된다(케이스 단위 10회 모두 실패, 디렉터리 단위 493회 모두 통과) |
| CBRD-28882 | seems-broken | 경계 | `13_sum_avg.sql`, `1_cast.sql`, `4_mod.sql`, `3_select_into_param_insert.sql` (`cbrd_26006_float_numeric`) | CUBRID/cubrid-testcases#3208 머지 이후 `test_sql`·`test_sql_by_cci`에서 DOUBLE·NUMERIC 반올림·표기가 답지와 달라 3/3 실패한다 (원본 이슈 CBRD-26006) |
| CBRD-28883 | flaky | 경계 | `cbrd_23990_qcache_overflow.sh` | 동시 질의 후 `;info qcache`와 `cubrid plandump`의 캐시 목록(3개 중 1개)이 달라 간헐적으로 NOK가 된다 |
| CBRD-28884 | flaky | 경계 | `bug_bts_14288.sh` | `kill 1,2;` 직후 후속 `;kill` 출력에 1번 트랜잭션이 `ACTIVE`로 남아 간헐적으로 NOK가 된다 |
| CBRD-29013 | seems-broken | TC 수정 | `cbrd_28114.sql` | CBRD-28116(#8941) 머지 11분 전 엔진으로 만든 answer라 Case 1의 MIN/MAX·ROWNUM 질의 계획에서 더는 생기지 않는 `v.x is not null` 조건을 기대해, TC 머지(2026-12-15) 이후 42회 모두 실패한다(결과 행은 같다) |
| CBRD-29014 | flaky | TC 수정 | `bug_bts_5342.sh` | 자정(KST)을 넘겨 실행되면 `_lginf`의 날짜를 버리고 시각만으로 아카이브 삭제 간격을 계산해 CASE 2 판정이 실패한다(실패 7건 중 6건). 1건은 CASE 1 아카이브 미삭제로 원인 미확인 |
| CBRD-29015 | flaky | 경계 | `cbrd_27701.sql` | 외부 테이블 `tb`의 `i_tb_cd` 인덱스 스캔이 간헐적으로 `(bitmap heap scan)`으로 계획되어 질의 계획이 정답과 달라진다(같은 엔진에서 PASS/FAIL 혼재, 2026-12-14부터) |
| CBRD-29080 | flaky | 경계 | `bug_bts_13355.sh` | 동시 삽입·삭제 부하가 쓴 PERMANENT DATA 페이지 수(`used_page`)가 15,936~16,128로 판정 기준 13,376을 넘어 간헐적으로 NOK가 된다(현재 판정 로직에서 2회, 같은 엔진에서 PASS/FAIL 혼재). 페이지 재사용 타이밍 편차인지 엔진 동작인지 미확인 |
| CBRD-29081 | flaky | TC 수정 | `with_dml_2.sh` | 서버측 loaddb가 동시 DML보다 먼저 끝난 빠른 실행(약 22초, 통과 중앙값 30초)에서 scenario 2의 `delete`가 기대한 대로 중단되지 않고 성공해 행 수가 answer와 달라진다(2026-12-15부터 2회) |

## 개발팀 분석·수정 이슈 (CBRD 5건)

엔진 의심(`Correct Error`, `QA Scenario: Required`) 및 경계(`Task`, `QA Scenario: Not Required`) 건을 독립 `CBRD` 이슈로 등록해 이 이슈와 `Relates`로 연결했다(2026-12-10 합의 이후 독립 이슈 방식). 위 `하위 이슈 (Sub-task 43건)` 표는 그대로 둔다.

| 이슈 | 유형 | 구분 | TC | 증상 |
|---|---|---|---|---|
| CBRD-29186 | flaky | 경계 | `cbrd_24436.sh` | CCI 다중 스레드 case 7에서 DML 문장 하나가 오류를 반환해 NOK가 된다(3회, develop 수동 실행 1회 포함). TC가 오류 코드를 출력하지 않고 서버 로그도 남지 않아, 예상 가능한 동시성 오류인지 엔진 오류인지 미확인 |
| CBRD-29187 | flaky | 경계 | `cbrd_25817.sh` | `cub_pl`을 `kill -9`로 끄고 고정 2초 뒤 보낸 `call session_test_1();`의 `Result`가 20초 안에 나오지 않는다(2회, 같은 엔진에서 통과·실패 혼재 2건). 실패 시 csql 출력이 지워져 재시작 전 호출 오류인지 응답 지연인지 미확인 |
| CBRD-29211 | flaky | 경계 | `cbrd_28802.sh` | 판정 3에서 serial `z0`와 `z1k`의 `RVHF_SERIAL_UPDATE_PARTIAL` 최대 redo 길이가 16/24바이트로 엇갈려 NOK가 된다(2026-12-16 TC 추가 뒤 9회, PR 6개와 develop 수동 실행 1회, 양방향). 로그 구간에 다른 레코드가 들어온 TC 문제인지 같은 쓰기의 부분 redo 길이가 달라지는 엔진 동작인지 미확인 |
| CBRD-29295 | flaky | 경계 | `cbrd_28270.sh` | S1 판정 6에서 `11 10 10 10`으로 붙은 busy 세션 중 하나가 질의 시작 10~30초 뒤 다른 connection worker로 옮겨져 NOK가 된다(2026-12-09 ~ 2026-12-23 실패 실행 141개 / 통과 실행 1,035개, PR 100개). worker마다 통계 전송 간격이 달라 load 차이가 잠시 2 이상이 된다는 가설이 있으나, TC 조건이 엄격한 것인지 엔진이 막아야 할 이동인지 미확인 |
| CBRD-29366 | flaky | 경계 | `bug_bts_10041.sh` | SHARD 브로커의 1초 제한에 걸리지 않아야 할 짧은 질의 연결 20개 중 하나가 함께 중단되어 NOK가 된다(2026-11-26 이후 6회, PR 6개, 매번 정확히 하나. PR #9443은 같은 엔진에서 통과·실패 혼재). 로그가 남지 않아 CI 부하로 1초를 넘긴 것인지 엔진이 다른 질의를 중단한 것인지 미확인 |

## 검증팀 요청 이슈 (CUBRIDQA 12건)

TC 결함이 분명한 건을 `CUBRIDQA` `Task`로 등록하고 이 이슈와 `Relates`로 연결했다(2026-12-10 합의 이후 독립 이슈 방식).

| 이슈 | 유형 | 구분 | TC | 증상 |
|---|---|---|---|---|
| CUBRIDQA-1807 | flaky | TC 결함 | `cbrd_28922.sh` | 서버를 SIGKILL로 멈춘 뒤 일부 csql 세션 출력에 두 가지 연결 끊김 문구가 없어 11번 recovery 판정만 NOK가 된다(16개 중 10~15개, 2026-12-16 추가 후 10회 실패 / 133회 통과, PR 9개). 복구 뒤 행·인덱스·checkdb 검증은 모두 통과 |
| CUBRIDQA-1808 | flaky | TC 결함 | `cbrd_28171.sh` | 300회 INSERT 안에 래치 승격 타임아웃(-76)이 재현되지 않으면 서버가 정상이어도 "the path was not tested" NOK를 낸다(PR #9327 run 50075205235, 같은 빌드 재실행에서 통과) |
| CUBRIDQA-1812 | flaky | TC 결함 | `bug_xdbms913.sh` | `backuptime_lv3`를 초 단위로 기록한 직후 커밋한 10000건이 같은 초에 끝나면 `restoredb --up-to-date`가 그 커밋까지 재생해 행 수가 20000이 된다(14일 실패 18회 / 통과 1,374회, PR 13개, strict 묶음 5건) |
| CUBRIDQA-1813 | flaky | TC 결함 | `cbrd_22220.sh` | trace 통계 줄이 두 종류로만 나뉘면 "이미 오름차순이면 누적"이라는 정렬 비교가 누적 없이도 NOK를 낸다(2026-12-18 실행 3개, PR 3개, strict 묶음 2건) |
| CUBRIDQA-1820 | flaky | TC 결함 | `bug_bts_825.sh` | expect 스크립트가 앞 명령의 `csql>` 프롬프트를 보고 `;exit`를 일찍 보내, 결과에 `;exit` 한 줄이 더 남아 답지와 달라진다(2026-12-08 이후 8회 실패 / 1,352회 통과, PR 7개와 develop 수동 실행 1회) |
| CUBRIDQA-1821 | flaky | TC 결함 | `_06_partition_extend.sh` | vacuum이 레코드의 insert MVCCID를 지우면 줄어드는 `Avg_rec_len`(16~24)을 고정값 24와 비교한다(2026-12-08 이후 8회 실패 / 1,359회 통과, PR #9349는 같은 엔진에서 통과·실패 혼재) |
| CUBRIDQA-1822 | flaky | TC 결함 | `cbrd_27509.sql` | Case 10이 `ORDER BY` 없는 `LIMIT 1`의 결과를 처음 넣은 행으로 고정했다(2026-12-22 TC 추가 후 8회 실패 / 92회 통과, PR 7개, PR #9406은 같은 엔진·TC에서 통과·실패 혼재) |
| CUBRIDQA-1823 | flaky | TC 결함 | `cbrd_27019.sh` | 시나리오 2에서 값 추출 중에 끝난 `ALTER SERIAL`이 3회에 그쳐 하한 4회에 못 미친다(2026-12-08 이후 2회 실패 / 1,360회 통과). 값의 중복·누락 검사는 모두 통과 |
| CUBRIDQA-1824 | flaky | TC 결함 | `cbrd_29180.sh` | 강제 종료한 `cub_server`가 `csql -S` 시작 전에 볼륨 잠금을 놓으면 "bug path not reached" NOK를 낸다(2026-12-22 TC 추가 후 2회 실패 / 17회 통과). 복구·checkdb 검사는 모두 통과 |
| CUBRIDQA-1825 | flaky | TC 결함 | `width_bucket_numeric_err.sql` | `ORDER BY` 없는 63~84줄 `SELECT`들이 heap scan 순서 변동으로 19·20번째 행 또는 15번째 행 순서가 뒤바뀌어 간헐 실패한다(PR #9305 동일 head에서 1실패·1통과, 누적 2실패 / 4,272통과 및 `test_sql_by_cci` PR #8837 사례) |
| CUBRIDQA-1827 | flaky | TC 결함 | `_enhance_b2.sh` | 실행 시간 순으로 정렬되는 `broker_log_top -t` 출력에서 같은 `DROP TABLE` 두 개를 나온 순서대로 비교해, 실행 시간이 뒤바뀌면 NOK가 된다(14일 10회 실패 / 1,357회 통과, PR 10개, 2026-12-23에만 5회). 2026-12-08 CBRD-27951의 답지 변경으로 두 문장의 번호가 달라지면서 드러났다 |
| CUBRIDQA-1828 | flaky | TC 결함 | `bug_bts_5933.sh` | `ulimit -v`를 건 셸에서 java로 된 코어 분석 도구를 실행해, 노드의 여유 메모리가 적으면 분석이 실패하고 의도한 코어를 지우지 못해 NOK가 된다(2026-12-23 2회 실패, develop 실행 1회 포함 / 14일 1,374회 통과). TC의 판정 자체는 OK |

## 기존 이슈로 대응 중인 TC (39건)

Sub-task를 만들지 않고 TC 레지스트리에 기존 이슈를 연결했다. CBRD-28380, CBRD-27773, CBRD-28578, CBRD-27240, CBRD-28782는 이 이슈와 `relates`로 연결했다. CBRD-28579는 처음에 기존 이슈로 연결했으나 2026-12-04에 이 이슈의 Sub-task로 옮겼다.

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
| CBRD-28782 | flaky | `cbrd_27287.sh` | fix 확인 라운드(검증 3~12) 중 하나가 "only the callback channel may wait"로 NOK가 되는 엔진 한계를 CBRD-28782가 다룬다(수정 PR #9175 진행 중, 2026-12-14 확인). 14일 74회 실패 / 432회 통과, develop 전체 실행에서도 실패 |
| CBRD-28592 | flaky | `cbrd_26896_d.sh` | 공통 스크립트의 고정 포트 대역(47400~) 충돌(`port 47402 (qr_dml) is already in use`)로 DB 생성 전에 실패했다. `cbrd_26896_b.sh`와 같은 원인 |
| CBRD-28604 | seems-broken | `cbrd_28482.sh` | CBRD-28604(#9018)가 보관 컴파일 크기를 줄여 검증 71의 RSS 증가량이 하한 24576KB 아래로 내려갔다. TC 수정(cubrid-testcases-private-ex #5760, 2026-12-11)으로 하한을 낮춘 뒤 101회 모두 통과했다. 그 전 develop에 기반한 PR별 TC 브랜치와 같은 구간 develop 재실행에서만 실패하며, develop에 rebase하면 해소된다 |
| CBRD-29081 | flaky | `with_dml_1.sh` | `with_dml_2.sh`와 같은 원인. PR #9225, #9331에서 scenario 2의 첫 `delete`가 중단되지 않아 `count(*)`가 999999가 됐다(실패 실행 약 22.7초, 통과 중앙값 29.8초). 2026-12-18 TC 레지스트리 연결 |
| CBRD-29081 | flaky | `with_ddl_2.sh` | `with_dml_2.sh`와 같은 구조. 2026-12-17 이후 PR 5개에서 5회, 모두 scenario 2(`create index`)가 loaddb와 겹치지 않아 중단되지 않고 `Execute OK`가 됐다(실패 실행 23.7~31.9초, 통과 분포 하위 3.3%). 2026-12-21 TC 레지스트리 연결 |
| CBRD-29180 | flaky | `cbrd_25660.sh` | CBRD-29147(#9332) 머지 뒤 149회 중 4회(develop 수동 실행 1회 포함) `cub_server`를 `kill -9`로 끈 직후 `cubrid server start`가 "is running"을 출력하고 시작하지 않았다. 머지 전 3,136회는 모두 통과. 2026-12-21 TC 레지스트리 연결(CBRD-29180은 이 이슈와 `Relates`) |
| CUBRIDQA-1136 | flaky | `hide_cubrid_replay.sh` | `cubrid_replay`가 비밀번호를 가린 `ps` 출력을 한 번도 잡기 전에 끝나면, 가려지기 전 출력(`test1`, `cubrid`)이 그대로 판정에 쓰여 NOK가 된다(2026-11-26 이후 5회, 14일 실패 3회 / 통과 1,370회, 같은 엔진 통과·실패 혼재 1건). 이 TC의 대기 반복을 넣은 열린 CUBRIDQA-1136(cubrid-testcases-private-ex #4427)에 연결. 2026-12-22 TC 레지스트리 연결(CUBRIDQA-1136은 이 이슈와 `Relates`) |
| CBRD-29180 | flaky | `bug_bts_6809.sh` | `cbrd_25660.sh`와 같은 원인. `pkill`로 서버를 끈 직후의 시작이 종료한 프로세스가 아직 쥔 볼륨 잠금 때문에 `Unable to mount disk volume`으로 실패했다. CBRD-29147 머지(2026-12-18) 전 1,055회는 모두 통과했고, 그 뒤 7회 실패 / 313회 통과다. CBRD-29180 수정(#9392, `ec98e94c48`)이 2026-12-22에 머지됐고, develop 실패 3회는 모두 이 수정이 없는 커밋이다. 2026-12-23 TC 레지스트리에 `fixed_by`로 연결 |
| CBRD-29297 | flaky | `cbrd_28286.sh` | 오류 로그가 초 경계 직후의 시각을 약 1초 이르게 찍어, 판정 2가 vacuum master가 checkpoint보다 1.007초 먼저 멈춘 것으로 계산했다(PR #9107 run 51262920354, PR #7837 run 50635924789. 두 번 모두 마지막 vacuum 줄이 `.001`초). CBRD-28286 수정(`d3a6f5d8d1`)을 포함한 엔진의 실패이며, 2026-12-14 이전 실패는 이 수정이 없는 엔진에서 났다. 2026-12-24 TC 레지스트리 연결(CBRD-29297은 이 이슈와 `Relates`) |

## 추적 대상에서 뺀 TC (247건)

`_016_insert.sql`, `_017_md5.sql`, `_018_space.sql`, `_019_elt.sql`: PR 기준 커밋이 오래되어, 새로 추가된 회귀 TC(`sql/_13_issues/_26_2h`)가 그 엔진 수정이 없는 PR 빌드에서 cub_server를 중단시켰고, 같은 shard의 이 TC들이 함께 실패했다. 해당 PR을 develop에 rebase하면 해소된다. 2026-12-03의 `_016_insert.sql` 실패(PR #8886)도 같은 방식으로, CBRD-28500 수정(#8872)이 없는 엔진에서 `cbrd_28500.sql`이 cub_server를 중단시킨 뒤 함께 실패했다.

`_014_repeat.sql`, `_015_substring_index.sql`, 그리고 `sql/_13_issues/_26_2h`의 `cbrd_28242.sql`, `cbrd_28249.sql`, `cbrd_28255.sql`, `cbrd_28283.sql`, `cbrd_28295.sql`, `cbrd_28298.sql`, `cbrd_28321.sql`, `cbrd_28325.sql`, `cbrd_28365.sql`, `cbrd_28372.sql`, `cbrd_28413.sql`, `cbrd_28426.sql`, `cbrd_28452.sql`, `cbrd_28455.sql`, `cbrd_28532.sql`, `cbrd_28549.sql`, `cbrd_28551.sql`, `cbrd_28552.sql`: 같은 방식이다(2026-12-04, 2026-12-08, 2026-12-09, 2026-12-10 재확인). 실패한 run마다 새 회귀 TC가 그 엔진 수정이 없는 PR 빌드에서 cub_server를 중단시켰고, 같은 shard의 뒤 TC들이 -581/-493/-494/-995로 함께 실패했다. 중단시킨 TC는 시기별로 `cbrd_28413.sql`(CBRD-28413 수정 #8791 없음), `cbrd_28500.sql`(#8872 없음), `cbrd_28394.sql`(#8828 없음), `cbrd_28426.sql`(#8887 없음), `cbrd_28237.sql`(CBRD-28237 수정 #8904 없음), `cbrd_28451.sql`(CBRD-28451 수정 #8862 없음), `cbrd_28447.sql`(CBRD-28447 수정 #8859 없음), `cbrd_28566.sql`(CBRD-28566 수정 #8893 없음), `cbrd_28569.sql`(CBRD-28569 수정 #9027 없음), `cbrd_28561.sql`(CBRD-28561 수정 #8888 없음), `cbrd_28629.sql`(CBRD-28629 수정 #8938 없음), `cbrd_28680.sql`(CBRD-28680 수정 #9053 없음)이다. 해당 PR을 develop에 rebase하면 해소된다.

`cbrd_28371.sql`, `cbrd_28390.sql`, `cbrd_28454.sql`: `cbrd_28371.sql`은 1건의 수정 전 엔진, 59건의 정답 갱신(cubrid-testcases #4535, 11-27) 이전 TC 브랜치, 최근 6건의 `cbrd_28232`/`cbrd_28206`/`cbrd_28345_spill_exchange`/`cbrd_28237` 코어 직후 `-581/-493/-677` 동반 실패로만 구성되었다. `cbrd_28454.sql`은 5건의 수정(#8802) 미반영 PR과 4건의 동반 실패, `cbrd_28390.sql`은 4건 모두 `cbrd_28345_spill_exchange`/`cbrd_28237` 코어 직후 동반 실패다.

`cbrd_28271.sh`: TC 수정(cubrid-testcases-private-ex #5343, 2026-12-02) 전의 TC 커밋으로 실행한 CI에서만 `NOK page : free 1152`로 실패했다. 2026-12-02 밤의 실패는 수정 전 develop 커밋을 다시 검증한 실행이다. 수정 후 TC 커밋으로는 77개 엔진 커밋에서 86회 모두 통과했다. 원래 이슈 CBRD-28271은 해결됨.

**CTP 답지 통합 이후 오래된 PR별 TC 브랜치 (sql TC 130개, 2026-12-11 확인)**: CUBRID/cubrid-testtools #820과 cubrid-testcases #4938(`bfe6a0dcd`, CUBRIDQA-1704, sql `.answer_cci` 삭제와 답지 수정)이 2026-12-10 07:56Z에 함께 머지됐다. 그 뒤 `bfe6a0dcd` 이전 develop에 기반한 PR별 TC 브랜치(`tc/pr-N`)로 실행한 sql CI가 옛 답지와 비교되어 실패했다. 러너마다 새 CTP를 받은 시점이 달라 같은 커밋에서 통과와 실패가 섞였고, 그래서 flaky로 분류됐다. 130개 TC의 머지 이후 실패 1,762회는 모두 `bfe6a0dcd`가 없는 TC 브랜치에서 났고, `bfe6a0dcd`를 포함한 TC 브랜치에서는 실패 0회, 통과 3,609회다. 대상은 `sql/_04_operator_function`(형 변환·산술·집계 함수 1xxx 계열), `sql/_27_banana_qa/issue_5765_timezone_support`, `sql/_17_sql_extension2`(alter change type, 날짜 함수), `sql/_22_news_service_mysql_compatibility`(zero date, hex, ascii), `sql/_13_issues`의 `bug_3203.sql`, `bug_4220.sql`, `bug_bts_4679.sql`, `bug_bts_6247.sql`, `bug_bts_7435.sql`, `bug_bts_12960.sql`, `bug_bts_13090.sql`, `cbrd_26518.sql`, `cbrd_27337.sql`, `cbrd_28321.sql`, 그리고 `cbrd_28289.sql`, `cbrd_27819.sql`, `413-2.sql` 등이다. 엔진·TC 결함이 아니며, 실패한 PR의 `tc/pr-N` 브랜치를 최신 cubrid-testcases develop 위로 rebase하면 해소된다. `cbrd_28325.sql`의 2026-12-10 실패 1회는 develop이나 PR에 없는 실험용 엔진을 수동으로 전체 실행한 run(같은 shard 87개 실패)이다.

**CTP 답지 통합 cluster 재확인 (sql TC 143개, 2026-12-14)**: 위 130개는 노트 이후에도 오래된 `tc/pr-N` 브랜치에서 계속 실패해 다시 대기열에 올랐고, 같은 원인으로 뒤늦게 flaky가 된 13개(`sql/_14_mysql_compatibility_2`의 `int_to_floating_numbers.sql`, `float_to_char_nchar.sql`, `float_to_discrete_numbers.sql`(각각 일반·strict), `_002_var_pop`·`_004_var_samp`의 `1003.sql` 등 6개, `sql/_12_mysql_compatibility`의 `queryPlan_r30.sql`)가 더해졌다. 2026-12-11 이후 실패 3,422회 중 3,265회는 `bfe6a0dcd`가 없는 TC 브랜치에서 났고, 나머지 157회는 develop과 무관한 PR 고유 대량 실패 run(PR #7566 feature/package 165건, PR #9206 312건, TC 브랜치가 삭제된 PR #9122 shard 1개)에서만 났다. `bfe6a0dcd`를 포함한 TC 브랜치에서는 이 run들을 빼면 실패가 없다. 열린 PR의 `tc/pr-N` 브랜치를 rebase할 때까지 같은 실패가 계속 보고된다. 같은 날 오후에도 `bfe6a0dcd`가 없는 `tc/pr-9112` 브랜치(PR #9112, run 49189045078)에서 동일 143개가 재실행되며 다시 대기열에 올라와 재확인했다.

**PR 고유 재실패 재확인 (sql TC 99개, 2026-12-15)**: 위 CTP cluster와 `_26_2h`·문자열 함수 동반 실패 TC 99개가 2026-12-14 이후 다시 실패해 대기열에 올랐다. 새 실패는 모두 develop과 무관한 PR 고유 run 5개에서 났다. PR #8926(run 49206629703)과 PR #9017(run 49237950110)은 `bfe6a0dcd`가 없는 TC 브랜치로 돌았다. PR #9161(run 49225823403), PR #9179(run 49216505535 sql/03, `cbrd_28247_derived_table.sql`부터 `cbrd_28393.sql`까지 15개 연속 실패), PR #9134(run 49241771025 sql/03, 11개 실패)는 develop에 없는 PR 엔진 커밋에서만 실패했다. PR #9179는 같은 TC 커밋으로 이전 PR 엔진을 돌린 run 48734396557에서 통과했다. 같은 기간 develop TC 브랜치 실행에서는 99개 모두 실패가 없다. 판정은 그대로 추적 제외다.

**2026-12-16 판정**: `1_nl_join.sql`(`cbrd_26006_float_numeric/_08_query_plan_and_optimization`)은 엔진 `3ba0ee2234`(CBRD-27187, 2026-12-14) 이후 GROUP BY 계획이 바뀌어 같은 날 추가된 answer와 계획만 달랐고, TC `08c851316`(cubrid-testcases #5081, 2026-12-15)이 answer를 갱신했다. 실패 43건은 모두 이 엔진 변경을 포함하고 TC 수정은 없는 조합이었고, 수정 이후 약 50회 모두 통과해 해결된 것으로 본다(TC 레지스트리에 CBRD-27187 `fixed_by` 연결). `_008_round/1021.sql`, `_010_trunc/1021.sql`은 위 CTP 답지 통합 cluster와 같은 원인으로 다시 대기열에 올랐다(마지막 실패 run 49237950110, `bfe6a0dcd`가 없는 PR #9017 TC 브랜치). `_014_repeat.sql`의 2026-12-15 실패(PR #9242, run 49515790762)는 같은 shard에서 `cbrd_28775.sql`(CBRD-28775 수정 `deb3d3aa77` 없음)과 `cbrd_28800.sql`(CBRD-28800 수정 `66cab5ca49` 없음)이 cub_server를 core로 중단시킨 뒤의 동반 실패다.

**2026-12-17 판정**: `cbrd_28709.sql`(`sql/_13_issues/_26_2h`)은 2026-12-16 01:18Z에 엔진 #9210(CBRD-28709)과 함께 추가됐다가, #9210이 하루 먼저 머지된 #9058(CBRD-27790)과 충돌해 같은 날 05:06Z 엔진 revert #9261과 TC revert(cubrid-testcases #5114)로 함께 삭제됐다. 실패 20회(PR 17개)는 그 사이 TC를 받은 PR run과 그 시점 develop 커밋 재실행에서 났고, 지금 develop에는 이 TC가 없다(TC 레지스트리에 CBRD-28709 `origin` 연결). CBRD-28709 수정이 #9260으로 다시 들어올 때 TC도 다시 추가된다. `1025.sql`(`_01_all_types/_002_arithmetic_op`)은 위 CTP 답지 통합 cluster와 같은 원인이다. 실패 44 run은 2026-12-16의 `_008_round/1021.sql`과 같은 run 집합이고 1건(PR #7566 feature/package)을 빼면 모두 `bfe6a0dcd`가 없는 TC 브랜치에서 났으며, 마지막 실패(2026-12-14, run 49237950110) 뒤 333회 모두 통과했다.

`cbrd_28130.sql`, `cbrd_27428.sql`: feature/package 엔진(PR #7566과 그 브랜치 기반 PR #8767, #8648)에서만 실패했다. develop 대상 실패는 없다.

`cbrd_27299_plcsql.sql`: 실패 2회가 모두 같은 shard가 대량으로 실패한 run(PR #8528 397건, PR #7566 sql/09 33건)이다. `cbrd_28255.sql`의 2026-12-11 실패(PR #9178)도 같은 shard에서 바로 앞의 `cbrd_28247_derived_table.sql`이 실패한 동반 실패이며, 이 PR에는 CBRD-28247 수정이 없었다.

`bug_bts_6428.sh`: CTP `TestMonitor`의 `startTime=-1` 판정 오류로 28초 만에 정상 종료된 TC에 1200초 timeout이 잘못 붙은 1회성 러너 문제다(PR #8837, run 46894622520; 재실행 48235403524에서 32초 만에 통과, 이후 재발 없음).

**PR #9246 오래된 빌드 재실행 cluster (shell TC 44개, 2026-12-18)**: `cbrd_25619.sh`, `bug_xdbms_sus575.sh`, `issue_11161_volume.sh`, `cbrd_23843_3.sh`, `bug_bts_5106.sh`, `loaddb_CS/.../bug_bts_5106.sh`, `cbrd_26796_cubrid.sh`, `cbrd_20683.sh`, `bug_bts_5200.sh`, `cbrd_20966.sh`, `cbrd_25846.sh`, `cbrd_27743_forms.sh`, `cbrd_24103.sh`, `cbrd_28140.sh`, `cbrd_28554.sh`, `cbrd_27361.sh`, `cbrd_28628.sh`, `_01_cursor_functional.sh`, `cbrd_28609.sh`, `cbrd_26659_utility.sh`, `cbrd_28103.sh`, `cbrd_26659_cs.sh`, `cbrd_26659_sa.sh`, `cbrd_28556.sh`, `bug_xdbms3906.sh`, `bug_xdbms3999.sh`, `bug_bts_10427.sh`, `bug_bts_12217.sh`, `cbrd_27915.sh`, `cbrd_27441_partition_check.sh`, `bug_bts_8199.sh`, `bug_bts_8924.sh`, `cbrd_27389.sh`, `bug_bts_12054.sh`, `bug_xdbms3837.sh`, `bug_bts_2194.sh`, `bug_bts_4461.sh`, `bug_bts_4501.sh`, `bug_bts_9647.sh`, `bug_bts_10856.sh`, `bug_bts_7915.sh`, `bug_bts_14678.sh`, `bug_bts_16011.sh`, `cbrd_27464.sh`이 2026-12-17 하루 만에 strict flaky로 대기열에 올랐다. 원인은 PR #9246(CBRD-28903)의 run 49984865643 하나다. 이 run은 2026-12-15에 만든 빌드(엔진 `a5aa0cf4ac`, PR을 2026-12-15 develop에 합친 커밋)를 재사용해 바뀐 TC 535개만 다시 돌렸다. 그 사이 TC 저장소에는 cubrid-testcases-private-ex #5349(CBRD-26929, BLOB/CLOB을 BFILE/CFILE로 바꾸고 내부 BLOB/CLOB 답지 갱신)가, 엔진에는 #8884(`c1d6e687bf`, BFILE/CFILE 키워드 추가)가 머지됐다. 그래서 새 답지를 옛 엔진으로 돌린 shell TC 137개가 10개 shard 모두에서 `dba.bfile is not defined`, `dba.cfile is not defined`, LOB 디렉터리 이름(`lob`과 `lobfile`) 차이로 함께 실패했다. 같은 엔진은 2026-12-15 run 49595255380에서 옛 TC로 통과했다. 두 run 모두 TC 커밋이 기록되지 않아 같은 조건의 통과·실패로 집계됐다. 44개 TC의 나머지 14일 실패도 모두 PR 실행에서 났다. 대부분 PR 전용 `tc/pr-N` TC 브랜치에서 났고, 한 run에 13~836개가 함께 실패한 대량 실패 run이 많다(shell run 실패 수 중앙값은 2개). 같은 엔진·TC·빌드 조합에서 통과와 실패가 섞인 예는 없다. 이 중 7개(`bug_xdbms_sus575.sh`, `issue_11161_volume.sh`, `bug_bts_5106.sh` 2개, `bug_bts_5200.sh`, `cbrd_20683.sh`, `cbrd_20966.sh`)는 시스템 카탈로그·LOB 관련 답지 갱신(2026-12-03 Sensitivity Label, 12-04 CBRD-28520, 12-10 CBRD-28671, 12-16 CBRD-26929) 이전에 기반한 PR에서 매번 함께 실패한다. 엔진·TC 결함이 아니며, 실패한 PR을 develop 위로 rebase하고 전체를 다시 실행하면 해소된다.

**2026-12-18 판정 (그 밖의 3개)**: `cbrd_28243.sh`와 `cbrd_28247_derived_table.sql`은 열린 PR #9279(CBRD-28840)의 run 49977958030에서만 실패했다. 이 PR은 물리화 CTE의 행 수 추정을 바꿔 CTE 자기 조인 계획이 바뀐다. `tc/pr-9279` 브랜치의 TC·답지 수정(2026-12-17 08:29Z) 뒤 같은 빌드의 재실행 50011678063에서 둘 다 통과했다. `cbrd_28247_derived_table.sql`의 나머지 실패 3회는 CBRD-28247 수정(`8a4a85407e`)이 없는 PR 엔진에서 났다. `cbrd_29018.sh`는 PR #9267에서 개발 중이던 TC 수정본(`c8f5bb4c1e`)을 한 번 돌렸을 때 실패했다. develop에 머지된 수정본(cubrid-testcases-private-ex `ca8e4b494`)은 약 80회 모두 통과했다.

**2026-12-21 판정 (shell TC 11개, 새로 뺀 TC 6개)**: `cbrd_25619.sh`, `cbrd_23843_3.sh`, `cbrd_26796_cubrid.sh`, `cbrd_27389.sh`, `cbrd_28140.sh`(2026-12-18 처리분)와 `bigdata_alltype_test.sh`, `bug_bts_10505.sh`, `bug_xdbms3678.sh`, `cubrid_typesupport.sh`는 strict 쌍이 위 PR #9246 오래된 빌드 재실행 쌍뿐이다. 2026-12-17 이후 새 실패나 ERROR는 모두 draft PoC PR #7837(CBRD-27430, CAS·SQL 컴파일러 서버 통합)의 대량 실패 run에서 났다(run 50366898171 336개, 50416850499 201개, 50432279881 136개, 50441452006 109개, 50468642537 48개). `cbrd_28286.sh`는 strict 쌍이 PR #7837 안에서만 나왔고, 2026-12-11 ~ 12-14 실패는 CBRD-28286 수정(`d3a6f5d8d1`)이 없는 PR 엔진에서 났다. `cbrd_26218.sh`의 실패 2회는 엔진과 TC 버전이 맞지 않은 실행이다. PR #8992 head에는 CBRD-26218 수정(#7922)이 없었고, PR #9114 rerun은 #9169(CBRD-28681)가 없는 이전 빌드에 답지가 갱신된 TC를 돌렸다. 11개 모두 develop과 다른 PR에서는 새 실패가 없다.

**2026-12-22 판정**: `cbrd_26923_forms.sh`(`shell/_40_guava/cbrd_26923`)의 실패 4회(2026-12-11 ~ 12-14, PR #9179, #9178, #8914)는 모두 CBRD-26923 엔진 변경(#8323, `48c8085da8`, 2026-12-11)이 없는 PR 엔진에서 `dblink: multi-remote DML is not allowed`로 났다. TC는 같은 날 추가됐다. 2026-12-21 오류 1회는 열린 PR #9330(CBRD-28848, 런타임 메모리 반환 변경) 한 실행에서 모든 케이스가 통과한 뒤 `thread_prepare_suspension`(DWB 대기) assert core로 났고, 같은 엔진의 다른 실행은 통과했다. 해당 PR을 develop에 rebase하면 해소되는 동반 실패로 본다.

**2026-12-23 판정 (shell TC 10개, sql TC 1개)**: 모두 PR 고유의 변경이나 엔진과 TC 브랜치의 기준이 어긋난 실행에서만 실패했다.

- `cbrd_20149_xasl.sh`, `cbrd_20149_ddl.sh`: CBRD-28671(엔진 `33b619a060`, TC `d01a7882b`, 2026-12-10) 중 한쪽만 포함한 PR 실행과, 자기 변경으로 계획이 바뀐 PR #8936, #8884에서 실패했다.
- `cbrd_20149_cache_clones.sh`: CBRD-27743(엔진 `94c609481a`, TC `027be7b44`, 2026-12-09) 중 한쪽만 포함한 PR 실행과 PR #8525, #8921에서 `Total Memory` 자릿수가 답지와 달랐다. PR #8921은 2026-12-08 실행에서 엔진과 TC 브랜치 모두 CBRD-27743을 포함하지 않았다. CBRD-27743 머지 전 이 PR의 실행 3회가 모두 실패하고 같은 시기 다른 PR 실행은 통과했으며, 답지가 바뀐 뒤 8회 모두 통과했으므로 이 PR 자체의 변경이 원인이다.
- 위 3개와 `cbrd_20149_cache_work.sh`, `cbrd_20149_filter.sh`, `cbrd_20149_recompile.sh`, `cbrd_20510.sh`: draft PoC PR #7837과 열린 PR #9330(CBRD-28848)이 plan cache 출력을 바꿔 실패했다. PR #9330은 TC 브랜치를 고친 뒤 같은 엔진의 재실행 51042151800에서 통과했다.
- `cbrd_23708.sh`, `cbrd_24180.sh`: `unloaddb` 스키마의 클래스 출력 순서를 바꾸는 PR에서만 실패했다. PR #8052는 2026-12-17에 답지 갱신과 함께 머지됐고, PR #9330은 위 재실행에서 통과했다. `cbrd_23708.sh`는 PR #7566(feature/package)에서도 실패했다.
- `bug_bts_15529.sh`, `bug_bts_13697.sql`: draft PR #9409, #9410의 파라미터·index skip scan 변경 때문이며, TC 브랜치를 고친 뒤 재실행에서 통과했다. `bug_bts_15529.sh`의 2026-12-10 실패는 merge join 기본값을 켠 실험용 커밋 `749cf28b9d`의 실행이다.

**2026-12-24 판정 (TC 11개, 새로 뺀 TC 5개)**: 모두 PR 고유 실패다.

- `11087_1.sql`, `11087_3.sql`, `cbrd_27819.sql`, `cbrd_28289.sql`, `cbrd_28247_derived_table.sql`, `cbrd_27993.sql`: draft PR #9465(CBRD-29312)의 run 51322077065가 sql TC 166개를 함께 실패시켰고, 커밋을 추가한 뒤 run 51338114524에서 통과했다. `cbrd_27993.sql`은 PR #7566(feature/package)에서도 실패했으나, 답지를 고친 뒤 같은 엔진의 재실행 51275285284에서 통과했다.
- `cbrd_20696.sh`, `cbrd_23708.sh`: PR #7566이 추가한 시스템 클래스 때문에 DB 크기와 `unloaddb` 출력 순서가 달라졌다. 위 재실행에서 통과했다.
- `cbrd_24409.sh`: draft PR #9490(CBRD-29358)이 파티션 테이블의 통계 수집 방식을 바꿔 distinct 값이 달라졌다. 답지를 고친 뒤 같은 엔진의 재실행 51420327120에서 통과했다.
- `cbrd_26796_cubrid.sh`, `cbrd_23843_3.sh`: draft PR #9083(CBRD-27360)의 run 51283616229에서 다른 DBLink TC를 포함해 shell TC 13개가 함께 실패했다. 이 PR의 재실행 결과는 아직 없다.

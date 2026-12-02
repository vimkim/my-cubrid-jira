## 하위 이슈 (Sub-task 15건)

| 이슈 | TC | 증상 |
|---|---|---|
| CBRD-28584 | `24_error_viewtable_percent_type_parameter.sql` | PL/CSQL 프로시저의 둘째 DBMS_OUTPUT 줄에 첫째 줄의 문자열 리터럴이 간헐적으로 찍힌다 |
| CBRD-28585 | `bug_bts_5492.sh` | CAS가 1개인 브로커에서 실행 중 CAS가 재시작된 뒤 요청이 시간 초과되고 60초 동안 CAS가 다시 뜨지 않는다 |
| CBRD-28586 | `bug_bts_7452.sh` | CBRD-27581 이후 checkdb를 SIGINT로 중단하면 서버 로그에 인덱스 OID 개수 불일치 Internal error가 남는다 |
| CBRD-28587 | `bug_bts_8907.sh` | 서버 재시작 뒤 10초 동안 CCI 클라이언트가 -224만 받고 다시 prepare하지 못한다 |
| CBRD-28588 | `cbrd_21737.sh` | statdump를 종료한 직후 확인한 stat.log가 비어 있다 |
| CBRD-28589 | `cbrd_23768.sh` | PID 부분 문자열 grep이 다른 프로세스와 맞아 Test 1.2가 잠금 경합으로 오판한다 |
| CBRD-28590 | `cbrd_24642.sh` | 잘못된 비밀번호 로그인의 expect 로그에서 오류 문장 끝의 마침표나 줄바꿈이 빠진다 |
| CBRD-28591 | `cbrd_25369.sh` | 같은 NET_BUF_SIZE 값의 단위 표기 8개 중 하나에서 fetch 횟수가 0으로 집계된다 |
| CBRD-28592 | `cbrd_26896_b.sh` | TC 전용 브로커 포트(474xx)에 연결하지 못해 질의 대체 검사가 모두 NOK가 된다 |
| CBRD-28593 | `cbrd_27099.sh` | 원격 DML이 페이지 래치 대기 시간 초과로 실패해 커밋 직후 가시성 검사가 NOK가 된다 |
| CBRD-28594 | `cbrd_27286.sh` | 서버 기동 중 PL 서버 감시 상태 assert로 cub_server가 core를 남기고 기동에 실패한다 |
| CBRD-28595 | `cbrd_28061.sh` | fault_injection_ids를 끈 직후 vacuum 스레드가 sysprm_find_fi_code_in_integer_list에서 core를 남긴다 |
| CBRD-28596 | `cbrd_28307.sh` | 첫 라운드에서 CDC 클라이언트가 4초 동안 로그 항목을 하나도 추출하지 못한다 |
| CBRD-28597 | `2.sh` | 고정 sleep 뒤 두 번째 세션 csql이 아직 남아 있어 잠금 시나리오 하나가 Failed가 된다 |
| CBRD-28598 | `tran_info.sh` | loaddb 실행 중 트랜잭션 목록에 loaddb가 아닌 행이 섞여 판정이 실패한다 |

## 기존 이슈로 대응 중인 TC (11건)

Sub-task를 만들지 않고 TC 레지스트리에 기존 이슈를 연결했다. 아직 열린 CBRD-28380, CBRD-27773은 이 이슈와 `relates`로 연결했다.

| 대응 이슈 | TC | 비고 |
|---|---|---|
| CBRD-28380 | `01_normal_grant_revoke.sql`, `07_permission_with_recursive.sql`, `12_db_stored_procedure_view_permission.sql`, `1061.sql`, `1009.sql`, `cbrd_27927.sql` | 같은 shard에서 먼저 실행된 cbrd_27742_02.sql이 cub_server를 중단시킨 뒤 함께 실패했다 |
| CBRD-27773 | `cbrd_21506_dml_07.sh` | 같은 assert(0) 분기 |
| CBRD-28426 | `cbrd_26431.sql`, `invisible_plcsql.sql` | 수정됨(2026-12-02). 실패한 엔진 커밋에는 수정이 없었다 |
| CBRD-28288 | `cbrd_27650.sh` | TC 수정(2026-11-26) 후 423회 통과, 실패 0회 |
| CUBRIDQA-1136 | `bug_xdbms_sus1468.sh` | TC 회귀. TC #5331(2026-12-02)로 수정됨 |

## flaky가 아닌 것으로 판정한 TC (4건)

`_016_insert.sql`, `_017_md5.sql`, `_018_space.sql`, `_019_elt.sql`: PR 기준 커밋이 오래되어, 새로 추가된 회귀 TC(`sql/_13_issues/_26_2h`)가 그 엔진 수정이 없는 PR 빌드에서 cub_server를 중단시켰고, 같은 shard의 이 TC들이 함께 실패했다. 해당 PR을 develop에 rebase하면 해소된다.

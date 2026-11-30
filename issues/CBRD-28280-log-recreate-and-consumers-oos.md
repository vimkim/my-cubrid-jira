# [OOS] 로그 재생성·copydb·restoredb 뒤 남는 OOS 지연 회수 작업과, 새 OOS 로그 레코드를 읽는 로그 소비자의 호환성 조사

**한 줄 요약**: 인치준 님의 OOS 리뷰([CBRD-26357 댓글 4778787](https://jira.cubrid.org/browse/CBRD-26357?focusedCommentId=4778787#comment-4778787))에서 열린 두 질문(원 리뷰 번호 Q09, Q35)을 다룬다. 답글([댓글 4778790](https://jira.cubrid.org/browse/CBRD-26357?focusedCommentId=4778790#comment-4778790) 5절)에서 따로 확인하겠다고 했다. 커밋 뒤에 실행되는 OOS 회수 작업이 로그를 새로 만들거나 복사하거나 복원할 때 사라지거나 잘못 실행되지 않는지, 그리고 새 OOS 로그 레코드를 CDC·flashback·HA·로그 덤프 도구가 문제없이 다루는지 확인하는 조사 이슈다.

## Issue Triage

**이슈 수행 목적**: 두 조사 주제에 대해 코드 근거와 가능한 범위의 실행 결과로 결론을 낸다. 결함이 나오면 별도 수정 이슈로 넘기고, 의도된 동작이면 근거를 남긴 뒤 닫는다.

**이슈 수행 이유**: OOS는 더 이상 쓰지 않는 값 조각을 즉시 지우지 않는다. 커밋한 뒤에, 또는 vacuum이 나중에 지우도록 로그에 회수 작업을 남긴다([#8434](https://github.com/CUBRID/cubrid/pull/8434), ADR-0008. OOS 전체는 [#7990](https://github.com/CUBRID/cubrid/pull/7990)으로 develop에 들어왔다). 일반 로그 레코드와 달리 이 레코드는 트랜잭션이 끝난 뒤에 실제 일을 한다. 그래서 로그를 버리거나 새로 만드는 관리 도구, 그리고 로그를 따로 읽는 도구와 함께 쓸 때도 안전한지 확인해야 한다. 최종 리뷰와 답글 시점에는 이를 확인하지 못했다.

**영향**: 회수 작업이 사라지면 OOS 공간이 영구히 샌다. 지금은 checkdb도 OOS 참조를 검사하지 않으므로 누수가 보이지 않는다([CBRD-28275](https://jira.cubrid.org/browse/CBRD-28275)). 회수 작업이 남아 엉뚱한 대상에 실행되면 살아 있는 값이 지워져 데이터가 손상될 수 있다. 로그 소비자가 새 레코드를 잘못 해석하면 CDC 추출 오류나 HA applier 중단이 생길 수 있다. copydb와 restoredb는 일상 관리 작업이고 로그 재생성은 로그가 손상된 비상시에만 쓴다. 실제로 어느 경우가 생기는지, 얼마나 자주 생기는지는 아직 모른다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 조사 범위와 방법을 정한다.

---

## AI-Generated Context

## Description

소스 위치와 줄 번호는 모두 `develop` `3d9a7b4ea8` 기준이다. 원래 이슈 본문의 `feature/oos-merge` `8c478d8559` 기준 번호는 이 커밋에 맞춰 다시 확인했다.

### OOS 2단계 지연 회수 개념

OOS(Out-of-row Overflow Storage)는 큰 컬럼 값을 heap 레코드 밖의 OOS 파일에 여러 조각을 이은 chain으로 저장한다. 값이 더 이상 필요 없어져도 chain은 그 자리에서 지우지 않는다. 먼저 "이 chain을 지운다"는 의도를 postpone 로그(커밋 때 실행하도록 미뤄 둔 작업)로 남긴다. DELETE·vacuum 경로는 `RVOOS_RECLAIM_POSTPONE`를 남기고, 이 의도는 커밋 직후 바로 chain을 지운다. MVCC UPDATE는 `RVOOS_UPDATE_DROP_POSTPONE`를 남기는데, 다른 트랜잭션이 옛 버전을 아직 읽을 수 있으므로 커밋 때 바로 지우지 않고 vacuum 알림 `RVOOS_NOTIFY_VACUUM`만 로그에 추가한다. vacuum은 그 UPDATE보다 오래된 스냅샷이 모두 사라진 뒤 알림을 읽고 chain을 지운다.

일반 로그 레코드는 트랜잭션이 끝나면 할 일도 끝나지만, 이 레코드들은 커밋 이후에 일을 한다. 특히 `RVOOS_NOTIFY_VACUUM`은 트랜잭션이 이미 MVCC table을 떠난 뒤(`logtb_complete_mvcc`, `src/transaction/log_manager.c:5434`) postpone 실행(`log_tran_do_postpone`, `:5451`) 중에 그 트랜잭션의 옛 MVCCID를 달고 추가되는 MVCC undo 레코드다. 로그 순서로는 그 트랜잭션의 `LOG_COMMIT` 레코드보다 앞에 있지만, MVCC 관점에서는 이미 끝난 트랜잭션의 레코드다. 그래서 로그를 버리거나 새로 만드는 도구가 이 "끝난 뒤의 작업"을 잃지 않는지, 로그를 따로 읽는 도구가 이를 잘못 해석하지 않는지 확인해야 한다.

### 관련 로그 레코드와 남아 있는 위치

`src/transaction/recovery.h:207-211`의 번호와 정의다.

| rcvindex | 번호 | 무엇을 하는가 | 실행 전 남아 있는 곳 | 언제·누가 실행하는가 |
|---|---|---|---|---|
| `RVOOS_NOTIFY_VACUUM` | 140 | 커밋된 UPDATE가 버린 chain 목록을 vacuum에 알리는 MVCC undo 레코드 | 로그, vacuum data의 블록 목록, 아직 블록이 완성되지 않았으면 log header(`mvcc_op_log_lsa`, `does_block_need_vacuum`) | 옛 MVCCID가 모든 스냅샷보다 오래되면 vacuum이 실행(`src/query/vacuum.c:3873` → `vacuum_oos_reclaim_notified_chains`, `src/query/vacuum_oos.cpp:236` → `oos_reclaim_notified_chains`, `src/storage/oos_file.cpp:4297`) |
| `RVREPL_DUMMY_OOS_RECORD` | 141 | 여러 조각 OOS 값의 복제용 표지 | 로그 | HA applier가 읽음 |
| `RVOOS_RECLAIM_POSTPONE` | 142 | 회수 의도를 결정한 단위(트랜잭션 또는 system operation)가 커밋되면 chain을 지움. OOS 파일 VFID를 직접 담는다 | 로그(postpone) | 커밋 직후 `oos_rv_reclaim_on_postpone`(`oos_file.cpp:4113`). 크래시 시 restart recovery가 다시 실행 |
| `RVOOS_UPDATE_DROP_POSTPONE` | 143 | UPDATE가 커밋되면 `RVOOS_NOTIFY_VACUUM`을 추가함. OOS VFID 대신 heap HFID를 담는다 | 로그(postpone) | 커밋 직후 `oos_rv_update_drop_on_postpone`(`oos_file.cpp:4201`, 알림 추가는 `:4248`). 크래시 시 restart recovery가 다시 실행 |
| `RVREPL_OOS_REUSE` | 144 | UPDATE가 컬럼의 기존 chain을 재사용했다는 복제용 표지 | 로그 | HA applier가 읽음 |

회수 의도 기록은 `oos_log_reclaim_intent`(`oos_file.cpp:3976`, 기록 `:3994`)와 `oos_log_update_drop_intent`(`:4014`, 기록 `:4042`)가 한다. 실행하지 못한 회수는 서버를 멈춰서 restart recovery가 다시 실행하게 한다(fail-stop, `src/storage/oos_file.hpp:65-74`).

잘못된 대상 삭제를 막는 장치도 있다. chain 참조는 head OID와 식별 도장(identity stamp)을 함께 가지며, 도장은 조각을 삽입할 때의 페이지 LSA다(`oos_file.cpp:2575`). 삭제는 head 조각의 도장이 참조와 다르면 아무것도 바꾸지 않고 끝난다(`oos_file.hpp:237-245`). 이 장치는 페이지 LSA가 줄어들지 않는다는 전제에 기대는데, 아래 세 경로는 페이지 LSA를 지우고 로그를 처음부터 다시 시작한다. 이 전제에 대해 코드에는 다음 주석이 있다(`oos_file.cpp:2571-2573`). "NULL 페이지 LSA를 만드는 것은 오프라인 로그 재생성 도구뿐이고, 그 도구는 로그와 함께 대기 중인 회수 요청을 모두 버리므로 오래된 OOS 참조가 새 LSA 공간으로 넘어가지 않는다." 이 주석은 회수 요청이 사라지는 것을 받아들인다는 뜻이기도 하다. 조사 1은 이 주장과 그 결과를 확인하는 일이다.

### 조사 1: 로그 재생성·복사·복원(`log_recreate`, `copydb`, `restoredb`) 경로 (원 리뷰 Q09)

질문: 아직 실행되지 않은 회수 작업(커밋했지만 postpone이 끝나지 않은 `RVOOS_RECLAIM_POSTPONE`·`RVOOS_UPDATE_DROP_POSTPONE`, vacuum이 아직 소비하지 않은 `RVOOS_NOTIFY_VACUUM`)은 각 경로를 지난 뒤 어떻게 되는가. 사라지면 chain이 영구히 새고, 남아서 잘못된 대상에 실행되면 데이터가 손상된다.

**로그 재생성 (`cubrid emergency_patchlog -r`)**

- 호출 경로: `patchdb`(`src/executables/util_sa.c:2082`) → `xboot_emergency_patch`(`src/transaction/boot_sr.c:5397`) → `log_recreate`(`boot_sr.c:5725`, 정의는 `log_manager.c:9165`).
- active log가 정상이면 재생성을 거부한다(`ER_LOG_TOO_SANE_TO_RECREATE`, `boot_sr.c:5705-5711`). 즉 로그가 이미 손상된 비상시에만 쓰는 경로다.
- 재생성할 때는 `log_restart_emergency`를 건너뛴다(`boot_sr.c:5666-5669`). 따라서 restart recovery가 돌지 않고, 커밋은 했지만 postpone이 끝나지 않은 회수 의도는 다시 실행될 기회가 없다.
- 새 log header를 기본값으로 만든다(`logpb_initialize_header`, `src/transaction/log_page_buffer.c:1344`. `mvcc_next_id`는 `MVCCID_FIRST`, `:1384`). 모든 영구 볼륨의 페이지 LSA를 NULL로 바꾼다(`log_manager.c:9228`, `:9238`).
- 이 경로는 `vacuum_initialize`(`boot_sr.c:5652`)만 하고 `vacuum_boot`는 부르지 않는다. 그래서 `vacuum_sa_reflect_last_blockid`는 vacuum data를 읽지 않은 상태로 일찍 돌아간다(`vacuum.c:8217-8222`). `log_recreate`는 vacuum data 파일을 따로 정리하지 않는다.
- 확인할 것:
  - 대기 중이던 회수 의도가 모두 사라지는가(위 코드 주석의 주장). 그렇다면 남는 chain을 찾거나 회수할 방법이 있는가.
  - vacuum data에 남은 옛 로그 블록 항목이 다음 서버 기동에서 새 로그의 엉뚱한 블록을 가리켜, 다른 레코드를 `RVOOS_NOTIFY_VACUUM`으로 읽거나 다른 chain에 실행될 가능성이 있는가. 이 문제는 OOS 이전부터 있던 vacuum 공통 문제일 수 있으므로 OOS 고유 위험과 구분한다.
  - 재생성 뒤 새 LSA 공간에서 식별 도장이 옛 참조와 새 chain을 여전히 구별하는가.

**copydb**

- 원본 DB를 SA 모드로 띄울 때 restart recovery가 끝나지 않은 postpone을 마치고, 이어서 `xvacuum`이 전체 vacuum을 돈다(`boot_sr.c:2669-2678`). `xvacuum`은 완성된 블록과 아직 완성되지 않은 마지막 블록까지 처리한다(`vacuum.c:1083-1093`).
- `xvacuum`이 오류나 인터럽트로 중간에 멈추면 남은 블록을 그대로 둔다(`vacuum.c:1126-1132`). 부팅 코드는 `xvacuum`의 반환값을 확인하지 않는다(`boot_sr.c:2676`). `xboot_copy`(`boot_sr.c:4053`)도 vacuum 완료 여부를 확인하지 않고 `logpb_copy_database`(`boot_sr.c:4316`)를 부른다.
- 복사본은 새 로그를 받는다. 원본 log header에서는 `mvcc_next_id`만 옮기고 `was_copied`를 켠다(`logpb_copy_log_header`, `log_page_buffer.c:1460-1471`). 복사된 페이지의 LSA는 NULL이 된다(`logpb_copy_volume`, `log_page_buffer.c:10097`).
- 복사본의 첫 기동에서 `boot_after_copydb`(`boot_sr.c:6272`, 호출은 `:2443`)가 `vacuum_reset_data_after_copydb`(`vacuum.c:8439`)로 vacuum data를 비운다. 이 함수는 원본에서 전체 vacuum이 끝났으므로 데이터가 없다고 가정한다. 이 가정은 debug 빌드의 `assert`로만 확인한다.
- 페이지 단위 복사이므로 복사본의 VFID와 OID는 원본과 같다. 따라서 "다른 파일에 실행"보다 "원본 vacuum이 끝나지 않았을 때 남은 `RVOOS_NOTIFY_VACUUM`이 사라져 복사본에서 새는" 쪽이 더 그럴듯한 가설이다. 원본의 OOS 파일 조회가 미뤄진 경우(`ER_VACUUM_OOS_LOOKUP_DEFERRED`, `vacuum.c:1601`)에 이 상황이 생기는지도 확인한다.
- 위 코드 주석은 NULL 페이지 LSA를 만드는 것이 로그 재생성 도구뿐이라고 하지만, copydb도 NULL 페이지 LSA를 만든다. 주석의 전제가 copydb에도 성립하는지 확인한다.

**restoredb**

- 복원은 백업과 보관 로그로 recovery를 수행하며, 이 과정에서 커밋된 UPDATE의 drop postpone이 다시 실행되어 `RVOOS_NOTIFY_VACUUM`이 추가될 수 있다. recovery 중에는 블록의 MVCCID 범위를 기록하지 않고 `mvcc_op_log_lsa`만 남긴다. 블록 정보는 다음 vacuum 기동 때 `vacuum_recover_lost_block_data`가 로그에서 다시 만든다(`src/transaction/log_append.cpp:1357-1366`, `vacuum.c:5880`, 알림 처리 `:6062`).
- 복원 세션에서는 `xvacuum`을 돌리지 않고(`boot_sr.c:2671`), `vacuum_sa_reflect_last_blockid`도 일찍 돌아간다(`vacuum.c:8224`).
- 확인할 것: 복원한 뒤 서버를 정상 기동했을 때 복원 중 추가된 알림과 원래 남아 있던 알림을 vacuum이 실제로 소비하는가. 특정 시점 복원(`-d`)에서 중지 시점 앞에 커밋했지만 postpone이 끝나지 않은 트랜잭션의 회수 의도가 정상 처리되는가.

### 조사 2: 새 OOS 로그 레코드와 로그 소비자의 호환성 (원 리뷰 Q35)

질문: CDC, flashback, HA applier, `cubrid diagdb`의 로그 덤프, copylogdb, restart recovery의 analysis 단계가 위 표의 새 레코드, 특히 트랜잭션의 MVCC 정보가 정리된 뒤에 붙는 `RVOOS_NOTIFY_VACUUM`을 무시하거나 올바르게 다루는가.

**정적으로 1차 확인한 것** (코드 읽기만 했고, 실행 확인은 아직 하지 않았다)

| 소비자 | 확인한 내용 | 근거 |
|---|---|---|
| CDC 추출 | `cdc_log_extract`는 `LOG_COMMIT`, `LOG_ABORT`, `LOG_DUMMY_HA_SERVER_STATE`, `LOG_SUPPLEMENTAL_INFO`만 처리하고 나머지는 무시한다. undo·redo 이미지는 supplemental 레코드가 가리키는 LSA로만 읽는다. 새 `RVOOS_*` 레코드를 가리키는 supplemental 레코드는 없으므로 CDC가 직접 읽지 않는다. | `log_manager.c:11274`(switch `:11329`, default `:11633`) |
| flashback | `flashback_make_summary_list`도 `LOG_COMMIT`, `LOG_DUMMY_HA_SERVER_STATE`, `LOG_SUPPLEMENTAL_INFO`만 처리하고 나머지는 무시한다. 원래 이슈에서 남은 질문으로 둔 항목이지만, CDC와 같은 이유로 새 레코드를 직접 읽지 않는 것으로 보인다. 파일 위치는 `src/executables`가 아니라 `src/transaction`이다. | `src/transaction/flashback.c:359`(switch `:434`, default `:574`) |
| HA applier | 주 처리 루프는 replication 레코드와 커밋·중단 등만 처리하고 나머지는 무시한다. OOS 값을 재구성하는 `la_rebuild_oos_recdes`는 같은 트랜잭션의 undoredo·redo 레코드 중 `RVOOS_INSERT`만 읽으므로, undo 전용인 `RVOOS_NOTIFY_VACUUM`은 걸러진다. 새 replication 표지(`RVREPL_OOS_INSERT`, `RVREPL_DUMMY_OOS_RECORD`, `RVREPL_OOS_REUSE`)는 applier와 replication 코드에 명시적인 처리가 있다. | `src/transaction/log_applier.c:7415`(default `:7639`), `:5173`(필터 `:5227-5229`), `:5941`, `:7098-7102`; `src/transaction/replication.c:489-502`, `:858` |
| restart recovery | analysis 단계는 `RVOOS_NOTIFY_VACUUM`을 일반 MVCC undo 레코드처럼 보고 해당 트랜잭션의 `tail_lsa`와 `undo_nxlsa`만 갱신한다. 트랜잭션 상태는 앞선 commit-with-postpone 레코드가 정한다. redo 단계는 `mvcc_next_id`보다 앞선 MVCCID이면 바꾸지 않고 `mvcc_op_log_lsa`만 갱신한다. rollback은 이 레코드를 건너뛴다(`RCV_IS_NOTHING_TO_UNDO`). postpone 도중 크래시를 흉내 내는 단위 테스트 훅이 있다. | `src/transaction/log_recovery.c:999-1021`, `:4174-4195`; `recovery.h:302-306`; `oos_file.hpp:350-352` |
| 로그 덤프 | rcvindex 이름은 `RV_fun` 표에서 가져오며, 새 다섯 항목 모두 이름과 덤프 함수가 등록되어 있다. `RVOOS_UPDATE_DROP_POSTPONE`만 hex로 출력한다. replication 레코드 덤프도 새 `RVREPL_*` 이름을 출력한다. `cubrid diagdb`의 로그 덤프는 `xlog_dump`를 거쳐 이 표를 쓴다. | `src/transaction/recovery.c:906-935`, `:955`; `log_manager.c:6874`(`:6910-6921`), `:7389`; `util_sa.c:1891` |
| copylogdb | 로그 페이지를 그대로 복사하는 log writer는 rcvindex를 해석하지 않는다. 복사된 로그는 standby의 applier가 해석하므로 실제 영향은 HA applier 항목에 달려 있다. | `src/transaction/log_writer.c`(rcvindex 참조 없음) |

**아직 확인하지 않은 것**

1. 실행 확인: OOS 값을 버리는 UPDATE와 DELETE를 포함한 작업 뒤에 다음을 실행해 오류, 중단, 잘못된 출력이 없는지 본다.
   - CDC 추출과 flashback 요약·상세 조회.
   - HA 구성(copylogdb, applylogdb)에서 standby 반영.
   - `cubrid diagdb`의 로그 덤프에서 새 레코드의 이름과 내용 출력. 특히 `RVOOS_NOTIFY_VACUUM`의 페이로드를 `oos_rv_dump_reclaim_intent`가 올바르게 해석하는지 본다.
2. restart recovery: `RVOOS_NOTIFY_VACUUM`을 쓴 뒤 `LOG_COMMIT` 전에 크래시하면 postpone이 다시 실행되어 같은 chain에 대한 알림이 두 번 생길 수 있다(코드가 예상한 동작, `oos_file.cpp:4195-4199`). analysis가 이 트랜잭션을 활성 트랜잭션으로 오인하지 않는지, 그 사이에 checkpoint가 끼어도 같은지 실행으로 확인한다.
3. 다른 MVCCID 추적: 이 알림은 블록의 가장 오래된 visible MVCCID보다 앞선 MVCCID를 가질 수 있다(`log_append.cpp:1389-1392`, `vacuum.c:3706-3713`). vacuum 밖에서 블록의 MVCCID 범위나 순서를 가정하는 코드가 있는지 찾는다.

**범위 밖**: CDC와 flashback이 OOS 컬럼 값 자체를 재구성하지 못하는 문제는 코드에 TODO로 남아 있다(`log_manager.c:12492`, `:13028`). 이는 새 레코드의 호환성과는 별개이므로 이 이슈에서 다루지 않는다.

## Acceptance Criteria

- 조사 1의 세 경로(로그 재생성, copydb, restoredb) 각각에 대해, 세 종류의 대기 중인 회수 작업이 "사라짐", "남아서 올바르게 실행됨", "남아서 잘못 실행될 수 있음" 중 무엇인지 코드 근거와 가능한 범위의 재현 결과로 이 이슈에 남긴다.
- `oos_file.cpp:2571-2573` 주석의 전제(NULL 페이지 LSA를 만드는 도구와 그때 회수 요청이 버려진다는 점)가 copydb에도 맞는지 판단을 남긴다.
- 조사 2의 각 소비자에 대해, 정적으로 확인한 항목을 실행으로 확인하거나 실행이 필요 없는 근거를 남기고, 아직 확인하지 않은 항목에 결론을 낸다.
- 결함이 확인되면 별도 수정 이슈를 만들어 이 이슈에 링크한다. 비상 경로의 누수처럼 의도된 동작으로 판단하면 그 근거와 남길 위치(코드 주석, 매뉴얼 등)를 적는다. 결함이 없으면 근거와 함께 닫는다.

## Related Issues

- 상위 이슈: [CBRD-26978](https://jira.cubrid.org/browse/CBRD-26978)
- 출처 리뷰: [CBRD-26357](https://jira.cubrid.org/browse/CBRD-26357) (OOS 에픽, 리뷰 댓글 4778787과 답글 4778790)
- 누수가 보이지 않는 이유: [CBRD-28275](https://jira.cubrid.org/browse/CBRD-28275) (checkdb가 OOS 참조를 검사하지 않음)

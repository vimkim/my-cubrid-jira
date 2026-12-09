# [MVCC] 파티션 재분배보다 먼저 잡힌 REPEATABLE READ 스냅숏이 갱신된 행을 잃고, 인덱스 조회는 빈 결과를 내거나 debug assert로 서버를 멈춘다

**한 줄 요약**: CUBRID/cubrid#8901(CBRD-28107) 코드 리뷰에서 재분배 DDL의 스냅숏 영향을 재현하다가 찾은 기존 결함이다. 파티션 재분배(`REORGANIZE PARTITION` 등)보다 먼저 스냅숏을 잡은 REPEATABLE READ 트랜잭션에서, 스냅숏 뒤에 다른 트랜잭션이 갱신한 행이 heap 경로에서 사라진다. 인덱스 경로는 행이 없다고 답하거나, 그 트랜잭션이 재분배를 직접 했다면 debug 서버가 `scan_next_index_lookup_heap` assert로 중단된다. 스냅숏이 보는 결과를 재분배 전과 같게 만드는 것이 이 이슈의 목표다.

## Issue Triage

**이슈 수행 목적**: 파티션 재분배 DDL 앞뒤로 REPEATABLE READ(와 SERIALIZABLE) 트랜잭션이 같은 스냅숏으로 같은 행을 보게 한다. 갱신된 행이 사라지지 않아야 하고, heap 경로와 인덱스 경로의 답이 같아야 하며, 서버가 assert로 멈추지 않아야 한다.

**이슈 수행 이유**: 재분배는 원래 파티션의 각 행의 최신 버전을 새 파티션에 복사한다. 이때 INSID·DELID는 그대로 두고 이전 버전 링크(PREV_VERSION)를 지운다(`heap_insert_adjust_recdes_header`). 새 인덱스 키의 INSID는 재분배 트랜잭션이 된다. 그래서 재분배보다 먼저 잡힌 스냅숏은 스냅숏 뒤에 갱신된 행의 옛 버전을 찾을 길이 없고, 인덱스 키는 그 스냅숏에 아예 보이지 않거나(다른 트랜잭션이 재분배한 경우) 보이는 버전이 없는 행을 가리킨다(같은 트랜잭션이 재분배한 경우). develop과 같은 소스의 debug 빌드에서 두 경우를 모두 재현했다.

**영향**:
- 사용자: REPEATABLE READ 트랜잭션이 재분배가 끝난 표를 읽으면, 스냅숏 뒤에 갱신된 행이 결과에서 빠진다. 인덱스를 쓰는 쿼리는 갱신과 무관한 행까지 포함해 빈 결과를 낸다. 오류는 나지 않으므로 틀린 답을 알아채기 어렵다.
- 운영자·QA: 같은 트랜잭션이 표를 읽은 뒤 재분배하고, 갱신된 행을 PK로 찾으면 debug 서버가 assert로 중단된다(모든 세션의 트랜잭션이 중단됨). release 빌드는 실행하지 않았다. assert가 없으므로 틀린 답(행 없음)을 낼 것으로 추론한다.
- 기본 격리 수준인 READ COMMITTED는 문장마다 스냅숏을 새로 잡으므로 해당하지 않는다. 발생 빈도는 측정하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

용어:
- 파티션 재분배: `ALTER TABLE ... REORGANIZE PARTITION`, `REMOVE PARTITIONING`, `COALESCE PARTITION`처럼 행을 다른 파티션으로 옮기는 DDL이다. 서버 `redistribute_partition_data` (`src/transaction/locator_sr.c:15353`)가 원래 파티션을 스냅숏 없이 읽어(삭제·갱신된 최신 버전 포함) `locator_insert_force (..., UPDATE_INPLACE_OLD_MVCCID, ...)`로 새 파티션에 넣는다.
- 스냅숏: REPEATABLE READ와 SERIALIZABLE 트랜잭션은 첫 읽기에서 스냅숏을 잡고 끝날 때까지 쓴다. DDL을 해도 바뀌지 않는다(`logtb_invalidate_snapshot_data`는 RR 이상에서 바로 돌아간다).

### 원인 (소스 근거, develop `7ccb5bc867`)

- heap: `heap_insert_adjust_recdes_header`는 `UPDATE_INPLACE_OLD_MVCCID`일 때 INSID·DELID를 유지하고, 모든 경우에 `OR_MVCC_FLAG_VALID_PREV_VERSION`을 지운다(`src/storage/heap_file.c:28145`). 스냅숏 뒤에 갱신된 행은 최신 버전의 INSID가 그 스냅숏에 보이지 않는데, 옛 버전으로 가는 링크가 없으므로 heap 경로에서 이 행은 보이지 않는다.
- 인덱스: REORGANIZE는 인덱스를 둔 채 행을 옮기고, 새 키의 MVCC INSID는 현재 트랜잭션 MVCCID다(`locator_sr.c:10401` `logtb_get_current_mvccid`). REMOVE PARTITIONING·COALESCE는 인덱스를 지우고 다시 만든다.
  - 다른 트랜잭션이 재분배했으면 키의 INSID가 이 스냅숏에 보이지 않으므로, 인덱스 경로는 모든 행을 놓친다.
  - 같은 트랜잭션이 재분배했으면 키는 자기 INSID라 보인다. 키를 따라간 heap 조회는 보이는 버전이 없어 `S_DOESNT_EXIST`를 받는다. `scan_next_index_lookup_heap`은 `S_SNAPSHOT_NOT_SATISFIED`와 `S_ERROR`만 따로 처리하므로 `assert (sp_scan == S_SUCCESS || sp_scan == S_SUCCESS_CHN_UPTODATE)`(`src/query/scan_manager.c:8680`)에 걸린다.
- 이 경로는 CBRD-28107(재분배 redo의 DELID, 재분배가 삭제 행에 살아 있는 인덱스 키를 넣던 문제)의 수정과 무관하다. 같은 재현이 수정 전후 빌드에서 똑같다.

### Test Build

- CUBRID 11.5.0 (11.5.0.3250-eace3b7) (64bit debug build for Linux). `src/transaction/locator_sr.c`, `src/storage/heap_file.c`, `src/storage/btree.c`, `src/transaction/mvcc.h`, `src/transaction/mvcc.c`, `src/transaction/log_tran_table.c`, `src/query/scan_manager.c`가 develop `7ccb5bc867`과 바이트 단위로 같다.
- CUBRID 11.5.0 (11.5.0.3248-e6af3b9) (64bit debug build for Linux). CUBRID/cubrid#8901 head(CBRD-28107 수정 포함). 결과가 위와 같다.
- release 빌드와 11.4 이하 버전은 실행하지 않았다.

### Repro

공통 준비 (autocommit):

```sql
CREATE TABLE t (id INT PRIMARY KEY, v INT)
  PARTITION BY RANGE (id) (PARTITION p0 VALUES LESS THAN (10), PARTITION p1 VALUES LESS THAN (100));
INSERT INTO t VALUES (1, 10), (2, 20), (3, 30), (4, 40), (5, 50);
```

#### 경우 A: 다른 세션이 재분배한다 (틀린 답)

Session R (`csql -u dba <db> --no-auto-commit`)에서 Line 1~3을 실행한다. Line 3의 `SLEEP` 동안 Session D와 Session E를 차례로 실행한다(Line 2는 `t`가 아닌 표를 읽어 스냅숏만 잡는다).

```sql
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT COUNT (*) FROM db_root;
SELECT SLEEP (10);
SELECT id, v FROM t WHERE id + 0 > 0 ORDER BY id;
SELECT id FROM t WHERE id > 0 USING INDEX pk_t_id(+) ORDER BY id;
SELECT id, v FROM t WHERE id = 1 USING INDEX pk_t_id;
COMMIT;
```

Session D (autocommit):

```sql
UPDATE t SET v = 21 WHERE id = 2;
```

Session E (autocommit):

```sql
ALTER TABLE t REORGANIZE PARTITION p0 INTO (PARTITION p0a VALUES LESS THAN (3), PARTITION p0b VALUES LESS THAN (10));
```

#### 경우 B: 같은 트랜잭션이 재분배한다 (debug assert)

Session R (`csql -u dba <db> --no-auto-commit`)에서 Line 1~3을 실행하고, Line 3의 `SLEEP` 동안 Session D를 실행한다.

```sql
SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;
SELECT COUNT (*) FROM t;
SELECT SLEEP (10);
ALTER TABLE t REORGANIZE PARTITION p0 INTO (PARTITION p0a VALUES LESS THAN (3), PARTITION p0b VALUES LESS THAN (10));
SELECT id FROM t WHERE id + 0 > 0 ORDER BY id;
SELECT id FROM t WHERE id > 0 USING INDEX pk_t_id(+) ORDER BY id;
SELECT id, v FROM t WHERE id = 2 USING INDEX pk_t_id;
COMMIT;
```

Session D (autocommit):

```sql
UPDATE t SET v = 21 WHERE id = 2;
```

실행 기록: 위 순서를 두 세션 스크립트(Session R은 FIFO로 문장을 넣고, Session R이 잠금을 잡은 것을 `cubrid lockdb`로 확인한 뒤 다음 세션 실행)로 돌렸다. `SLEEP` 형태는 같은 순서를 손으로 재현하기 위한 표기다.

### Expected Result

Session R의 스냅숏에서 2번 행은 `v = 20`이고, 1~5번 행이 모두 보인다.

- 경우 A: heap 경로 `1 10, 2 20, 3 30, 4 40, 5 50`. 커버링 인덱스 `1 2 3 4 5`. PK 조회 `1 10`.
- 경우 B: heap 경로 `1 2 3 4 5`. 커버링 인덱스 `1 2 3 4 5`. PK 조회 `2 20`.

### Actual Result

두 빌드에서 같다.

- 경우 A: heap 경로 `1 10, 3 30, 4 40, 5 50`(2번 행 없음). 커버링 인덱스와 PK 조회 모두 `There are no results.` 커밋 뒤 새 스냅숏에서는 `1 10, 2 21, 3 30, 4 40, 5 50`으로 맞다.
- 경우 B: heap 경로 `1 3 4 5`(2번 행 없음). 커버링 인덱스 `1 2 3 4 5`. PK 조회에서 클라이언트가 `ERROR: Your transaction has been aborted by the system due to server failure or mode change.`를 받고 서버가 중단된다. 서버 호출 스택(서버의 crash call stack 출력):

```text
[31] __assert_fail
[30] scan_next_index_lookup_heap(...) at src/query/scan_manager.c:8683
[29] scan_next_index_scan(...) at src/query/scan_manager.c:7379
[28] scan_next_scan_local(...) at src/query/scan_manager.c:5704
[27] scan_handle_single_scan(...) at src/query/scan_manager.c:9544
[26] scan_next_scan(...) at src/query/scan_manager.c:10817
[25] qexec_next_root_row(...) at src/query/query_executor.c:16634
```

(줄 번호는 CUBRID/cubrid#8901 head 빌드 기준이다. `scan_manager.c`는 develop과 같고, 8683행은 8680행 assert 문장의 디버그 정보 위치다.)

### Additional Information

관련 이슈 (중복 아님):

| 이슈 | 관계 |
| --- | --- |
| CBRD-27676 | 스냅숏보다 늦게 만든 인덱스를 REPEATABLE READ 트랜잭션이 쓰면 틀린 답을 얻는다. 원인 계열이 같다(스냅숏 뒤의 DDL이 옛 버전을 담지 못함). 이 이슈는 인덱스 생성이 아니라 파티션 재분배이며, heap 경로도 행을 잃는다. |
| CBRD-27677 | 온라인 인덱스에서 같은 `scan_next_index_lookup_heap` assert. 키가 보이는 버전 없는 행을 가리키는 구조가 같고, 트리거(온라인 인덱스 vs 재분배)가 다르다. |
| CBRD-27675 | REPEATABLE READ 트랜잭션이 온라인 인덱스를 만들면 옛 키가 들어간다. 같은 "스냅숏보다 늦은 DDL" 계열이다. |
| CBRD-28107 | 재분배 redo의 DELID 문제와 삭제 행 인덱스 키 문제. CUBRID/cubrid#8901 리뷰 중 이 결함을 찾았다. 그 수정은 이 결함을 고치지도 악화하지도 않는다. 같은 PR은 "재분배 트랜잭션 자신의 RR 스냅숏에서 스냅숏 뒤에 삭제된 행이 heap에는 보이고 인덱스에는 안 보이는" 좁은 경우를 새로 남기며, 이 이슈의 해결 방안과 함께 다룰 수 있다. |

ANALYSIS에서 확인할 것:
- release 빌드에서 경우 B의 PK 조회가 내는 답(행 없음으로 추론).
- REMOVE PARTITIONING·COALESCE PARTITION(인덱스 재생성)과 SERIALIZABLE에서의 결과.
- 영향 버전 범위. PREV_VERSION을 지우는 재분배 경로가 언제부터인지 확인하지 않았다.
- 재분배보다 먼저 잡힌 스냅숏에 대해 무엇을 보장할지(옛 버전을 이어 줄지, 그런 스냅숏의 접근을 오류로 막을지)는 CBRD-27676·CBRD-27677과 함께 정하는 편이 일관된다.

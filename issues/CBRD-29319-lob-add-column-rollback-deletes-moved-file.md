# [LOB] savepoint 뒤에 ADD COLUMN으로 만든 열로 옮긴 BFILE, CFILE 파일이 그 savepoint로 롤백할 때 지워져, 복원된 행의 값을 읽을 수 없다

**한 줄 요약**: [PR #9462](https://github.com/CUBRID/cubrid/pull/9462)(CBRD-29071) 코드 리뷰에서 찾은 기존 결함으로, savepoint 뒤에 추가한 LOB 열로 옮긴 파일이 `ROLLBACK TO SAVEPOINT` 때 새 열의 디렉터리와 함께 지워져, 복원된 행의 값을 읽을 수 없는 문제를 다룬다.

## Issue Triage

**이슈 수행 목적**: savepoint로 롤백해 `ADD COLUMN` 과 `UPDATE` 를 취소하면, 복원된 행의 BFILE, CFILE 값을 savepoint 시점 그대로 읽을 수 있게 한다.

**이슈 수행 이유**: 같은 트랜잭션에서 INSERT한 행의 LOB 파일은 UPDATE할 때 대상 열의 디렉터리로 옮겨진다. 부분 롤백은 새 열의 디렉터리를 먼저 지우고, 그 뒤에 파일을 원래 이름으로 되돌리려 한다. 되돌릴 파일이 이미 없으므로 값을 잃는다. PR #9462는 파일 이름을 되돌리는 방법만 고치므로, 적용한 빌드에서도 똑같이 재현된다.

**영향**: 롤백과 커밋은 오류 없이 끝나고, 나중에 값을 읽을 때 `External file ... was not found` 오류가 난다. 파일이 디스크에서 지워지므로 값을 되살릴 수 없다. 다음 조건이 모두 맞을 때 생긴다: LOB 행을 INSERT한 트랜잭션에서, savepoint를 만들고, LOB 열을 추가하고, 그 행의 LOB을 새 열로 옮기고, savepoint로 롤백한 뒤 커밋한다. 이 조합이 실제 업무에서 쓰인 사례는 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

[AI 작성] 이 본문은 AI가 작성했다. 실행해서 확인한 내용과 소스만 읽고 판단한 내용을 아래에 나누어 적었다.

BFILE, CFILE 값은 열마다 따로 있는 디렉터리의 외부 파일에 저장된다. 같은 트랜잭션에서 INSERT한 행을 `UPDATE t SET c = b, b = NULL` 로 바꾸면, 서버는 파일을 복사하지 않고 `b` 열의 디렉터리에서 `c` 열의 디렉터리로 옮긴다. savepoint로 롤백하면 이 이동을 취소해 행이 다시 `b` 의 파일을 읽을 수 있어야 한다.

`c` 가 savepoint 뒤에 `ADD COLUMN` 으로 추가한 열이면 이 복원이 실패한다. 롤백한 행은 `b` 의 옛 경로를 가리키지만, 파일은 디스크 어디에도 없다.

### 실행해서 확인한 내용

아래 경우를 debug 빌드 두 개에서 실행했다. 하나는 PR #9462가 없는 develop `5d86d4e3a3` 이고, 다른 하나는 PR #9462의 `c3fda94993` 이다.

| 경우 | PR #9462 없음 | PR #9462 적용 |
|---|---|---|
| Repro의 BFILE 경우 (SA 모드, 서버 모드) | 값을 잃음 | 값을 잃음 |
| 같은 순서를 CFILE로 실행 (SA 모드) | 값을 잃음 | 값을 잃음 |
| `ADD COLUMN` 을 savepoint 전에 커밋 (SA 모드) | 값을 읽지 못함 (CBRD-29071) | 정상 |
| `b` 를 비우지 않고 `SET c = b` 만 실행 (SA 모드) | 정상 | 정상 |
| 이미 커밋된 행에 `SET c = b, b = NULL` 실행 (SA 모드) | 정상 | 정상 |
| 롤백하지 않고 커밋 (SA 모드) | 정상 | 정상 |

셋째 경우가 이 이슈와 CBRD-29071을 나눈다. PR #9462를 적용하면 새 열을 savepoint 전에 추가한 경우는 고쳐지고, savepoint 뒤에 추가한 경우만 남는다. PR #9462가 없는 빌드의 셋째 경우에서는 파일이 다른 이름으로 디스크에 남아 있었다. 이 이슈의 경우에는 파일 자체가 없다.

### 소스만 읽고 판단한 내용

원인은 부분 롤백의 처리 순서이다. 디버거나 로그로 이 순서를 직접 관찰하지는 않았다. 줄 번호는 develop `9c63c1786c` 기준이다.

1. `ADD COLUMN` 은 [`xlob_create_dir ()`](https://github.com/CUBRID/cubrid/blob/9c63c1786c5d0f3a98191eaa5bf4c2f4b5d7c528/src/transaction/locator_sr.c#L19544-L19571)에서 새 열의 디렉터리를 만들고, 롤백하면 이 디렉터리를 지우도록 undo 로그 `RVHF_LOB_REMOVE_DIR` 을 남긴다.
2. `ROLLBACK TO SAVEPOINT` 를 처리하는 `log_abort_partial ()` 은 [`log_sysop_abort ()` 로 undo를 먼저 실행하고, 그 뒤에 `tx_lob_locator_clear ()` 로 LOB 파일 이름을 되돌린다](https://github.com/CUBRID/cubrid/blob/9c63c1786c5d0f3a98191eaa5bf4c2f4b5d7c528/src/transaction/log_manager.c#L6387-L6392).
3. undo에서 [`heap_rv_lob_remove_dir ()`](https://github.com/CUBRID/cubrid/blob/9c63c1786c5d0f3a98191eaa5bf4c2f4b5d7c528/src/storage/heap_file.c#L38793)이 새 열의 디렉터리를 안에 있는 파일까지 지운다. 옮겨 온 파일도 이때 지워진다.
4. 이어서 `tx_lob_locator_clear ()` 가 파일을 옛 이름으로 되돌리려 하지만 파일이 없다. 이 실패는 사용자에게 오류로 전달되지 않는다.

문장이 실패했을 때 그 문장만 취소하는 경로도 [undo를 먼저 실행한다](https://github.com/CUBRID/cubrid/blob/9c63c1786c5d0f3a98191eaa5bf4c2f4b5d7c528/src/transaction/transaction_sr.c#L426-L440). 이 경로에서 같은 문제가 생기는지는 확인하지 않았다.

### 확인하지 않은 내용

- release 빌드와 develop `9c63c1786c` 빌드에서는 실행하지 않았다. `9c63c1786c` 에서는 위 처리 순서가 그대로인 것만 소스로 확인했다.
- 11.4 이하에서는 실행하지 않았다. release/11.4 소스에는 `xlob_create_dir ()`, `RVHF_LOB_REMOVE_DIR`, 열 디렉터리로 파일을 옮기는 `elo_copy_with_prefix ()` 가 없어서 해당하지 않는다고 판단했다.
- 분할 테이블과 복제 환경에서는 실행하지 않았다.

## Test Build

- CUBRID 11.5.0 (11.5.0.3696-5d86d4e) 64bit debug build for Linux: develop, PR #9462 없음
- CUBRID 11.5.0 (11.5.0.3700-c3fda94) 64bit debug build for Linux: PR #9462 적용

## Repro

다음 내용을 `repro.sql` 로 저장하고 빈 DB에서 `csql -S -u dba -e -i repro.sql testdb` 로 실행한다. 서버를 띄우고 `csql -u dba -e -i repro.sql testdb@localhost` 로 실행해도 결과가 같다.

```sql
;autocommit off
CREATE TABLE t (id INT PRIMARY KEY, b BFILE);
INSERT INTO t VALUES (1, BIT_TO_BFILE (X'4141'));
COMMIT;

INSERT INTO t SELECT 2, b FROM t WHERE id = 1;
SAVEPOINT s1;
ALTER TABLE t ADD COLUMN c BFILE;
UPDATE t SET c = b, b = NULL WHERE id = 2;
SELECT id, b, c, BFILE_TO_BIT (c) FROM t WHERE id = 2;
ROLLBACK TO SAVEPOINT s1;
COMMIT;

SELECT id, b FROM t ORDER BY id;
SELECT id, BFILE_TO_BIT (b) FROM t WHERE id = 2;
```

## Expected Result

마지막 SELECT가 savepoint 시점의 값 `X'4141'` 을 돌려준다.

## Actual Result

롤백 전에는 `c` 의 값을 읽을 수 있다. 파일은 새 열의 디렉터리 `5761_0_5760_2` 에 있다.

```text
id  b     c                                                                bfile_to_bit(c)
 2  NULL  file:5761_0_5760_2/ces_129/dba.t.00001798022552623966_5154       X'4141'
```

`ROLLBACK TO SAVEPOINT` 와 `COMMIT` 은 오류 없이 끝난다. 그 뒤 행 2는 옛 경로를 가리키고, 값을 읽으면 오류가 난다.

```text
id  b
 1  file:5761_0_5760_0/ces_142/dba.t.00001798022552573048_1567
 2  file:5761_0_5760_0/ces_643/dba.t.00001798022552619134_2278

ERROR: External file "5761_0_5760_0/ces_643/dba.t.00001798022552619134_2278" was not found.
```

LOB 디렉터리 전체에 남은 파일은 행 1의 파일 하나뿐이다.

```text
./5761_0_5760_0/ces_142/dba.t.00001798022552573048_1567
```

## Additional Information

ANALYSIS에서 확인할 점은 다음과 같다.

- undo가 디렉터리를 지우기 전에 LOB 파일 이름을 먼저 되돌리는 방법을 후보로 검토한다. 검증하지 않은 제안이다. 순서를 바꿔도 `tx_lob_locator_clear ()` 의 다른 처리에 문제가 없는지 확인해야 한다.
- 문장 하나가 실패했을 때의 취소 경로도 함께 고칠지 정해야 한다.

관련 이슈는 다음과 같다.

- [CBRD-29061](https://jira.cubrid.org/browse/CBRD-29061): `ADD COLUMN` 을 롤백하면 기존 LOB 열의 디렉터리가 지워지는 문제이다. 원인은 새 열을 잘못 고르는 것이다. 이 이슈에서는 새로 만든 디렉터리만 지워지지만 그 안에 되돌려야 할 파일이 있다. 그래서 CBRD-29061에서 제안한 속성 ID 비교로 새 열을 바르게 골라도 이 문제는 남는다고 판단했다.
- [CBRD-29071](https://jira.cubrid.org/browse/CBRD-29071): UPDATE로 옮긴 LOB 파일의 이름이 부분 롤백 때 바르게 복원되지 않는 문제이다. PR #9462가 이 이슈를 고친다.
- [CBRD-28725](https://jira.cubrid.org/browse/CBRD-28725): savepoint 뒤에 지운 LOB 파일이 롤백한 뒤에도 커밋 때 지워지는 문제이다. 이 이슈에서는 커밋이 아니라 롤백 중에 디렉터리와 함께 지워진다.

LOB 롤백을 다루는 열린 PR [#8881](https://github.com/CUBRID/cubrid/pull/8881), [#8851](https://github.com/CUBRID/cubrid/pull/8851), [#9105](https://github.com/CUBRID/cubrid/pull/9105)의 변경 내용도 읽었다. undo와 `tx_lob_locator_clear ()` 의 순서를 바꾸는 PR은 없었다. 이 PR들을 적용해 실행하지는 않았다.

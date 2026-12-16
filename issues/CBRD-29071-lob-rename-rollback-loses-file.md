# [LOB] 같은 트랜잭션에서 INSERT한 행의 LOB을 UPDATE한 뒤 롤백하면 LOB 파일 이름이 복원되지 않아 값을 읽을 수 없다

**한 줄 요약**: UPDATE가 옮기거나 이름을 바꾼 LOB 파일을 savepoint 롤백이나 문장 실패 롤백이 원래 이름으로 되돌리지 못해, 커밋한 행의 LOB을 읽을 수 없게 되는 결함을 다룬다. CBRD-28725의 PR [#9105](https://github.com/CUBRID/cubrid/pull/9105)를 리뷰하다가 찾았고, 그 PR의 수정 범위에는 들어 있지 않다.

## Issue Triage

**이슈 수행 목적**: UPDATE를 savepoint까지 롤백하거나 UPDATE 문이 실패해도, 복원된 행의 LOB을 UPDATE 전과 똑같이 읽을 수 있게 한다.

**이슈 수행 이유**: 같은 트랜잭션에서 INSERT한 행에 `UPDATE t SET b = b`처럼 기존 LOB 값을 다시 쓰고 롤백하면, 행은 원래 경로를 가리키지만 파일은 다른 이름으로 남는다. 롤백과 커밋은 오류 없이 끝나므로 나중에 값을 읽을 때에야 문제가 드러난다.

**영향**: 커밋한 행의 LOB을 읽으면 `External file "..." was not found.` 오류가 난다. develop과 11.4.7에서 재현했다. 사용자가 롤백하지 않아도 UPDATE가 고유 키 위반 등으로 실패하면 생긴다. 파일 내용은 다른 이름으로 LOB 디렉터리에 남지만, 그 파일을 가리키는 행이 없다. 이미 커밋된 행을 새 트랜잭션에서 UPDATE하고 롤백한 경우에는 생기지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

이 이슈에서 LOB은 값을 외부 파일에 저장하는 타입이다. develop에서는 CBRD-26929(`c1d6e687bf`)부터 `BFILE`, `CFILE`이고, 그 이전 빌드와 11.4에서는 `BLOB`, `CLOB`이다.

한 트랜잭션에서 LOB이 있는 행을 INSERT하고 기존 LOB 값을 다시 쓰는 UPDATE를 실행하면, UPDATE는 파일을 복사하지 않고 옮기거나 이름을 바꾼다. 이 UPDATE를 롤백하면 행은 이전 경로로 돌아가지만 파일은 이전 경로로 돌아가지 않는다. 롤백 함수가 이름 변경을 시도하기는 하지만 원래와 다른 이름을 만들고, 그 결과도 확인하지 않는다.

조건별로 확인한 결과는 다음과 같다.

| 조건 | develop (`BFILE`) | 11.4.7 (`BLOB`) |
|---|---|---|
| 같은 트랜잭션에서 `INSERT ... SELECT`한 행을 UPDATE, savepoint로 롤백 | 발생 | 발생 |
| 같은 트랜잭션에서 `INSERT ... SELECT`한 행을 UPDATE, 고유 키 위반으로 문장 실패 | 발생 | 발생 |
| 같은 트랜잭션에서 `INSERT ... VALUES`한 행을 UPDATE, savepoint로 롤백 | 미발생 | 발생 |
| 이미 커밋된 행을 UPDATE, savepoint로 롤백 | 미발생 | 미발생 |
| `INSERT ... SELECT`한 행에서 LOB이 아닌 열만 UPDATE, savepoint로 롤백 | 미발생 | 미발생 |
| `INSERT ... SELECT`한 행을 UPDATE, 롤백하지 않고 커밋 | 미발생 | 미발생 |

## Test Build

- CUBRID 11.5.0 develop (`11.5.0.3508-075eb7b`), debug build, Linux x86_64: `INSERT ... SELECT`의 savepoint 롤백과 문장 실패를 재현했다.
- CUBRID 11.5.0 (`11.5.0.3548-ea95832`), debug build, Linux x86_64: 위 develop에 PR #8544를 합친 빌드다. 표의 모든 조건과 아래 파일 목록을 확인했다.
- CUBRID 11.4.7 (`11.4.7.2010-1e7b71d`), debug build, Linux x86_64: 표의 모든 조건과 아래 파일 목록을 확인했다.

위 결과는 모두 SA 모드(`csql -S`)에서 얻었다. CBRD-26929 이전의 develop(`11.5.0.3480-b018845`, `BLOB`)에서는 CS 모드에서도 savepoint 롤백과 문장 실패가 똑같이 재현됐다.

## Repro

develop 기준이다. 11.4에서는 `BFILE`을 `BLOB`으로, `BIT_TO_BFILE`을 `BIT_TO_BLOB`으로, `BFILE_TO_BIT`를 `BLOB_TO_BIT`로 바꾼다.

```bash
mkdir lob
cubrid createdb --db-volume-size=64M --log-volume-size=64M -F "$PWD" -B "$PWD/lob" lobdb en_US.utf8
csql -S -u dba -i repro.sql lobdb
find lob -type f
```

`repro.sql` (savepoint 롤백):

```sql
;autocommit off
CREATE TABLE t (id INT PRIMARY KEY, b BFILE);
INSERT INTO t VALUES (1, BIT_TO_BFILE (X'4141'));
COMMIT;

INSERT INTO t SELECT 2, b FROM t WHERE id = 1;
SAVEPOINT s1;
UPDATE t SET b = b WHERE id = 2;
SELECT id, b FROM t WHERE id = 2;
ROLLBACK TO SAVEPOINT s1;
COMMIT;

SELECT id, b FROM t WHERE id = 2;
SELECT id, BFILE_TO_BIT (b) FROM t WHERE id = 2;
```

사용자가 롤백하지 않고 UPDATE 문이 실패하는 경우:

```sql
;autocommit off
CREATE TABLE t2 (id INT PRIMARY KEY, b BFILE);
INSERT INTO t2 VALUES (1, BIT_TO_BFILE (X'4141'));
COMMIT;

INSERT INTO t2 SELECT 2, b FROM t2 WHERE id = 1;
UPDATE t2 SET id = 1, b = b WHERE id = 2;   -- 고유 키 위반으로 실패
COMMIT;

SELECT id, BFILE_TO_BIT (b) FROM t2 WHERE id = 2;
```

## Expected Result

두 경우 모두 2번 행의 LOB 값 `X'4141'`을 읽는다.

## Actual Result

두 경우 모두 마지막 SELECT가 실패한다. 다음은 savepoint 롤백의 결과다.

```text
ERROR: External file "5313_0_5312_0/ces_294/dba.t.00001797413396150041_5467" was not found.
```

2번 행이 가리키는 경로와 디스크에 남은 파일은 다음과 같다.

| 시점 | develop (`ea95832` 빌드) | 11.4.7 |
|---|---|---|
| UPDATE 전, 행의 경로 | `5313_0_5312_0/ces_294/dba.t.00001797413396150041_5467` | `ces_203/dba.t.00001797413388204137_2790` |
| UPDATE 후, 행의 경로 | `5313_0_5312_0/ces_108/dba.t.00001797413396151753_4328` | `ces_203/dba.t.t.00001797413388204137_2790` |
| 롤백과 커밋 후, 행의 경로 | UPDATE 전과 같음 | UPDATE 전과 같음 |
| 롤백과 커밋 후, 디스크의 파일 | `5313_0_5312_0/ces_108/dba.t.t.00001797413396151753_4328` | `ces_203/dba.t.t.t.00001797413388204137_2790` |

## Additional Information

### 원인 분석

소스 위치는 develop `9a89dff14a` 기준이다. 재현한 `075eb7b` 이후 아래 파일의 해당 코드는 바뀌지 않았다.

1. UPDATE는 이전 LOB을 `LOB_PERMANENT_DELETED` 상태로 바꾼 뒤 같은 LOB을 새 값으로 다시 넣는다. 이때 파일을 복사하지 않는다.
   - develop의 서버 실행 경로는 [`elo_copy_with_prefix ()`](https://github.com/CUBRID/cubrid/blob/9a89dff14a51cddbeb8e0589a907d3e6289673dd/src/object/elo.c#L402-L405)에서 파일을 새 디렉터리의 새 고유 이름으로 옮긴다. CBRD-26477(#6886)에서 추가된 동작이며 11.4에는 없다.
   - 11.4는 [`elo_copy ()`](https://github.com/CUBRID/cubrid/blob/1e7b71d8ad387aec6b1d82526375268154765157/src/object/elo.c#L264)에서 `es_rename_file ()`로 이름을 바꾼다.
2. 부분 롤백은 [`tx_lob_locator_clear ()`](https://github.com/CUBRID/cubrid/blob/9a89dff14a51cddbeb8e0589a907d3e6289673dd/src/transaction/transaction_transient.cpp#L496-L505)에서 이전 상태로 돌아가며 파일 이름도 되돌리려 한다. 이때 이전 경로 전체가 아니라 그 안의 테이블 이름 부분(`dba.t`)만 `es_rename_file ()`에 넘긴다.
3. [`es_rename_path ()`](https://github.com/CUBRID/cubrid/blob/9a89dff14a51cddbeb8e0589a907d3e6289673dd/src/storage/es_posix.c#L218-L257)는 현재 디렉터리를 그대로 두고, 파일 이름에서 첫 번째 `.` 앞부분만 새 이름으로 바꾼다. 그래서 이전 경로가 나오지 않는다.
   - develop에서는 옮긴 디렉터리와 새 고유 번호가 그대로 남는다.
   - 테이블 이름에 `.`이 있으면(`dba.t`) 이름을 바꿀 때마다 `.t`가 하나씩 늘어난다. 11.4의 `dba.t.t`와 `dba.t.t.t`가 이 결과다.
4. `tx_lob_locator_clear ()`는 `es_rename_file ()`의 반환값을 무시한다. 11.4와 develop의 파일 목록을 보면 이름 변경 자체는 성공하지만 결과 이름이 행의 경로와 다르다. 이 불일치는 검사되지 않는다.

### 버전 범위

- 11.2와 11.3의 `elo_copy ()`, `es_rename_path ()`, `tx_lob_locator_clear ()`도 11.4와 같은 방식으로 이름을 바꾼다. 실행해서 확인하지는 않았다.
- 11.0 이하는 테이블 이름에 소유자(`dba.`)가 붙지 않아 결과가 다를 수 있다. 확인하지 않았다.

### ANALYSIS에서 확인할 사항

- 롤백할 때 테이블 이름으로 새 이름을 만들지 않고, 이전 상태에 저장된 경로로 파일을 되돌리는 방향이 후보다.
- INSERT, UPDATE 트리거가 있으면 DML이 클라이언트 경로로 실행된다. CBRD-26929 이전의 develop(`b018845`)에서는 이 경로에서도 같은 증상이 나왔다. 수정 범위에 함께 넣을지 확인해야 한다.
- OwFS 저장소에서는 확인하지 않았다.

### 관련 이슈

- [CBRD-28725](https://jira.cubrid.org/browse/CBRD-28725): savepoint 뒤에 지운 LOB의 삭제 기록이 롤백 뒤에도 남아 커밋 때 파일이 지워지는 결함이다. 오류 메시지는 같지만 원인이 다르다. 수정 PR #9105를 적용한 빌드(`ef1e9f3`)에서도 이 이슈는 재현된다.
- [CBRD-26477](https://jira.cubrid.org/browse/CBRD-26477): LOB 파일을 복사하지 않고 칼럼 디렉터리로 옮기도록 바꾼 이슈다.
- [CBRD-27892](https://jira.cubrid.org/browse/CBRD-27892): 트리거가 있는 테이블에서 UPDATE한 LOB이 서버 재기동 때 지워지는 결함이다. 롤백과는 관계가 없다.
- [CBRD-29061](https://jira.cubrid.org/browse/CBRD-29061): `ALTER TABLE ... ADD COLUMN`이 취소될 때 LOB 파일이 지워지는 결함이다. DML 롤백과는 관계가 없다.

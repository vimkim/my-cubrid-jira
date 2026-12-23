# ALTER TABLE DROP/RENAME/MODIFY/CHANGE COLUMN에서 컬럼명을 대문자로 쓰면 histogram이 삭제되지 않는다

**한 줄 요약**: [PR #9316](https://github.com/CUBRID/cubrid/pull/9316#discussion_r5012336830)([CBRD-29064](https://jira.cubrid.org/browse/CBRD-29064)) 리뷰에서 지적된 기존 결함으로, ALTER TABLE의 DROP/RENAME/MODIFY/CHANGE COLUMN 구문에 컬럼명을 대문자로 쓰면 `_db_histogram`의 소문자 행이 삭제되지 않는 문제를 다룬다.

## Issue Triage

**이슈 수행 목적**: ALTER TABLE의 `DROP`/`RENAME`/`MODIFY`/`CHANGE COLUMN` 구문에서 컬럼 이름을 대소문자 구분 없이 지정해도 `_db_histogram`의 대상 컬럼 히스토그램이 일관되게 삭제되게 한다.

**이슈 수행 이유**: `do_alter()`와 `do_alter_clause_change_attribute()`가 스키마에 저장된 소문자 속성명 대신 파스 트리의 `info.name.original`을 그대로 `db_get_histogram()`과 `sm_drop_histogram()`에 넘긴다. `_db_histogram` 조회(`db_find_multi_unique`, `db_find_multi_unique_catalog`)가 `key_attr` 정확 일치(대소문자 구분)로 동작하므로 대문자로 쓴 컬럼명의 히스토그램을 찾지 못한다.

**영향**: `MODIFY`/`CHANGE COLUMN`으로 타입이나 ENUM 원소를 바꾼 뒤에도 기존 히스토그램이 남아 옵티마이저 선택도가 크게 왜곡된다(리뷰 재현 기준 `e='blue'` 선택도 `0.9` vs 실제 `0.1`, `c='1'` `0.001` vs 실제 `0.9`). `DROP`/`RENAME COLUMN`에서는 고아 히스토그램 행이 `_db_histogram`에 남을 수 있다(코드 경로 확인, 실행 미검증).

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

CUBRID는 컬럼을 생성할 때 소문자 정규화 이름으로 `_db_histogram`의 `key_attr`를 저장하지만, ALTER TABLE의 히스토그램 삭제 경로 네 곳은 파스 트리의 원문 문자열(`info.name.original`)을 그대로 조회에 사용한다.

- `do_alter()` (`src/query/execute_schema.c:2125-2239`): `PT_DROP_ATTR_MTHD`, `PT_MODIFY_ATTR_MTHD`, `PT_RENAME_ATTR_MTHD`가 `info.name.original`을 `db_get_histogram()` (`src/optimizer/histogram/histogram_cl.cpp:3643-3667`)에 그대로 전달한다.
- `do_alter_clause_change_attribute()` (`src/query/execute_schema.c:12412-12428`): `MODIFY`/`CHANGE COLUMN`(`PT_CHANGE_ATTR`)이 `hist_new_name`, `hist_old_name`(`info.name.original`)을 `drop_changed_attribute_histogram()` -> `sm_drop_histogram()` (`src/object/schema_manager.c:15867-15898`) -> `smt_check_histogram_exist()` (`src/object/schema_template.c:2011-2038`)에 그대로 전달한다. `MODIFY`에는 `attr_old_name`이 없고, `CHANGE`에서도 기존 컬럼명을 대문자로 쓰면 소문자 행을 찾지 못한다.
- `db_get_histogram()`과 `smt_check_histogram_exist()`는 `(class_of, key_attr)`를 대소문자 구분 정확 일치(`db_find_multi_unique`, `db_find_multi_unique_catalog`)로 조회하므로 `'C'`나 `'E'`로는 `'c'`, `'e'` 행이 검색되지 않는다.

PR #9316(`CBRD-29064`)은 `CHANGE c1 C1 <new type>`처럼 이전 이름이 소문자인 경우의 `strcmp` 비교만 보완했으며, 대문자 입력으로 `MODIFY`/`DROP`/`RENAME`/`CHANGE`를 실행할 때 남는 기존 동작은 네 경로를 함께 다루기 위해 별도 후속 이슈로 분리했다.

ANALYSIS에서 확인할 사항은 다음과 같다.

- `DROP`/`RENAME`/`MODIFY`/`CHANGE COLUMN` 네 경로에서 파스 트리의 `info.name.original` 대신 스키마에 저장된 속성명(`att->header.name` 등) 또는 소문자 정규화 이름을 일관되게 사용하도록 정리하는 방안
- `DROP HISTOGRAM`, `UPDATE STATISTICS` 등 다른 히스토그램 DDL 경로에도 동일한 대소문자 불일치가 있는지 여부

## Test Build

`develop` (`11.5`/`guava`), merge-base `3d41155f12` 및 PR #9316 head `5e02337217` debug 빌드(`beyondykk9` 리뷰 재현 보고 기반). 히스토그램 지원([CBRD-26202](https://jira.cubrid.org/browse/CBRD-26202), PR #7180)은 `develop`(`guava`)에만 포함된다.

## Repro

리뷰에서 검증된 `MODIFY COLUMN` 재현 SQL이다.

```sql
create table t5 (c int, e enum('red','green','blue'));
insert into t5 select case when rownum <= 900 then 1 else rownum end,
  case when rownum <= 900 then 'red' else 'blue' end from db_class x, db_class y limit 1000;
update statistics on t5;
alter table t5 modify column E enum('blue','green','red');
alter table t5 modify column C varchar(20);
select attr_name from db_histogram where class_name='t5';
```

미실행 추가 확인 제안(`DROP`/`RENAME`/`CHANGE` 경로):

```sql
-- proposed (unexecuted):
-- alter table t5 change column C c2 varchar(20);
-- alter table t5 rename column C2 as c3;
-- alter table t5 drop column C3;
```

## Expected Result

`MODIFY`로 타입·ENUM을 변경한 뒤 `db_histogram`에서 `'c'`, `'e'`가 삭제되고 이후 실행 계획에 오래된 선택도가 쓰이지 않는다(`DROP`/`RENAME`/`CHANGE`에서도 동일).

## Actual Result

`MODIFY` 뒤에도 `db_histogram`에 `'c'`, `'e'`가 남고, 실행 계획에서 `e='blue'`가 `sel 0.9`(실제 `100/1000`), `c='1'`이 `sel 0.001`(실제 `900/1000`)로 추정된다(`base`와 PR #9316 동일).

## Additional Information

- 작성 표시: AI 작성 (PR #9316 리뷰 후속 이슈)
- 분리 원본: [CBRD-29064](https://jira.cubrid.org/browse/CBRD-29064), [PR #9316 리뷰 스레드](https://github.com/CUBRID/cubrid/pull/9316#discussion_r5012336830)
- 관련 이슈: [CBRD-26202](https://jira.cubrid.org/browse/CBRD-26202) (옵티마이저 히스토그램 도입), [CBRD-28745](https://jira.cubrid.org/browse/CBRD-28745) (히스토그램 DDL/카탈로그 점검, 대소문자 미정규화 미포함)

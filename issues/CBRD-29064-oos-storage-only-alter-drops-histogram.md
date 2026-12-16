# [OOS] STORAGE나 INVISIBLE만 바꾸는 ALTER가 컬럼의 histogram을 지운다

**한 줄 요약**: PR #7990(OOS) 최종 리뷰에서 나온 문제([CBRD-28277](https://jira.cubrid.org/browse/CBRD-28277) 체크리스트 6번)로, 값과 타입이 그대로인 ALTER가 컬럼의 histogram을 지우지 않게 하는 후속 이슈다.

## Issue Triage

**이슈 수행 목적**: STORAGE 정책이나 INVISIBLE 속성처럼 값의 의미를 바꾸지 않는 ALTER 뒤에도 컬럼의 histogram이 남게 한다.

**이슈 수행 이유**: `ALTER TABLE ... MODIFY` 는 무엇을 바꾸는지 보지 않고 대상 컬럼의 histogram을 지운다. OOS의 STORAGE 구문이 추가되면서 데이터는 그대로 두고 저장 정책만 바꾸는 ALTER가 생겼다. PR #8843은 삭제 정책의 설계 판단이 필요하다는 이유로 이 항목을 제외했다.

**영향**: ALTER를 실행한 뒤 다음 `UPDATE STATISTICS` 전까지 옵티마이저가 그 컬럼의 histogram 없이 선택도를 추정한다. 오류나 경고가 없어 사용자가 알기 어렵다. 실제로 실행 계획이 나빠진 사례는 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

테이블 정의를 바꾸는 `MODIFY` 와 `CHANGE` 는 컬럼의 histogram을 두 곳에서 지운다.

- [`do_alter()`](https://github.com/CUBRID/cubrid/blob/9a89dff14a51cddbeb8e0589a907d3e6289673dd/src/query/execute_schema.c#L1945-L2010)는 각 절을 실행하기 전에 `MODIFY`, `CHANGE`, `DROP` 대상 컬럼의 histogram을 조건 없이 지운다.
- [`do_alter_clause_change_attribute()`](https://github.com/CUBRID/cubrid/blob/9a89dff14a51cddbeb8e0589a907d3e6289673dd/src/query/execute_schema.c#L12224-L12261)는 변경이 필요하다고 판정되면 histogram을 다시 지운다. STORAGE나 INVISIBLE만 바뀌어도 변경이 필요한 것으로 본다.

타입이나 ENUM 원소가 바뀌면 이전 histogram을 새 정의로 잘못 해석할 수 있으므로 삭제가 필요하다. STORAGE와 INVISIBLE은 값의 해석을 바꾸지 않으므로 같은 이유가 적용되지 않는다.

`do_alter()` 의 삭제가 먼저 실행되므로 두 번째 위치만 고쳐서는 histogram이 남지 않는다. 최근 histogram 결함을 고친 [PR #9071](https://github.com/CUBRID/cubrid/pull/9071)(CBRD-28745)도 이 동작을 바꾸지 않았다.

ANALYSIS에서 정할 것은 다음과 같다.

- histogram을 남겨도 되는 변경의 범위. 정의가 전혀 바뀌지 않는 `MODIFY` 도 지금은 histogram을 지운다.
- 변경 내용을 알기 전에 실행되는 `do_alter()` 의 삭제를 어디로 옮길지.

## Test Build

11.5.0.3509-93de184 (64bit release, PR #9275 head). develop `075eb7beb7` 에 OOS vacuum 시험용 코드만 더한 빌드이며, PR #8843과 PR #9071을 포함한다.

## Repro

새 DB에서 `csql -S -u dba` 로 실행했다.

```sql
create table t (a int, v varchar(200), s varchar(200));
insert into t select mod(rownum,100), 'v'||mod(rownum,50), 's'||mod(rownum,50)
  from db_class x, db_class y limit 5000;
update statistics on t with fullscan;
select key_attr from _db_histogram order by 1;

alter table t modify column v varchar(200) storage force_outline;
select key_attr from _db_histogram order by 1;

alter table t modify column s varchar(200);
select key_attr from _db_histogram order by 1;

alter table t modify column a int invisible;
select key_attr from _db_histogram order by 1;
```

## Expected Result

네 조회가 모두 `a`, `s`, `v` 를 돌려준다.

## Actual Result

| 시점 | 남은 histogram |
|---|---|
| 통계 수집 뒤 | `a`, `s`, `v` |
| `v` 의 STORAGE만 변경한 뒤 | `a`, `s` |
| `s` 를 같은 정의로 MODIFY한 뒤 | `a` |
| `a` 의 INVISIBLE만 변경한 뒤 | 없음 |

## Additional Information

- 상위 이슈: [CBRD-26978](https://jira.cubrid.org/browse/CBRD-26978)
- 분리 원본: [CBRD-28277](https://jira.cubrid.org/browse/CBRD-28277) 체크리스트 6번, [PR #8843](https://github.com/CUBRID/cubrid/pull/8843)의 제외 항목

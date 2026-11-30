# [SHOW] DBA 전용 SHOW 문을 DBA가 아닌 사용자가 JDBC로 실행하면 권한 오류 대신 -424(No statement to execute)를 받는다

**한 줄 요약**: CBRD-26659의 OOS 회귀 TC를 작성하다가, DBA가 아닌 사용자가 `SHOW HEAP OOS OF t` 같은 DBA 전용 SHOW 문을 JDBC로 실행하면 권한 거부 오류(`ER_AU_DBA_ONLY`) 대신 `-424`(`ER_IT_EMPTY_STATEMENT`, "No statement to execute.")를 받는 것을 확인했다. 드라이버 사용자에게 올바른 권한 오류를 돌려주어야 한다.

## Issue Triage

**이슈 수행 목적**: DBA 전용 SHOW 문을 권한 없는 사용자가 실행하면 csql과 같이 JDBC·CCI 등 CAS를 거치는 클라이언트도 권한 거부 오류(`ER_AU_DBA_ONLY`)와 그 메시지를 받게 한다.

**이슈 수행 이유**: 같은 문장을 csql로 실행하면 `Operation "show heap oos of " can only be performed by the DBA or a DBA group member.` 를 출력하지만, JDBC로 실행하면 오류 코드 -424 "No statement to execute." 를 받는다. 파서가 권한 오류를 설정한 뒤 파서 오류 없이 NULL 문장을 돌려주기 때문으로 보인다.

**영향**: JDBC·CCI 사용자와 애플리케이션은 권한 부족을 빈 문장 오류로 받아 원인을 알 수 없다. 오류 코드로 권한 부족을 처리하는 코드는 이 경우를 놓친다. CTP SQL 회귀는 JDBC로 실행하므로, DBA 전용 SHOW 문의 권한 거부를 SQL TC로 검증할 수 없다(CBRD-26659 TC는 shell에서 csql로 대신 확인했다). 확인한 문장은 `SHOW HEAP OOS` 뿐이며, 다른 DBA 전용 SHOW 문은 같은 코드 경로를 지나므로 같은 결과로 추정한다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

SHOW 문 중 메타데이터에 `only_for_dba` 가 설정된 문장(예: `SHOW HEAP OOS`, `SHOW HEAP HEADER`, `SHOW SLOTTED PAGE ...`)은 DBA 그룹 구성원만 실행할 수 있다. 파서는 SHOW 문을 내부 SELECT로 바꾸는 `pt_make_query_showstmt` (`src/parser/parser_support.c`)에서 이 권한을 검사한다.

```c
if (meta->only_for_dba)
  {
    if (!au_is_dba_group_member (Au_user))
      {
        er_set (ER_ERROR_SEVERITY, ARG_FILE_LINE, ER_AU_DBA_ONLY, 1, meta->alias_print);
        return NULL;
      }
  }
```

이 경로는 `er_set` 으로 오류를 설정하지만 파서 오류(`PT_ERROR` 등)는 남기지 않고 NULL을 반환한다. csql은 마지막으로 설정된 오류를 출력하므로 권한 오류 메시지가 보인다. CAS(브로커)를 거치는 JDBC 경로에서는 준비할 문장이 없는 것으로 처리되어 `-424` 가 반환되는 것으로 보인다. CAS 쪽에서 어떤 분기로 -424가 결정되는지는 ANALYSIS에서 확인해야 한다.

## Test Build

- CUBRID 11.5.0.3124-0c9f39b (CUBRID/cubrid PR #8128 head `0c9f39bd1c`, develop 기반), debug 빌드에서 관찰.
- 다른 릴리스 버전은 확인하지 않았다. 권한 검사 코드는 OOS와 무관한 SHOW 공통 경로다.

## Repro

DBA가 아닌 사용자로 같은 SHOW 문을 csql과 JDBC로 각각 실행한다.

```sql
-- dba로 준비
create table t (id int primary key, v bit varying);
insert into t values (1, cast(repeat('ab', 5000) as bit varying));
create user u1;
grant select on t to u1;
```

```sh
# csql (u1)
csql -u u1 <db> -c "show heap oos of dba.t"
```

JDBC(`u1` 로 접속)에서 `Statement.executeQuery("show heap oos of dba.t")` 를 실행하고 `SQLException.getErrorCode()` 를 확인한다.

## Expected Result

csql과 JDBC 모두 권한 거부 오류(`ER_AU_DBA_ONLY`, "Operation ... can only be performed by the DBA or a DBA group member.")를 받는다.

## Actual Result

- csql: `ERROR: Operation "show heap oos of " can only be performed by the DBA or a DBA group member.`
- JDBC: 오류 코드 `-424`, 메시지 "No statement to execute."

## Additional Information

- ANALYSIS 확인 사항: 다른 `only_for_dba` SHOW 문(예: `SHOW HEAP HEADER`, `SHOW LOG HEADER`)과 CCI에서도 같은 결과인지, 그리고 SHOW 외에 `er_set` 후 파서 오류 없이 NULL을 반환하는 다른 변환 경로가 있는지.
- 메시지 안의 문장 이름이 `show heap oos of ` 로 끝나 대상 테이블 이름이 빠지는 것은 별도 확인 대상이다.

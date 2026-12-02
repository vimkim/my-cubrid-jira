# [TC][flaky] 24_error_viewtable_percent_type_parameter.sql: PL/CSQL 프로시저의 둘째 DBMS_OUTPUT 줄에 첫째 줄의 문자열 리터럴이 간헐적으로 찍힌다

`sql/_05_plcsql/_01_testspec/_02_declaration/_09_percent_type/cases/24_error_viewtable_percent_type_parameter.sql`

**한 줄 요약**: develop CI의 PL/CSQL `%TYPE` TC가 간헐적으로 실패한다. 프로시저가 `DBMS_OUTPUT.put_line`으로 출력한 둘째 줄에 둘째 줄의 문자열 리터럴 `'v_SMALLINT  '` 대신 첫째 줄의 리터럴 `'v_SHORT     '`이 찍혔다. 이 이슈는 출력이 왜 바뀌는지 확인한다.

## Issue Triage

**이슈 수행 목적**: 이 TC가 같은 엔진, 같은 TC에서 매번 같은 출력을 내게 한다. 또 잘못된 문자열이 PL/CSQL 실행(또는 DBMS_OUTPUT 버퍼)의 결함인지 판정한다.

**이슈 수행 이유**: 최근 7주(2026-10-14 ~ 2026-12-02)에 1804회 실행 중 2회 실패했다. 두 실패의 diff는 똑같이 한 줄이다. 두 PR(#8668, #8741)은 PL/CSQL이나 DBMS_OUTPUT과 무관한 파일만 바꾼다. 같은 엔진 커밋, 같은 TC 커밋으로 다시 돌린 실행 1회는 통과했다. 두 실패 모두 shard 안에서 실패한 TC는 이것 하나뿐이고 서버 core도 없다.

**영향**: 실패가 나면 PR 작성자는 자기 변경과 무관한 실패를 조사하거나 CI를 다시 돌려야 한다. 그보다 중요한 위험은 따로 있다. 이 출력이 TC 문제가 아니라 엔진 문제라면, 사용자 프로시저가 오류 없이 다른 문자열을 출력하거나 사용할 수 있다. 출력에만 생기는지, 문자열 값 자체가 바뀌는지는 아직 모른다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 증상

TC는 뷰 `type_support`의 컬럼 타입을 `%TYPE`으로 받는 프로시저를 만든다. 프로시저는 매개변수마다 다음처럼 한 줄씩 출력한다.

```sql
dbms_output.put_line('v_SHORT     ' || v_SHORT    );
dbms_output.put_line('v_SMALLINT  ' || v_SMALLINT );
dbms_output.put_line('v_INTEGER   ' || v_INTEGER  );
```

`call type_support(-32768, -32768, -2147483648, ...)`의 출력에서 둘째 줄만 다르다. 두 실패의 diff가 같다.

```
 v_SHORT     -32768
-v_SMALLINT  -32768
+v_SHORT     -32768
 v_INTEGER   -2147483648
 v_INT       -2147483648
```

관측한 사실:

- 바뀐 것은 문자열 리터럴 부분이다. 값 `-32768`은 첫째 줄, 둘째 줄 모두 인자와 같아서, 값이 바뀌었는지는 이 출력으로 구분할 수 없다.
- 두 리터럴 `'v_SHORT     '`와 `'v_SMALLINT  '`은 길이가 12자로 같다. 두 매개변수의 타입(SHORT, SMALLINT)은 같은 타입이고, 넘긴 값도 같다. 이 공통점이 원인과 관련 있는지는 확인하지 않았다.
- 같은 출력의 나머지 14줄은 기대값과 같다.

### 발생 빈도 (2026-10-14 ~ 2026-12-02, develop 대상 CI, test_sql debug)

- 1804회 실행, 2회 실패, PR 2개
- 같은 엔진 커밋, 같은 TC 커밋에서 PASS와 FAIL이 함께 나온 묶음 1개(엔진 `1b3bc2a7fd`, TC `da1de17d`: run 45555386539 FAIL, run 45578225060 PASS)
- 두 실패 모두 shard sql/01에서 실패한 TC는 이것 하나다(success 3537 / fail 1). 서버 core는 남지 않았다.

| run | PR | 엔진 커밋 | 변경 범위 |
|---|---|---|---|
| https://github.com/CUBRID/cubrid/actions/runs/45555386539 | #8668 (CBRD-28138) | `1b3bc2a7fd` | `scan_manager.c`, `btree.c` |
| https://github.com/CUBRID/cubrid/actions/runs/46085747402 | #8741 (CBRD-27743) | `1279755ce7` | parser, dblink, XASL 직렬화 |

### Test Build

- CUBRID 11.5.0.3060-1b3bc2a (64bit optdebug build for Linux), PR #8668 head
- CUBRID 11.5.0.3135-1279755 (64bit optdebug build for Linux), PR #8741 head

### Repro

CI에서 2회 관측했다. 로컬 재현은 시도하지 않았다. 재현을 시도한다면, debug 빌드 서버에서 TC를 반복 실행하면서 둘째 줄이 바뀌는 빈도를 센다.

### ANALYSIS 확인 사항

- 잘못된 것이 출력 버퍼(DBMS_OUTPUT이 줄을 저장, 전달하는 경로)인가, 아니면 `'v_SMALLINT  ' || v_SMALLINT` 식을 평가한 결과인가?
- PL/CSQL이 생성한 코드나 PL 서버에서 같은 길이의 문자열 상수, 또는 같은 타입과 값의 인자를 캐시하거나 재사용하는 경로가 있는가?
- 이 TC가 CI에 있던 기간 가운데 왜 최근 2주 안에만 실패가 나왔는가(그 전의 기록이 없는 것인지, 최근 변경 뒤에 생긴 것인지)?

### 관련 이슈

- CBRD-28582: 2026년 12월 develop strict flaky 모음(상위 이슈)
- 중복 검색에서 같은 증상의 이슈는 찾지 못했다.

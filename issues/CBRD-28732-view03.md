# [TC][flaky] view03.sh: CDC 클라이언트 view03.c가 5회 추출 루프 안에 19개 이벤트를 모두 받지 못하고 성공 종료한다

`shell/_37_elderberry/cbrd_23842_cdc/ddl/view/view03/cases/view03.sh`

**한 줄 요약**: develop CI의 CDC view03 TC가 간헐적으로 실패하며, 보관된 실패 실행 3건 모두 `view03.c`가 기대된 19개 DDL/DML 로그 항목 중 뒤쪽 항목을 받지 못한 채 `[SUCCESS] view03.c`를 출력하고 정상 종료하므로, 고정 5회 추출 루프 때문인지 CDC 추출 지연·누락인지 확인할 이슈다.

## Issue Triage

**이슈 수행 목적**: view03이 같은 엔진, 같은 TC에서 19개 CDC 이벤트를 일관되게 추출·검증하도록 만들고, 누락 원인이 TC의 5회 반복 제한인지 CDC 서버·클라이언트 추출 타이밍인지 판정한다.

**이슈 수행 이유**: 최근 14일 기준 1,848회 통과 중 4회 실패했고(실패율 0.2%), 최근 72시간에는 180회 통과 중 2회 실패했다. 실패는 PR 3개(8796, 8938, 8978)와 PR이 없는 develop 실행 1회(run 47853829467)에서 났으며, 같은 엔진·TC 커밋(PR 8938, PR 8978)에서 통과와 실패가 함께 관측되었다.

**영향**: 무관한 PR과 develop CI가 간헐적으로 실패해 재실행이 필요하다. CDC 클라이언트가 타임아웃 `300`으로 `cubrid_log_extract`를 호출해도 5회 루프가 조기 종료되어 뒤쪽 DDL/DML(UPDATE, DELETE, TRUNCATE)이 빠졌을 가능성이 크지만, 서버 측 CDC 로그 생성이 지연·누락되는 경우도 배제할 수 없어 확인이 필요하다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC가 확인하는 내용

`supplemental_log=1`로 서버를 띄운 뒤 `view03.sh`가 다음을 실행한다.

1. `stime=$(date +"%s")`, `sleep 1` 후 `csql -u dba view03db -i view03.sql`로 테이블·뷰 생성, 이름 변경, INSERT·UPDATE·DELETE·TRUNCATE 등 CDC 이벤트 19건(DDL 8건 + DML 11건)을 수행한다.
2. C 프로그램 `view03.c`가 `cubrid_log_set_extraction_timeout (300)`(300초)과 `cubrid_log_set_max_log_item (500)`을 설정해 연결한 뒤 `for (i = 0; i < 5; i++)` 루프에서 `cubrid_log_extract`를 최대 5회 호출해 `view03.log`로 기록한다.
3. `view03.log`의 `SUCCESS` 줄 수가 19개인지(`view03-1`), `FAIL`이 0개인지(`view03-2`), `view03.answer`와 일치하는지(`view03-3`)를 검사한다.

### 증상

보관된 실패 3건 모두 `view03-2 : OK`이고 `view03.c`는 `[SUCCESS] view03.c`로 정상 종료했으나, `view03.log`가 중간에서 끊겨 `view03-1`과 `view03-3`이 NOK가 되었다.

- run 47853829467 (develop `d98e2cb888`, 2026-12-07, PR #8925 머지 이후 커밋): `DML insert or update changed_column_data : 100`까지 13건만 출력되고 이후 UPDATE 1건(`200`), DELETE 2건, TRUNCATE 2건이 빠졌다.
- run 47481567937 (PR #8978, 2026-12-05) 및 run 47347651626 (PR #8938, 2026-12-04): `DDL STATEMENT : truncate TABLE re_t1`까지 18건만 출력되고 마지막 `DDL STATEMENT : TRUNCATE TABLE re_t2` 1건이 빠졌다.

```text
view03-1 : NOK
view03-2 : OK
view03-3 : NOK
diff view03.answer view03.log failed
	DML insert or update changed_column_data : 100 			DML insert or update changed_column_data : 100 
	DML SUCCESS 							DML SUCCESS 
	DML insert or update changed_column_data : 200 	      <
	DML SUCCESS 					      <
	...
	DDL STATEMENT : TRUNCATE TABLE re_t2 		      <
	DDL SUCCESS 					      <
[SUCCESS] view03.c						[SUCCESS] view03.c
```

`view03.c`는 `cubrid_log_extract` 반환값이 `CUBRID_LOG_SUCCESS`, `CUBRID_LOG_SUCCESS_WITH_NO_LOGITEM`, `CUBRID_LOG_EXTRACTION_TIMEOUT` 중 하나면 오류를 내지 않고 5회만 반복한 뒤 종료하므로, 5회 안에 나머지 항목이 도착하지 않으면 뒤쪽 항목이 빠진 채 `[SUCCESS] view03.c`를 출력한다. (참고로 루프 내부 87행 `cubrid_log_clear_log_item (log_item);`는 `log_item`이 `NULL`이 된 뒤 호출된다.)

### 발생 빈도 (2026-11-24 ~ 2026-12-08, develop 대상 CI)

- 14일 기준 실패 4회 / 통과 1,848회 (실패율 0.2%), PR 3개 + PR 없는 develop 실행 1회, 동일 엔진·TC 커밋 혼재 묶음 1건
- 72시간 기준 실패 2회 / 통과 180회 (실패율 1.1%)
- PR #8925(`[CBRD-28596]`, 2026-12-07T04:18Z 머지)가 반영된 이후 `develop` 커밋 `d98e2cb888`(2026-12-07T19:31Z)에서도 동일 증상이 재현되었다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/47853829467 (develop `d98e2cb888`, shard 31, 2026-12-07)
- https://github.com/CUBRID/cubrid/actions/runs/47481567937 (PR #8978, shard 33, 2026-12-05)
- https://github.com/CUBRID/cubrid/actions/runs/47347651626 (PR #8938, shard 43, 2026-12-04)
- https://github.com/CUBRID/cubrid/actions/runs/47266289955 (PR #8796, shard 15, 2026-12-04)

### ANALYSIS 확인 사항

- `view03.sql`이 이미 끝난 뒤 실행되는 `view03.c`가 왜 `cubrid_log_extract` 5회 호출 안에 19건을 다 받지 못하는가? (`CUBRID_LOG_SUCCESS_WITH_NO_LOGITEM` 또는 부분 배치 반환이 몇 번 일어나는지 확인)
- `view03.c`가 고정 5회 루프 대신 예상 이벤트 개수(19건)나 종료 조건을 기준으로 반복 추출하도록 고치면 안정화되는지, 또는 서버 CDC 로그 적재·추출 대기 자체에 지연/누락 요인이 있는지 확인한다.
- 루프 내 `cubrid_log_clear_log_item (log_item)` 호출 인자(`log_item_list` 대신 순회 끝의 `NULL`)도 함께 점검한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈)
- CBRD-28596: `[TC][flaky] cbrd_28307.sh` CDC 추출 누락 이슈 (`Resolved`, PR #8925로 수정되었으나 `view03`은 이후 `develop`에서도 재현됨)
- CBRD-23842 / CBRD-24078: 이 TC가 속한 CDC view DDL 기능 및 개정 이슈
- 중복 검색 결과: `view03` 기준 기존 추적 이슈 없음

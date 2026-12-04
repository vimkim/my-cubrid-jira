# [TC][flaky] bug_bts_8363.sh: broker 로그 재생 뒤 broker1_1.sql.log에서 auto_commit 기록을 찾지 못해 간헐적으로 NOK가 된다

`shell/_06_issues/_12_2h/bug_bts_8363/cases/bug_bts_8363.sh`

**한 줄 요약**: develop 기반 PR CI에서 `bug_bts_8363.sh`가 같은 엔진·TC 커밋으로 실패와 통과를 오간다. 이 TC는 broker SQL 로그를 재생한 뒤 `broker1_1.sql.log` 한 파일에서만 `auto_commit` 기록을 찾는데, 실패한 실행에서는 그 기록이 없었다. 이 이슈는 이 판정이 실행마다 같은 결과를 내게 하는 것을 다룬다.

## Issue Triage

**이슈 수행 목적**: 엔진 동작이 같으면 `bug_bts_8363.sh`가 실행마다 같은 판정을 내게 한다. 또는 엔진 쪽 원인이 있다면 그것을 확인한다.

**이슈 수행 이유**: 2026-11-20 ~ 2026-12-04 develop 대상 CI에서 2회 실패하고 약 1,570회 통과했다(실패율 약 0.13%). 2026-12-04 PR #8826의 실패는 같은 엔진 커밋 `c890b56189`와 같은 TC 커밋 `d044d0e58e`로 8분 뒤 다시 실행했을 때 통과했다. 두 실패 모두 같은 단계(`auto_commit` 기록 개수 0)에서 NOK가 됐고, server error 로그에 `Internal Error`는 없었다. PR #8826은 DDL 시각 기록을 바꾸는 변경이고 PR #7374는 HA 복제 옵션 변경으로, 둘 다 broker SQL 로그와 관계가 없다.

**영향**: 실패율은 낮지만, 실패하면 PR 작성자가 자기 변경과 무관한 `test_shell` 실패를 확인하고 재실행해야 한다. 현재 근거로는 TC 판정 방식의 문제로 보이며 제품 결함을 가리키는 근거는 없다. 다만 broker가 재생 연결을 어떤 CAS에 배정했는지, 그 CAS의 SQL 로그가 어디에 남았는지는 CI 결과에 보존되지 않아 확인하지 못했다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC 동작

1. `CCI_DEFAULT_AUTOCOMMIT=OFF`로 broker를 설정하고 DB, server, broker를 시작한다.
2. `Test_Hold_1.java`를 실행한다. `init()`과 `initError()`가 연결을 하나씩 열어 테이블 생성과 INSERT를 하고, 두 연결 모두 닫지 않는다. 그 뒤 스레드 하나가 세 번째 연결에서 `HOLD_CURSORS_OVER_COMMIT` 커서로 결과를 읽는다.
3. `broker_log_converter`로 `broker1_1.sql.log`를 `broker1.in`으로 바꾼다.
4. `rm -rf $CUBRID/log/broker/sql_log/*`로 SQL 로그를 모두 지운다. 이때 broker와 CAS 프로세스는 계속 실행 중이다.
5. `broker_log_runner ... -a -Q broker1.in`으로 로그를 재생한다.
6. `broker1_1.sql.log`와 `query_editor_1.sql.log`에서 `auto_commit` 줄 수를 세어, 둘 다 0이면 NOK로 판정한다.

### 증상

로그 재생은 정상으로 끝났지만(문장 3개 실행), `broker1_1.sql.log`에서 `auto_commit` 줄을 하나도 찾지 못해 NOK가 됐다.

```text
+ broker_log_runner -I localhost -P 13091 -d bug_bts_8363 -u dba -e error.log -o logrun.log -a -Q broker1.in
exec_time : 0.010
exec_time : 0.006
exec_time : 0.281
0.296680 0.000000 -
++ grep auto_commit /home/CUBRID/log/broker/sql_log/broker1_1.sql.log
++ wc -l
+ sum1=0
++ grep auto_commit /home/CUBRID/log/broker/sql_log/query_editor_1.sql.log
++ wc -l
+ sum2=0
+ '[' 0 -ne 0 -o 0 -ne 0 ']'
+ write_nok
bug_bts_8363-1 : NOK
++ grep 'Internal Error' /home/CUBRID/log/server/bug_bts_8363_20261204_1241.err /home/CUBRID/log/server/bug_bts_8363_latest.err
+ internal_err=0
```

2026-11-24 실패도 같은 단계에서 `sum1=0`, `sum2=0`으로 NOK가 됐다.

### 발생 빈도 (2026-11-20 ~ 2026-12-04, develop 대상 CI)

- 실패 2회, 통과 약 1,570회. 실패한 PR 2개(#8826, #7374), 서로 다른 엔진 커밋 2개.
- 같은 엔진·TC 커밋에서 실패와 통과가 함께 나온 묶음 1개: 엔진 `c890b56189`, TC `d044d0e58e`. run 47250794012는 실패, 8분 뒤 run 47264821256은 통과.
- PR #8826의 실패 run에서는 전체 스위트 중 이 TC만 실패했다. PR #7374의 실패 run에서는 다른 shard에서 다른 TC 20개도 실패했지만, shell shard는 서로 다른 컨테이너에서 실행되고 이 TC의 shard 17에서는 이 TC만 실패했다.
- TC 파일은 2016년에 들어온 뒤 바뀌지 않았다.

### 실패 예시

- <https://github.com/CUBRID/cubrid/actions/runs/47250794012> (PR #8826, shell shard 20, 2026-12-04)
- <https://github.com/CUBRID/cubrid/actions/runs/45361896291> (PR #7374, shell shard 17, 2026-11-24)

### ANALYSIS 확인 사항

- 재생 연결의 SQL 로그가 어느 파일에 남는가? CAS는 시작할 때 한 번 SQL 로그 파일을 열고(`src/broker/cas.c`의 `cas_log_open` 호출) 그 뒤로는 열어 둔 파일에 계속 기록한다. TC가 4단계에서 실행 중인 CAS의 로그 파일을 지우므로, 다음 기록이 새 `broker1_1.sql.log`에 남을지는 broker가 재생 연결을 어느 CAS에 배정하는지, 그 CAS가 그사이 다시 시작되어 로그 파일을 새로 열었는지에 따라 달라질 수 있다. `Test_Hold_1`이 닫지 않은 연결 2개가 JVM 종료 뒤 언제 정리되는지도 CAS 배정 순서에 영향을 줄 수 있다. 이 설명은 추론이며 CI에서 확인하지 못했다.
- 실패 시 `$CUBRID/log/broker/sql_log/` 아래 모든 CAS 로그 파일 목록과 내용을 남기면 위 가설을 바로 판별할 수 있다.
- 가설이 맞다면 TC가 특정 CAS 로그 파일 하나 대신 broker의 모든 SQL 로그를 검사하게 할지, 로그를 지우는 대신 broker를 다시 시작할지 결정한다. 후보일 뿐이며 결정은 ANALYSIS에서 한다.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC (상위 이슈)
- 중복 검색에서 이 TC나 같은 증상을 다룬 기존 이슈는 찾지 못했다.

# [TC][flaky] bug_bts_5452.sh: broker status 출력에 NUL 바이트가 섞이면 grep이 0건으로 세어 CAS 10개 확인이 NOK가 된다

`shell/_06_issues/_11_1h/bug_bts_5452/cases/bug_bts_5452.sh`

**한 줄 요약**: develop CI에서 `bug_bts_5452.sh`의 첫 판정이 가끔 NOK가 된다. CAS 10개가 모두 DB에 붙어 있는데도 `cubrid broker status -f` 출력 파일에 NUL 바이트가 섞이면 `grep`이 파일을 바이너리로 보고 DB 이름을 0건으로 센다. 이 이슈는 이 판정이 broker status 출력 내용만으로 일관되게 나오게 한다.

## Issue Triage

**이슈 수행 목적**: `bug_bts_5452.sh`가 broker status 출력에 포함되는 실행 중인 SQL 텍스트와 무관하게, DB에 붙은 CAS 개수를 정확히 세어 판정하게 한다.

**이슈 수행 이유**: 최근 14일 동안 develop 대상 CI에서 실패한 실행이 2건이다(2026-12-01 PR #8795, 2026-12-02 develop 실행). 같은 기간 통과는 1498회다. PR #8795의 엔진 커밋 `1ba2860400`은 같은 TC 커밋으로 실패한 뒤 다시 실행했을 때 통과했다. 실패한 두 실행 모두 판정 직후 출력한 broker status에는 `db_5452`에 붙은 CAS 10개가 그대로 보이지만, 판정에 쓴 개수는 0이었다.

**영향**: 실패 빈도는 낮지만, PR 작성자는 무관한 shell 실패를 재실행으로 확인해야 한다. TC가 확인하려는 동작(CAS 10개가 5분 동안 붙어 있음)은 실패한 실행에서도 정상이었으므로, 이 실패는 엔진 회귀를 뜻하지 않는다. 같은 방식으로 `cubrid broker status` 출력을 텍스트 도구로 처리하는 다른 TC나 운영 스크립트도 같은 영향을 받을 수 있지만, 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC 동작

TC는 broker를 띄우고 JDBC 스레드 10개로 `db_5452`에 접속해 300초 동안 질의를 실행한다. 그다음 `cubrid broker status -f > broker.log`로 상태를 저장하고, `cat broker.log | grep -v "grep" | grep "$db" | wc -l`이 10이면 OK로 판정한다.

### 증상

실패한 두 실행 모두 같은 형태다. 판정에 쓴 개수가 0인데, 바로 다음 줄에서 NOK 결과에 붙인 같은 `broker.log` 내용에는 `db_5452` 행이 10개 있다.

```text
+ sleep 300
+ cubrid broker status -f
++ cat broker.log
++ grep -v grep
++ grep db_5452
++ wc -l
+ cnt_broker=0
+ '[' 0 -eq 10 ']'
+ write_nok broker.log
```

```text
bug_bts_5452-1 : NOK
% broker1
  ID   PID   ...  STATUS      ...  DB       ...
   1 14916   ...  BUSY        ...  db_5452  ...
SQL: ?xecute insert into qa_tmp  select null, 2, (select q_name from qa_tmp where q_id=1) as q_name, sys_timestamp, 0 from db_root
   2 14917   ...  CLOSE_WAIT  ...  db_5452  ...
   ...
  10 15005   ...  CLOSE_WAIT  ...  db_5452  ...
bug_bts_5452-2 : OK
```

두 실패 모두 BUSY 상태 CAS의 `SQL:` 줄 첫 글자가 `?`로 보인다(`?xecute`). 원래는 `execute`다. 통과한 실행의 출력은 결과 파일에 남지 않아 비교하지 못했다.

### 원인 추정 (추론)

- CAS는 요청 하나를 끝낼 때 공유 메모리의 SQL 표시 문자열 첫 바이트를 `'\0'`로 지우고(`src/broker/cas.c`의 `as_info->log_msg[0] = '\0'`), 다음 요청에서 함수 이름(`execute` 등)을 덮어쓴다.
- `broker_monitor`는 이 문자열을 복사하지 않고 공유 메모리에서 바로 `printf("SQL: %s", ...)`로 출력한다(`src/broker/broker_monitor.c`의 `str_out`). 출력 함수가 문자열 길이를 잰 뒤 바이트를 옮기는 사이에 CAS가 첫 바이트를 지우면, 출력에 NUL 바이트가 섞일 수 있다.
- GNU grep은 입력에 NUL 바이트가 있으면 바이너리로 보고, 일치하는 줄 대신 "Binary file ... matches"만 알린다(grep 3.5 이상은 이 알림을 표준 오류로 보낸다). 그러면 다음 `grep db_5452`가 받는 줄이 없어 개수가 0이 된다.
- CI 결과 XML에서 `?`로 보이는 바이트는 XML에 쓸 수 없는 NUL 바이트를 바꿔 쓴 것으로 보인다. 원본 `broker.log`는 남아 있지 않아 바이트 값을 직접 확인하지 못했다.

이 경합 코드는 오래전부터 있었다(관련 행의 최근 변경은 2025-12). 최근 엔진 변경이 원인이라는 근거는 없다.

### 발생 빈도 (2026-11-19 ~ 2026-12-03, develop 대상 CI)

- 실패한 실행 2건(한 실행이 두 번 집계되어 실패 기록은 3건), 통과 1498회.
- 엔진 `1ba2860400`, TC 커밋 `a3ea79438a`에서 실패한 뒤 같은 커밋 조합으로 다시 실행했을 때 통과했다.
- 두 실행 모두 이 TC가 있는 shard에서 실패한 TC는 이 TC 하나다. 같은 실행의 다른 shard에서 실패한 TC(`cbrd_28271.sh`, `cbrd_27139.sh`, `bug_xdbms_sus1468.sh`)는 서로 다른 컨테이너에서 실행되므로 이 실패와 무관하다.
- 2026-10-22의 실패 1회(PR #7837, CAS 통합 PoC 브랜치)는 broker status 출력 형식 자체가 달라 이 이슈와 원인이 다르다.

### 실패 예시

- <https://github.com/CUBRID/cubrid/actions/runs/46915272743> (develop 실행, 엔진 `c524092d8a`, shell shard 42, 2026-12-02)
- <https://github.com/CUBRID/cubrid/actions/runs/46582332906> (PR #8795, shell shard 43, 2026-12-01)

### ANALYSIS 확인 사항

- 실패 시 `broker.log`에 실제로 NUL 바이트가 있는지(`od -c broker.log` 등으로 보존해 확인).
- TC를 고칠지(`grep -a`로 텍스트로 처리하거나, 출력에서 NUL을 지운 뒤 세기), `broker_monitor`가 공유 메모리의 SQL 문자열을 지역 버퍼에 복사한 뒤 출력하도록 고칠지. 후자는 `cubrid broker status` 출력을 파싱하는 다른 도구에도 영향을 준다. 후보일 뿐이며 결정은 ANALYSIS에서 한다.
- 같은 방식으로 broker status 출력을 `grep`으로 세는 다른 shell TC가 있는지.

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC(상위 이슈).

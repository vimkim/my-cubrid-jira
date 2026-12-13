# [HA] css_check_ha_log_applier_working 조건식이 항상 참이라 applier 상태로 STANDBY 전이를 판단하지 못한다

**한 줄 요약**: 엔진 구조 감사(develop `dd84074ab8`) 중 발견한 결함으로, log applier가 모두 동작 중인지 확인하는 함수의 `||` 조건이 항상 참이어서 host가 하나 이상이면 함수가 항상 false를 반환하는 문제를 다룬다.

## Issue Triage

**이슈 수행 목적**: HA 서버가 log applier 상태를 근거로 STANDBY로 전이하는 경로가 의도대로 동작하게 하거나, 그 경로가 필요 없다면 의도를 명확히 정리한다.

**이슈 수행 이유**: `css_check_ha_log_applier_working`의 반복문 조건 `state != WORKING || state != DONE`은 어떤 값이든 참이다. 그래서 첫 항목에서 곧바로 빠져나오고, host가 하나 이상이면 함수는 항상 false를 반환한다. 이 함수를 근거로 STANDBY로 전이하는 두 호출부가 실제로는 실행되지 않는다.

**영향**: HA 서버가 시작되어 STANDBY가 될 때나 applier가 상태를 알릴 때, "applier가 모두 동작 중이면 STANDBY로 전이"하는 경로가 동작하지 않는다. 서버는 다른 경로(접속 해제된 클라이언트 수 확인 등)로 전이하는 것으로 보이며, 실제 증상(전이 지연, TO_BE_STANDBY에 머무는 시간)은 확인되지 않았다. 정적 코드 확인 결과이며 재현은 하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

[server_support.c:1630-1650](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/connection/server_support.c#L1630-L1650):

```c
  for (i = 0; i < ha_Server_num_of_hosts; i++)
    {
      if (ha_Log_applier_state[i].state != HA_LOG_APPLIER_STATE_WORKING
	  || ha_Log_applier_state[i].state != HA_LOG_APPLIER_STATE_DONE)
	{
	  break;
	}
    }
  if (i == ha_Server_num_of_hosts
      && (ha_Server_state == HA_SERVER_STATE_TO_BE_STANDBY || ha_Server_state == HA_SERVER_STATE_STANDBY))
    {
      return true;
    }
```

상태값은 WORKING이 아니거나 DONE이 아니므로 `if`가 항상 참이 되어 `i = 0`에서 `break`한다. 따라서 `ha_Server_num_of_hosts >= 1`이면 `i == ha_Server_num_of_hosts`가 거짓이고 함수는 false를 반환한다. 함수 주석은 "check all log appliers are working"이다([server_support.c:1627](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/connection/server_support.c#L1627)).

호출부:

- `css_change_ha_server_state`: IDLE에서 STANDBY로 바뀔 때 "applier가 복구를 마쳤으면 바로 STANDBY로" 전이한다([server_support.c:1738-1748](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/connection/server_support.c#L1738-L1748)). 상태 전이표에서 IDLE→STANDBY 요청은 TO_BE_STANDBY 항목이 먼저 있다([server_support.c:1470-1475](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/connection/server_support.c#L1470-L1475)).
- `css_notify_ha_log_applier_state`: applier가 상태를 알린 뒤 STANDBY로 전이하고 `logtb_disable_update`를 호출한다([server_support.c:1910-1919](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/connection/server_support.c#L1910-L1919)).

TO_BE_STANDBY→STANDBY는 클라이언트 접속 해제 경로에서도 일어난다([server_support.c:1572-1588](https://github.com/CUBRID/cubrid/blob/dd84074ab80659cbc9300d01b36803c032a7a06c/src/connection/server_support.c#L1572-L1588)).

### 영향 범위

- 같은 코드가 `release/10.2`부터 `release/11.4`까지의 브랜치에 있다(소스 비교만 했고 실행 검증은 없다).
- 이력은 2009년 8.2.0 병합 커밋 `f14525914c`까지 거슬러 올라간다.

### Expected Result

모든 applier가 WORKING 또는 DONE이고 서버가 TO_BE_STANDBY 또는 STANDBY이면 함수가 true를 반환하여 STANDBY 전이가 진행된다. 또는 이 경로가 필요 없다는 결정이 내려지면 죽은 코드를 정리한다.

### Actual Result (정적 분석)

host가 하나 이상이면 함수는 항상 false이며, 위 두 호출부의 STANDBY 전이는 실행되지 않는다.

### ANALYSIS 확인 사항

- 의도한 의미가 "모든 applier가 WORKING 또는 DONE"인가. 그렇다면 `&&`로 고치는 것이 맞는가.
- 고치면 STANDBY 전이 시점이 앞당겨진다. 기존 HA 테스트와 운영 절차(TO_BE_STANDBY 중 연결 거부, `logtb_disable_update` 시점)에 영향이 있는가.
- 현재 HA 환경에서 IDLE→TO_BE_STANDBY 이후 STANDBY 도달까지의 실제 경로와 소요 시간은 어떠한가.

## 관련 이슈

- 중복 조회(2026-12-13, CBRD 공개 색인, 후보 20건씩 두 번)에서 같은 결함을 다룬 이슈는 찾지 못했다. 상위 후보는 대부분 standby 승격(TO_BE_ACTIVE, applylogdb 적용 대기) 문제로, STANDBY 전이 판단 함수와는 다르다.

### 분류 제안

- JIRA 유형: Correct Error (Reliability / HA 상태 전이)
- Component: HA
- Affects Version/s: `10.2`와 Affects Later Versions 체크를 제안한다. 근거는 유지보수 브랜치의 동일 소스이며 실행 검증은 없다.

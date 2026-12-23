# [TC][flaky] bug_bts_12073.sh: 첫 INSERT를 처리한 CAS의 SQL 로그에 CONNECTION WAIT TIMEOUT 줄이 없어 간헐 실패한다

`shell/_08_shard/_50_cubridsus/bug_bts_12073/cases/bug_bts_12073.sh`

**한 줄 요약**: shard broker의 `SHARD_PROXY_CONN_WAIT_TIMEOUT`을 확인하는 TC가 2026-12-22부터 간헐적으로 실패한다. 첫 INSERT를 처리한 CAS의 SQL 로그에 있어야 할 `CONNECTION WAIT TIMEOUT` 줄이 없다. 원인은 확인되지 않았으며, TC와 엔진 중 어느 쪽 문제인지 가리는 이슈다.

## Issue Triage

**이슈 수행 목적**: `bug_bts_12073.sh`가 같은 엔진에서 일관된 결과를 내게 한다. 이를 위해 CAS가 제한 시간이 지나도 연결을 끊지 않은 것인지, 끊었지만 로그가 남지 않은 것인지, TC의 대기 시간이 모자란 것인지 밝힌다.

**이슈 수행 이유**: 2026-12-22 16:09(UTC)에 `develop` 실행에서 처음 실패한 뒤 2026-12-23 11:39(UTC)까지 CI 실행 7개에서 실패했다. `develop` 실행이 1개, 서로 다른 PR의 실행이 6개다. 같은 기간에 완료 시각이 확인된 실행 113개는 통과했다. 그 전에는 2026-10-14부터 완료 시각이 확인된 3,371개가 모두 통과했다. 이 실패를 추적하는 이슈는 찾지 못했다.

**영향**: PR 작성자와 리뷰어가 `test_shell` 실패가 자기 변경 때문인지 매번 확인해야 한다. 엔진 문제라면 shard broker가 제한 시간이 지난 DB 연결을 제때 끊지 못하는 것일 수 있지만, 확인된 사실은 아니다. 확인한 로그에는 crash나 질의 실패의 흔적이 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

[AI 작성] 이 본문은 AI가 CI 실패 로그, TC, 엔진 코드를 읽고 작성했다. 로컬에서 재현하지 않았고, **원인은 확인되지 않았다.**

### TC가 확인하는 내용

1. shard broker의 `SHARD_PROXY_CONN_WAIT_TIMEOUT`을 10초로 설정한다.
2. JDBC로 첫 INSERT를 실행하고 commit한 뒤 11초를 기다린다. 이어서 두 번째 INSERT를 실행하고 commit한다.
3. broker와 서버를 멈춘 뒤, SQL 로그에서 `INT 0`(첫 INSERT의 바인드 값)이 있는 파일을 찾는다.
4. 그 파일에 `CONNECTION WAIT TIMEOUT`이 있는 줄이 정확히 하나면 OK, 아니면 NOK다.

이 TC의 파일은 2023-04-07 이후 바뀌지 않았다.

### 증상

실패한 실행 7개의 로그를 모두 읽었다. 7개 모두 첫 INSERT를 처리한 CAS의 로그 파일은 찾았지만, 그 안에 해당 줄이 0개였다.

```text
++ grep -rw 'INT 0' /home/CUBRID/log/broker/sql_log/
+ caslogfile=/home/CUBRID/log/broker/sql_log/shard1_1_0_5.sql.log
++ grep -rwc 'CONNECTION WAIT TIMEOUT' /home/CUBRID/log/broker/sql_log/shard1_1_0_5.sql.log
+ '[' 0 -eq 1 ']'
bug_bts_12073-1 : NOK
```

Java 프로그램이 출력한 예외는 없고, 서버 오류 로그에서 `Internal Error`도 발견되지 않았다.

### 실패한 실행

모두 64bit optdebug 빌드다.

| 완료 시각(UTC) | 대상 | 엔진 커밋 | CI 실행 |
|---|---|---|---|
| 2026-12-22 16:09 | `develop` | `f3a59a05bd` | [51095211871](https://github.com/CUBRID/cubrid/actions/runs/51095211871) |
| 2026-12-23 06:37 | PR #9305 | `44d6d3d2d5` | [51259629693](https://github.com/CUBRID/cubrid/actions/runs/51259629693) |
| 2026-12-23 08:01 | PR #9418 | `570cc289d9` | [51269080404](https://github.com/CUBRID/cubrid/actions/runs/51269080404) |
| 2026-12-23 08:53 | PR #8688 | `2a7711ef89` | [51275974249](https://github.com/CUBRID/cubrid/actions/runs/51275974249) |
| 2026-12-23 09:10 | PR #9341 | `c2ad239ca8` | [51279764632](https://github.com/CUBRID/cubrid/actions/runs/51279764632) |
| 2026-12-23 09:42 | PR #9443 | `70d2020665` | [51283000793](https://github.com/CUBRID/cubrid/actions/runs/51283000793) |
| 2026-12-23 11:39 | PR #9447 | `c235930e39` | [51300491507](https://github.com/CUBRID/cubrid/actions/runs/51300491507) |

같은 엔진 커밋이 다른 실행에서는 통과한 사례가 2건 있다.

- `44d6d3d2d5`: 51259629693에서 실패, [51272130287](https://github.com/CUBRID/cubrid/actions/runs/51272130287)에서 통과
- `70d2020665`: 51283000793에서 실패, [51302854589](https://github.com/CUBRID/cubrid/actions/runs/51302854589)에서 통과

### 코드에서 확인한 것

develop `5d86d4e3a3`의 소스를 읽은 내용이며 실행해서 확인하지 않았다.

- 트랜잭션 밖에서 요청을 기다리는 CAS는 1초 단위로 대기를 반복하며 남은 시간을 줄인다([cas.c:1609](https://github.com/CUBRID/cubrid/blob/5d86d4e3a3b9eae79ed458eca6377064eff3c9bb/src/broker/cas.c#L1609-L1661)). 10초를 다 쓰면 대기를 끝내고, 이때 `CONNECTION WAIT TIMEOUT`을 SQL 로그에 쓴다([cas.c:1093](https://github.com/CUBRID/cubrid/blob/5d86d4e3a3b9eae79ed458eca6377064eff3c9bb/src/broker/cas.c#L1072-L1100)).
- TC는 11초를 기다리므로 여유가 1초 정도다. CI 장비가 느려 CAS의 대기가 1초 넘게 늦어지면 이 줄이 제때 남지 않을 수 있다. 다만 이것은 가설이며, 실패가 2026-12-22에 시작된 이유를 설명하지 못한다.

### 확인되지 않은 것

- **CAS의 동작**: CI가 보관한 결과에는 CAS SQL 로그와 proxy 로그의 내용이 없다. 그래서 CAS가 대기를 끝내지 않았는지, 끝냈지만 줄을 남기지 않았는지 구별할 수 없다.
- **시작 원인**: 2026-12-22 무렵 엔진, TC 환경, CI 장비 중 무엇이 바뀌어 실패가 시작됐는지 모른다. 그 직전에 이 경로나 shard proxy를 바꾼 변경으로 CBRD-28973, CBRD-29125, CBRD-28835가 있지만, 이 실패와 관련 있다는 증거는 없다.
- **TC 버전**: 위 통과·실패 사례에서 실행에 쓴 TC 저장소의 커밋은 기록에서 확인하지 못했다.

### ANALYSIS에서 확인할 것

- NOK일 때 해당 CAS의 SQL 로그와 proxy 로그를 출력하게 해, 두 INSERT의 시각과 CAS가 대기를 끝낸 시각을 비교한다.
- 2026-12-22 전후의 엔진으로 이 TC를 반복 실행해 실패율이 달라지는지 본다.

### 관련 이슈

- [CBRD-28582](https://jira.cubrid.org/browse/CBRD-28582): 2026년 12월 develop CI의 flaky TC를 모아 추적하는 이슈다.
- [CBRD-28646](https://jira.cubrid.org/browse/CBRD-28646): `bug_bts_8363.sh`에서도 CAS SQL 로그에 기대한 줄이 없지만, 다른 TC이고 11월부터 있던 실패다.

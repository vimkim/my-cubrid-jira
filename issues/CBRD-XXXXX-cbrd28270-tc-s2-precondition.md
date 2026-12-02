# [TC] shell 테스트케이스 cbrd_28270의 S2가 CBRD-28270 merge 이후 develop 기반 CI에서 전제조건(고르지 않은 초기 배치)을 만들지 못해 실패한다

**한 줄 요약**: CBRD-28270(연결 배치와 재분배 변경, PR #8740)이 develop에 merge된 뒤, 함께 추가된 shell 테스트케이스 `cbrd_28270.sh`의 S2가 develop 기반 PR CI에서 매번 "busy 세션이 고르지 않게 붙은 라운드를 5라운드 동안 한 번도 만들지 못함"으로 실패한다. 테스트케이스 전제조건 문제인지 develop 동작 변화인지 가리고, CI에서 S2가 재분배를 실제로 검사하게 해야 한다.

## Issue Triage

**이슈 수행 목적**: `cbrd_28270.sh`의 S2가 develop 기반 CI에서 재분배 검사를 실제로 수행하고, 엔진이 맞으면 통과해야 한다. 그래서 develop 기반 PR의 `test_shell` 결과가 PR 자체의 변경을 반영해야 한다.

**이슈 수행 이유**: S2는 busy 세션 40개와 idle 세션 160개를 동시에 연결한 뒤, busy 세션이 connection worker 4개에 고르지 않게 붙은 라운드를 찾아야 재분배를 검사한다. 이미 고르게 붙은 라운드면 서버를 다시 시작하고 최대 5라운드까지 시도한다. #8740 merge(develop `fc874e82ad`, 2026-12-02 21:12 KST) 이후 develop 기반 PR 11개의 CI에서 S2가 모두 NOK였고, 매 라운드가 정확히 `(10 10 10 10)`이었다. 같은 테스트케이스는 merge 전 PR #8740 자체의 CI에서는 통과했다. 연결 배치 코드(`src/connection/`)는 PR #8740의 마지막 head와 merge된 develop에서 같으므로, 차이를 만든 원인은 아직 모른다.

**영향**: develop 기반 PR의 `test_shell` 작업이 PR 변경과 무관하게 실패한다. merge 이후 통과 기록이 없으므로 재실행으로 해소된다는 근거도 없다. 개발자와 리뷰어는 PR마다 이 실패가 무관하다는 것을 직접 확인해야 한다. 또한 S2가 검사하려는 재분배 동작(CBRD-28270의 핵심 변경)은 지금 CI에서 검증되지 않는다. NOK는 재분배가 틀렸다는 뜻이 아니라 검사 전제조건을 만들지 못했다는 뜻이며, 재분배 자체의 결함 여부는 확인되지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 발생 상황

- 테스트케이스: `shell/_40_guava/cbrd_28270/cases/cbrd_28270.sh` (cubrid-testcases-private-ex, `0c6a7c045`에서 추가, PR #5150). 관측한 CI 실행의 테스트케이스 리비전은 `4ea3f8e814`다. 통과·실패한 실행 모두 테스트케이스 파일 내용이 같다(blob `ac385c03`).
- 대표 CI 실행: CUBRID/cubrid PR #8838, GitHub Actions run [46888788379](https://github.com/CUBRID/cubrid/actions/runs/46888788379) attempt 1, `test_shell` shard 15, 엔진 `b486a531436ff6e6edcd4ff77561d288d10ad1e4`(develop `fc874e82ad` 기반), CI debug 빌드(`optdebug`). PR #8838의 변경 파일은 `src/storage/heap_file.c`, `src/transaction/locator_sr.c`, `unit_tests/oos/test_oos_server.cpp`뿐이다.
- CI 이력(모두 GitHub Actions `test_shell`, debug 빌드):

| 구분 | 엔진 | CI run | 결과 |
| --- | --- | --- | --- |
| PR #8740 merge 전 head | `0b115fb196`, `2e7a04572e`, `b5f1651176` | 45750857554, 46396889650, 46579405633 | 모두 PASS |
| #8740 merge 이후 develop 기반 PR #8895, #8868, #8754, #8838, #8896, #8848, #8837, #8845, #8863, #8844, #8878 | PR별 head | 46882227666, 46883533814, 46886614642, 46888788379, 46891636351, 46894093266, 46894622520, 46894480396, 46897064301, 46897840945, 46898443127 | 모두 FAIL (S2 NOK) |

- merge 이후 develop 자체의 CI run [46915165735](https://github.com/CUBRID/cubrid/actions/runs/46915165735)는 이 이슈 작성 시점(2026-12-03)에 `test_shell` 샤드가 아직 대기 중이었다.

### 테스트케이스 동작 (테스트케이스 설명 요약)

- 설정: `max_connection_worker=4`, `max_clients=250`. busy 세션은 `127.0.0.2`로 TCP 연결해 `SELECT 1;`을 계속 실행하고, idle 세션은 unix socket으로 연결해 아무것도 하지 않는다. 테스트케이스는 `/proc/<server pid>/fdinfo`의 epoll 정보와 `/proc/net/tcp`로 worker별 busy 세션 수를 센다.
- S1: 서버 시작 5초 뒤 busy 세션 41개를 연결하고, 고르게 붙은 배치(예: `11 10 10 10`)가 60초 동안 바뀌지 않는지 본다.
- S2: idle 160개와 busy 40개(다섯 번째마다 busy)를 동시에 연결한다. 모든 세션이 붙었을 때 busy 세션이 고르지 않으면(최대와 최소의 차이가 2 이상, 예: `12 9 7 12`) 180초 안에 재분배로 고르게 되는지, 이어 120초 안에 worker별 연결 수 차이가 3 이하가 되는지 검사한다. 고르지 않은 라운드가 없으면 서버를 다시 시작해 최대 5라운드 시도하고, 끝내 없으면 각 라운드의 수를 적은 NOK를 쓴다.

### Actual Result

S1(판정 1~9)은 모두 OK이고, S2(판정 10)만 NOK다(판정 10은 읽기 쉽게 줄을 나눴다).

```
cbrd_28270-5 : OK  s1: the 41 busy sessions attach even
cbrd_28270-6 : OK  s1: every 10 s for 60 s each worker holds the same count (11 10 10 10)
...
cbrd_28270-10 : NOK S2: in none of 5 rounds did the busy sessions attach uneven:
  (10 10 10 10) (10 10 10 10) (10 10 10 10) (10 10 10 10) (10 10 10 10)
```

### Expected Result

S2의 5라운드 중 적어도 한 번은 busy 세션이 고르지 않게 붙고, 그 라운드에서 재분배 검사(busy 세션이 고르게 되는지, 연결 수 차이가 3 이하가 되는지)가 실행되어 OK가 된다. 또는 S2가 고르지 않은 초기 배치를 다른 방법으로 확실히 만든다.

### 원인 후보 (추론, 미검증)

- 연결 배치·재분배 코드는 같다: `src/connection/` 디렉터리 트리가 PR #8740의 마지막 head `b5f1651176`과 merge 결과 `fc874e82ad`에서 같다(`b04e95f1`). 테스트케이스 파일도 같다. 그러므로 통과에서 실패로 바뀐 원인은 배치 코드 자체가 아니라, `b5f1651176` 이후 develop에 들어온 다른 변경(예: 클라이언트 연결이나 csql 시작 시간에 영향을 주는 변경)이나 CI 실행 환경의 차이일 수 있다.
- 매 라운드가 정확히 `(10 10 10 10)`인 것은 우연보다 결정적인 배치에 가깝다. 새 배치 규칙은 새 연결의 부하를 1로 계산하고 부하, 그다음 연결 수가 가장 작은 worker를 고른다. 세션이 거의 연결 순서대로 도착해 worker에 차례로 돌아가며 붙으면, 다섯 번째마다 busy인 200개 세션 중 busy 세션은 4개 worker에 정확히 10개씩 나뉜다(5와 4가 서로소이기 때문). 따라서 "동시 연결이 섞인 순서로 도착한다"는 S2의 전제가 지금 CI에서는 성립하지 않는 것으로 보인다.
- 그렇다면 결함은 엔진이 아니라 S2 전제조건(고르지 않은 초기 배치를 도착 순서의 우연에 맡기는 설계)에 있을 가능성이 크다. 다만 develop 동작이 바뀌어 재분배 관련 결함이 숨어 있을 가능성은 배제하지 못했다. 이 이슈는 그 판단이 끝날 때까지 CBRD에 둔다.

### ANALYSIS에서 확인할 것

- develop CI run 46915165735(PR 변경 없는 develop `fc874e82ad` 계열)에서 S2가 실패하는지.
- `b5f1651176`과 `fc874e82ad` 사이 develop 변경 중 세션 연결 순서나 시점에 영향을 주는 것이 있는지. 또는 같은 엔진을 로컬에서 실행했을 때 S2 라운드별 busy 분포가 어떤지.
- S2가 고르지 않은 초기 배치를 우연에 기대지 않고 만들 방법이 있는지. 예를 들면 CBRD-28323이 제안한 테스트용 coordinator controller를 쓰는 방법이 있다. 후보일 뿐이며 결정은 ANALYSIS에서 한다.
- 수정 전까지 CI에서 S2를 어떻게 다룰지(제외 또는 유지).

### 관련 이슈

- CBRD-28270 (Resolved): 이 테스트케이스가 검증하는 연결 배치·재분배 변경. 이번 실패가 그 변경의 결함이라는 근거는 아직 없다.
- CBRD-28323 (Confirmed): 배치·이동 결정 로깅과 테스트용 coordinator controller. S2가 초기 배치를 직접 만들 수단이 될 수 있다.
- CBRD-28288 (Resolved): 서버 시작 직후 첫 연결의 worker 배정. 테스트케이스 설명에서 별도 테스트케이스로 다룬다고 밝힌 관련 동작이다.

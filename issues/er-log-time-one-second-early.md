# [Log] er_log()가 초 경계에서 로그 시각을 약 1초 이르게 기록한다 (cbrd_24751.sh 간헐 실패의 추정 원인)

**한 줄 요약**: 오류 로그 함수가 초와 밀리초를 서로 다른 호출로 읽어 초가 바뀌는 순간의 로그 시각을 약 1초 이르게 기록하며, 로그 시각으로 줄을 거르는 shell TC `cbrd_24751.sh`가 이 때문에 간헐적으로 실패하는 것으로 추정한다.

## Issue Triage

**이슈 수행 목적**: 오류 로그의 `Time` 값이 초 경계에서도 실제 기록 시각과 맞고, 한 프로세스의 로그에서 시각이 뒤로 가지 않게 한다. `cbrd_24751.sh`의 간헐 실패가 이 문제 때문인지도 확인한다.

**이슈 수행 이유**: develop과 로그 코드가 같은 엔진으로 오류 로그를 연속해서 남기면 거의 매초 `16:11:20.999` 다음 줄이 `16:11:20.000`으로 찍힌다. debug와 release 빌드에서 모두 재현했다. CI에서는 `cbrd_24751.sh`가 heartbeat reload 결과 줄을 로그에서 찾지 못해 실패한 run이 5개 있다.

**영향**: 오류 로그를 시각으로 정렬하거나 거르는 사용자와 도구가 초 경계에 기록된 줄의 순서를 잘못 보거나 줄을 놓칠 수 있다. 로컬에서 잰 어긋나는 구간은 초가 바뀐 직후 약 1~2ms이고, 데이터에는 영향이 없다. CI에서는 이 TC가 드물게 실패해 PR 작성자가 무관한 실패를 확인해야 한다. TC 실패와의 연결은 추정이다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 후보는 `gettimeofday ()`를 한 번만 불러 초와 밀리초를 모두 그 값에서 얻는 것이다.

---

## Description

(AI 작성) 이 본문은 AI가 엔진 코드, 로컬 실행 결과, CI 실패 로그를 읽고 작성했다. 확인한 사실과 추정을 나누어 적었다.

### 확인한 사실: 로그 시각이 약 1초 이르게 기록된다

[`er_log ()`](https://github.com/CUBRID/cubrid/blob/683b9d6af7983b1ed502048872ed40e1436e825f/src/base/error_manager.c#L1819-L1837)는 초를 `time ()`으로 읽고, 그 뒤 밀리초를 `gettimeofday ()`로 따로 읽어 이어 붙인다.

```c
er_time = time (NULL);
er_tm_p = localtime_r (&er_time, &er_tm);
...
gettimeofday (&tv, NULL);
...
snprintf (time_array + len, remaining, ".%03ld", tv.tv_usec / 1000);
```

두 호출이 서로 다른 초를 돌려주면 앞 초와 새 밀리초가 합쳐진다. 예를 들어 `21.000`에 기록한 줄이 `20.000`으로 찍힌다. 이 불일치는 두 호출 사이에 초가 바뀔 때뿐 아니라 초가 바뀐 직후에도 생긴다. 리눅스에서 `time ()`은 커널 타이머 틱마다 갱신되는 시각을 돌려주므로 `gettimeofday ()`보다 조금 늦게 다음 초로 넘어간다. 두 호출만 20초 동안 반복한 별도 프로그램에서는 20번의 초 경계에서 모두 불일치가 나왔고, 가장 긴 구간은 경계 뒤 1.6ms였다(`CONFIG_HZ=1000`).

실제 엔진에서도 재현했다. `csql` 한 프로세스가 오류를 연속으로 기록하게 하고 `csql.err`에서 `Time`이 앞줄보다 작아지는 곳을 셌다.

| 빌드 | 기록한 `Time` 줄 | 기록이 걸친 초 | 시각이 뒤로 간 곳 | 뒤로 간 크기 |
|---|---|---|---|---|
| debug | 99,483 | 20 | 18 | 모두 0.999초 |
| release | 204,265 | 18 | 17 | 모두 0.999초 |

코드를 읽어 보면 다음 함수도 초와 밀리초를 같은 방식으로 따로 읽는다. 이 함수들은 실행해 확인하지 않았다.

- `src/base/error_manager.c`의 `_er_log_debug_internal ()`
- `src/base/trace_event_log.c`의 `trace_event_log_start ()`
- `src/api/cubrid_log.c`의 `cubrid_log_tracelog ()`

`release/10.2`, `release/11.0`, `release/11.2`, `release/11.3`, `release/11.4` 브랜치의 `er_log ()`에도 같은 코드가 있다. 이 버전들도 코드만 확인했고 실행하지 않았다.

### 확인한 사실: cbrd_24751.sh의 실패 양상

TC는 `shell/_06_issues/_23_1h/cbrd_24751/cases/cbrd_24751.sh`(private-ex)이다. `cubrid heartbeat reload` 직전 시각을 밀리초까지 저장하고, master 로그에서 `Time`이 그 시각 이상인 줄만 골라 `reload. Success` 또는 `reload. Failure`를 찾는다.

아래 5개 run에서는 reload의 종료 코드가 기대한 값이었다. 그러나 TC가 골라낸 로그를 요약한 실패 메시지에 reload 결과 줄이 없다. 47273077822와 49480577125에서는 reload가 실패한 이유를 적는 줄도 없다.

| CI run | 실패한 검사 | reload 종료 코드 | 저장한 기준 시각 |
|---|---|---|---|
| [47273077822](https://github.com/CUBRID/cubrid/actions/runs/47273077822) (PR #8836) | 3 | 1 | `17:26:56.981` |
| [49104688213](https://github.com/CUBRID/cubrid/actions/runs/49104688213) (PR #9138) | 3 | 1 | `20:58:23.978` |
| [49480577125](https://github.com/CUBRID/cubrid/actions/runs/49480577125) (PR #9209) | 1 | 1 | `18:15:11.980` |
| [49831964694](https://github.com/CUBRID/cubrid/actions/runs/49831964694) (develop) | 5 | 0 | `01:00:53.982` |
| [51258864433](https://github.com/CUBRID/cubrid/actions/runs/51258864433) (PR #9437) | 5 | 0 | `15:22:05.965` |

실패한 5회의 기준 시각은 모두 `.965`~`.982`초에 몰려 있다. 같은 run에서 통과한 나머지 reload 15회의 기준 시각에는 이 구간이 없다. 전부 통과한 run의 기준 시각은 확인하지 않았다.

### 추정: 이 시각 오류가 TC 실패의 원인이다

기준 시각이 초 경계의 약 20~35ms 앞이면, reload 결과 줄이 다음 초가 막 시작된 순간에 기록될 수 있다. 이때 `15:22:06.000`이어야 할 줄이 `15:22:05.000`으로 찍히면 기준 시각 `15:22:05.965`보다 앞서므로 TC가 그 줄을 버린다. 실패한 기준 시각이 좁은 구간에 몰린 것과 reload 자체는 정상으로 끝난 것이 이 설명과 맞는다.

그러나 직접 증거는 없다. CI가 실패 당시의 master 로그를 보관하지 않아, reload 결과 줄이 실제로 이른 시각으로 찍혔는지 확인하지 못했다. 이 TC의 실패를 로컬에서 재현하지도 않았다.

### ANALYSIS 확인 사항

- 실패할 때 거르지 않은 master 로그 전체를 남겨, reload 결과 줄이 있는지와 그 시각을 확인한다.
- 초와 밀리초를 한 번에 읽도록 고친 엔진에서 이 TC를 기준 시각이 초 경계 직전이 되게 반복 실행해, 실패가 사라지는지 비교한다.
- reload 결과 줄이 아예 기록되지 않았다면 이 추정은 틀린 것이므로, `cub_master`의 로그 기록 경로를 따로 조사한다.
- 같은 방식을 쓰는 나머지 세 함수를 함께 고칠지 정한다.

### 관련 이슈

- [CBRD-28868](https://jira.cubrid.org/browse/CBRD-28868), [CBRD-26233](https://jira.cubrid.org/browse/CBRD-26233): 같은 시각 문자열 코드의 `snprintf` 크기 오류를 고쳤다. 초와 밀리초를 따로 읽는 문제는 다루지 않는다.
- [CBRD-24751](https://jira.cubrid.org/browse/CBRD-24751): 이 TC가 검증하는 원래 이슈다.

## Test Build

- CUBRID 11.5.0.3691-111f532 debug, release (PR #9437 빌드이며 `error_manager.c`는 develop `683b9d6af7`과 같다)
- 위 CI run은 optdebug 빌드다.

## Repro

로그 시각 문제의 재현 절차다. TC 실패의 재현 절차는 아니다. 빈 디렉터리에서 실행한다.

```bash
export CUBRID_DATABASES=$PWD
cubrid createdb --db-volume-size=20M --log-volume-size=20M ts en_US.utf8
for i in $(seq 400000); do echo "select * from no_such_table;"; done > in.sql
timeout -s INT 20 csql -S -u dba -e -i in.sql ts > out.txt 2>&1
awk '/^Time: / { t = $2 " " $3; if (p != "" && t < p) print p " -> " t; p = t }' csql.err
```

## Expected Result

마지막 명령이 아무것도 출력하지 않는다.

## Actual Result

거의 모든 초 경계에서 시각이 뒤로 간다.

```text
12/23/26 16:11:20.999 -> 12/23/26 16:11:20.000
12/23/26 16:11:21.999 -> 12/23/26 16:11:21.000
12/23/26 16:11:22.999 -> 12/23/26 16:11:22.000
```

## Acceptance Criteria

- 위 재현 절차에서 시각이 뒤로 가는 줄이 없다.
- `cbrd_24751.sh` 실패의 원인이 이 문제인지 확인한 결과가 남는다.

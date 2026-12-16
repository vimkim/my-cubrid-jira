# max_request_concurrency, max_request_worker 를 코어 수보다 작게 주면 서버 시작이 실패함

**한 줄 요약**: CBRD-28918을 수정하면서 반대 방향의 같은 증상을 확인했다. `max_request_concurrency`나 `max_request_worker`가 서버의 코어 수보다 작으면 서버가 시작되지 않으므로, 이 제한이 의도인지 정하고 코어 수가 늘어난 장비에서도 기존 `cubrid.conf`로 서버가 뜨게 할지 결정해야 한다.

## Issue Triage

**이슈 수행 목적**: 같은 `cubrid.conf`를 코어가 더 많은 장비에서 써도 서버가 시작되거나, 거부가 의도라면 사용자가 허용 범위를 알 수 있어야 한다.

**이슈 수행 이유**: 두 파라미터의 하한이 고정값이 아니라 서버가 계산한 코어 수다. 그래서 4코어에서 되던 `max_request_concurrency=4`가 8코어에서는 `Value is out of range`로 거부된다. 오류 메시지는 허용 범위를 알려 주지 않는다.

**영향**: 두 파라미터를 직접 설정한 사용자가 코어 수를 늘리면(장비 교체, 컨테이너 CPU 한도 상향) 서버가 시작되지 않는다. 기본값을 쓰면 영향이 없다. 두 파라미터는 CBRD-26662로 develop에 추가되었다. 실제 사용자 보고는 없고, CBRD-28918 작업 중 로컬에서 재현했다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

서버는 `cubrid.conf`를 읽을 때 각 값을 하한, 상한과 비교하고, 벗어나면 시작을 중단한다. `max_request_concurrency`와 `max_request_worker`는 하한이 `cubthread::system_core_count ()`다. 이 값은 CPU affinity와 cgroup 한도를 반영한 코어 수라서, 설정을 바꾸지 않아도 실행 환경에 따라 허용 범위가 달라진다.

CBRD-28918은 `max_connection_worker`가 코어 수보다 **큰** 경우를 다룬다. 이 이슈는 다른 두 파라미터가 코어 수보다 **작은** 경우이며, CBRD-28918의 수정으로 해결되지 않는다.

## Test Build

CUBRID 11.5.0, develop `5ec2446b1c`에 CBRD-28918 수정을 적용한 debug 빌드, Linux 64bit, 80코어 호스트. 두 파라미터의 정의는 그 수정으로 바뀌지 않았다.

## Repro

`taskset`으로 서버의 코어 수를 정하고, `cubrid.conf`의 `[@testdb]` 절에 한 줄씩 넣어 시작한다. `max_clients`는 20이다.

```
$ cubrid createdb testdb en_US.utf8
# cubrid.conf 의 [@testdb] 절: max_request_concurrency=4
$ taskset -c 0-3 cubrid server start testdb    # 4코어
$ cubrid server stop testdb
$ taskset -c 0-7 cubrid server start testdb    # 8코어
```

## Actual Result

| 설정 | 4코어 | 8코어 |
| --- | --- | --- |
| `max_request_concurrency=4` | 시작 | 시작 실패 |
| `max_request_concurrency=7` | 시험하지 않음 | 시작 실패 |
| `max_request_concurrency=8` | 시험하지 않음 | 시작 |
| `max_request_worker=4` | 시작 | 시작 실패 |

```
The 'max_request_concurrency' parameter at line 13 in file '.../cubrid.conf' : Value is out of range.
Unable to restart/initialize the database server. Could not load system parameter.
```

`max_request_worker=4`는 4코어에서 시작하지만 실제 값은 20이 된다. `prm_tune_parameters ()`가 이 값을 `max_request_concurrency` 이상으로 올리기 때문이다.

## Expected Result

ANALYSIS에서 다음 중 하나로 정한다.

- 서버가 시작하고, 코어 수보다 작은 값은 조정하거나 그대로 쓴다.
- 거부가 의도라면, 코어 수에 따라 시작이 실패할 수 있음을 매뉴얼에 적고 오류 메시지에 허용 범위를 표시한다.

## Additional Information

- 하한 정의: `src/base/system_parameter.c`의 `PRM_ID_MAX_REQUEST_WORKER`, `PRM_ID_MAX_REQUEST_CONCURRENCY` (서버 빌드).
- `max_request_worker`를 올리는 조정은 `prm_tune_parameters ()`에 이미 있다. 코어 수보다 작은 값은 범위 검사에서 먼저 거부되어 이 코드까지 가지 못한다.
- 하한을 없애기 전에 확인할 점: `worker_pool_elastic::adjust_runtime_parameter ()` (`src/thread/thread_worker_pool_elastic.hpp`)는 `max_request_concurrency`를 코어별로 나눈다. 값이 코어 수보다 작으면 일부 코어의 몫이 0이 된다. 하한이 이를 막으려는 의도인지, 몫이 0인 코어의 요청이 정상으로 처리되는지는 확인하지 않았다.
- 두 파라미터는 실행 중에도 바꿀 수 있다(`PRM_USER_CHANGE`). 조정하는 쪽으로 정하면 `SET SYSTEM PARAMETERS`의 동작도 함께 정해야 한다.

## Related Issues

- CBRD-28918: `max_connection_worker`가 코어 수보다 크면 서버 시작이 실패하는 문제
- CBRD-26662: 두 파라미터를 추가한 변경
- CBRD-26499: 코어 수 계산에 컨테이너 CPU 한도를 반영한 변경

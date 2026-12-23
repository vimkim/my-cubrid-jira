# [CI] SIGTERM으로 끈 cub_server가 끝나는 중에 다시 시작하면 볼륨 잠금 때문에 실패한다 (bug_bts_6809)

`shell/_06_issues/_12_2h/bug_bts_6809/cases/bug_bts_6809.sh`

**한 줄 요약**: CBRD-29180 수정이 들어간 빌드에서도 `bug_bts_6809`가 `pkill`(SIGTERM)로 `cub_server`를 끈 직후 `cubrid server start`에 실패했으므로, SIGTERM으로 끝나는 중인 서버도 새 서버가 기다리게 할지 정하는 이슈다.

## Issue Triage

**이슈 수행 목적**: `cub_server`가 어떤 신호로 끝나든 바로 다시 시작할 때 결과가 안정적이어야 하고, `bug_bts_6809`가 develop CI에서 다시 안정적으로 통과해야 한다.

**이슈 수행 이유**: CBRD-29180(#9392)은 잠금을 쥔 프로세스가 zombie이거나 SIGKILL이 pending일 때만 기다린다. 이 수정이 들어간 빌드에서 같은 오류가 한 번 다시 났다. 로컬 시험에서는 SIGTERM으로 끈 서버가 잠금을 쥔 채 이 조건에서 벗어나는 짧은 구간을 확인했다.

**영향**: 관계없는 PR의 필수 체크 `test_shell`이 실패해 작성자가 원인을 조사하거나 다시 실행해야 한다. 수정 뒤 확인된 실패는 133회 중 1회로 드물다. 운영 환경에서도 `kill`이나 `pkill`로 서버를 끄고 바로 다시 시작하면 같은 실패가 생길 수 있지만, 실제 사례는 확인하지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

[AI 작성] 이 설명은 AI(Claude)가 CI 기록, 소스 코드, 로컬 시험 결과로 작성했다.

### 증상

TC는 `pkill cub*`로 `cub_server`와 `cub_master`를 끄고, 기다리지 않고 `cubrid server start`를 부른다. 이 시작이 실패해 뒤따르는 질의가 서버에 접속하지 못했고, 판정 1과 2가 NOK가 되었다.

```text
+ pkill 'cub*'
+ cubrid server start bug6809
...
++ cubrid server start: fail
Unable to restart/initialize the database server. Unable to mount disk volume ".../bug6809/bug6809_lgat". The database ".../bug6809/bug6809", to which the disk volume belongs, is in use by user root on process 75590 of host ...
```

TC 전체가 22초에 끝났으므로, CBRD-29180이 넣은 최대 60초 대기를 다 쓰고 실패한 것은 아니다.

### 발생 빈도

2026-12-09부터 2026-12-23까지 수집된 gha-ci shell 실행을, 테스트한 엔진에 들어 있는 develop 커밋으로 나누었다.

| 테스트한 엔진 | 통과 | 실패 |
|---|---|---|
| CBRD-29147(#9332) 전 | 945 | 0 |
| CBRD-29147 후, CBRD-29180(#9392) 전 | 272 | 7 |
| CBRD-29180 후 | 132 | 1 |

- 실패 8회의 오류는 모두 같다. `bug6809_lgat`를 마운트하지 못했다.
- CBRD-29147은 master와 서버의 상태를 확인하는 간격을 1초에서 100 ms로 줄였다. 그 전에는 이 대기가 문제를 가렸을 수 있다.
- CBRD-29180 뒤의 실패는 1회뿐이라, 이 표만으로 지금의 실패율을 정할 수 없다.

### 원인 후보

`fileio_lock ()`은 볼륨 잠금을 얻지 못하면 `fileio_is_exiting_process ()`(`src/storage/file_io.c`)로 잠금을 쥔 프로세스가 끝나는 중인지 본다. `/proc/<pid>/status`가 다음 중 하나일 때만 기다리고, 아니면 바로 `ER_IO_MOUNT_LOCKED`로 실패한다.

- `State`가 `Z` 또는 `X`
- `SigPnd` 또는 `ShdPnd`에 SIGKILL이 있음

`cub_server`는 SIGTERM 처리기를 등록하지 않으므로 SIGTERM을 받으면 기본 동작으로 끝난다. 이때 두 조건에 모두 맞지 않는 구간이 있다. 아래는 서버가 아직 `_lgat` 잠금을 쥔 순간의 상태다.

```text
State=R SigPnd=0000000000000000 ShdPnd=0000000000004000
```

`ShdPnd`의 `0x4000`은 SIGTERM이다. 부하를 준 서버에 신호를 보내고 잠금이 풀릴 때까지(약 50~100 ms) 위 조건을 반복해서 확인한 결과는 다음과 같다.

| 신호 | 조건 | 구간이 관찰된 횟수 |
|---|---|---|
| SIGTERM | 기본 | 14회 중 6회 |
| SIGTERM | `cub_server`를 CPU 1개에 고정 | 16회 중 16회 |
| SIGKILL | 기본 | 14회 중 0회 |

구간은 신호를 보낸 뒤 0.3~1.6 ms 사이에 있었고, 한 번에 1.2 ms를 넘지 않았다.

### 확인하지 못한 것

- **실제 시작 실패는 로컬에서 재현하지 못했다.** `cub_server`를 CPU 1개에 고정하고 SIGTERM 직후 `cubrid server start`를 13번 불렀지만 모두 성공했다.
- CI에서 실패한 순간의 `/proc/<pid>/status`가 남아 있지 않다. 그래서 CI 실패가 이 구간 때문인지는 추정이다. 로컬에서 본 구간은 새 서버가 마운트를 시도하기까지 걸리는 시간보다 훨씬 짧다. CI 장비에서 구간이 더 늦게 또는 더 길게 나타나는지, 다른 원인이 있는지 확인해야 한다.

### ANALYSIS에서 확인할 것

1. CI에서 실패할 때 잠금을 쥔 프로세스의 상태를 남겨, 위 구간이 원인인지 확인한다.
2. SIGTERM처럼 SIGKILL이 아닌 신호로 끝나는 중인 서버도 기다리게 할지 정한다. 정상으로 실행 중인 서버가 볼륨을 쓰고 있을 때는 지금처럼 바로 실패해야 한다.
3. 제품 동작을 바꾸지 않기로 하면, TC가 이전 `cub_server`가 끝날 때까지 기다리게 고친다.

## Test Build

- CI에서 실패한 빌드: 11.5.0.3711-69a7b0c debug (develop `d408232a97`에 PR #9439를 합친 커밋). 이 PR은 `fileio_lock ()`과 `fileio_is_exiting_process ()`를 바꾸지 않는다.
- 로컬 시험: develop `683b9d6af7` debug (11.5.0.3694, CBRD-29180 포함), Linux 5.14.0-570.30.1.el9_6.x86_64. TC와 달리 파티션 100개 테이블에 입력하는 중에 신호를 보냈고, `stored_procedure=no`로 PL 서버를 껐다.

## Repro

CI에서 간헐적으로 실패한 TC의 순서다. 로컬에서 이 순서를 그대로 실행하지는 않았다.

```bash
cubrid server start bug6809
csql -u dba -i init.sql bug6809      # 파티션 500개 테이블에 200,000행 입력
csql -u dba -c "drop t;" bug6809 &
sleep 3
pkill cub*
cubrid server start bug6809
```

## Expected Result

이전 `cub_server`가 잠금을 놓은 뒤 새 서버가 볼륨을 마운트하고, `cubrid server start`가 성공한다.

## Actual Result

이전 `cub_server`가 끝나는 중에 새 서버가 `ER_IO_MOUNT_LOCKED`로 바로 실패한다.

## Additional Information

### 실패한 실행

| 완료 시각 (UTC) | 실행 | CBRD-29180 포함 |
|---|---|---|
| 2026-12-23 13:50 | https://github.com/CUBRID/cubrid/actions/runs/51333278761 (PR #9439, shard 49) | 예 |
| 2026-12-22 16:29 | https://github.com/CUBRID/cubrid/actions/runs/51095235749 (develop) | 아니요 |
| 2026-12-22 16:25 | https://github.com/CUBRID/cubrid/actions/runs/51095229403 (develop) | 아니요 |
| 2026-12-22 16:20 | https://github.com/CUBRID/cubrid/actions/runs/51095251712 (develop) | 아니요 |
| 2026-12-22 13:18 | https://github.com/CUBRID/cubrid/actions/runs/51058225481 (PR #9120) | 아니요 |
| 2026-12-22 10:51 | https://github.com/CUBRID/cubrid/actions/runs/51028842233 (PR #9409) | 아니요 |
| 2026-12-21 08:13 | https://github.com/CUBRID/cubrid/actions/runs/50750131523 (PR #9346) | 아니요 |
| 2026-12-18 09:25 | https://github.com/CUBRID/cubrid/actions/runs/50257293002 (PR #9115) | 아니요 |

### 관련 이슈

- CBRD-29180 (Closed): `kill -9` 직후의 재시작 실패를 고쳤다. 이 이슈는 그 수정이 들어간 빌드에서 SIGTERM으로 끈 직후의 재시작이 실패한 것을 다룬다.
- CBRD-29147 (Resolved): 이 실패가 나타나기 시작한 변경이다.
- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC

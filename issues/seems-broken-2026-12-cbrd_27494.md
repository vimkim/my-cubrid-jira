# [TC][seems-broken] cbrd_27494.sh: CI에서 gdb가 붙잡은 cub_master 스레드에서 함수를 호출하지 못해 판정 8개 중 6개가 매번 NOK가 된다

`shell/_06_issues/_26_2h/cbrd_27494/cases/cbrd_27494.sh`

**한 줄 요약**: 2026-12-03에 추가된 CBRD-27494 검증 TC가 GitHub Actions CI에서 한 번도 통과하지 못한다. gdb가 붙잡은 cub_master 스레드에서 `usleep`을 호출하는 단계가 `Couldn't write extended state status: Bad address`로 실패해 판정을 내지 못한다. 이 이슈는 이 TC가 CI에서 판정을 낼 수 있게 한다.

## Issue Triage

**이슈 수행 목적**: `cbrd_27494.sh`가 CI에서 CBRD-27494 수정(heartbeat 정지가 실행 중인 cluster job과 worker 종료를 기다림)을 실제로 검사하고, 수정이 들어간 엔진에서 통과하게 한다.

**이슈 수행 이유**: 이 TC는 2026-12-03 10:11 KST(cubrid-testcases-private-ex PR #5320)에 develop에 들어갔다. 그 뒤 약 4시간 동안 서로 다른 PR 12개의 CI 실행에서 16번 실패했고 통과는 0번이다. 실패한 실행마다 판정 결과가 같다(1·2·4·5·6·8 NOK, 3·7 OK). 실패한 엔진 커밋은 모두 CBRD-27494 수정(CUBRID/cubrid PR #8167, develop `196a2a76a`)을 포함한다. 따라서 엔진 회귀가 아니라 TC 또는 CI 실행 환경의 문제로 보인다.

**영향**: develop 기반 PR의 `test_shell`이 이 TC 때문에 계속 실패한다. 재실행해도 결정적으로 다시 실패하므로, PR 작성자와 리뷰어는 PR마다 이 실패가 자기 변경과 무관하다는 것을 직접 확인해야 하고 같은 스위트의 새 실패를 놓칠 위험이 커진다. 또 CBRD-27494 수정은 현재 CI에서 검증되지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### TC 동작

이 TC는 cub_master에 gdb를 붙이고, cluster worker 스레드를 job 진입 지점(job을 큐에서 꺼낸 뒤 `hb_Cluster->lock`을 얻기 전)의 임시 breakpoint에 세운다. 그 스레드에서 gdb가 `set $r = (int) usleep (100000)`을 반복 호출(inferior call)해 시간을 버는 동안, 다른 스레드가 `cubrid heartbeat stop` 등의 정지를 처리한다. 판정은 gdb 스크립트가 출력하는 표식(`MARK_SHUTDOWN_FLAG`, `MARK_JOB_RETURNED`, `MARK_CRASH` 등)으로 한다.

### 증상

breakpoint에는 정상적으로 걸리고 worker도 붙잡힌다(`MARK_WORKER_PAUSED`). 그 직후 첫 `usleep` 호출에서 gdb 스크립트가 오류로 중단되고 cub_master에서 detach된다. 판정 표식이 나오지 않으므로 gdb 표식으로 판정하는 1·2·4·5·6·8이 NOK가 된다. 프로세스 상태만 보는 3·7은 OK다.

```text
cbrd_27494-1 : NOK
Thread 3 "cub_master" hit Temporary breakpoint 1, hb_cluster_job_calc_score (arg=0x0) at .../src/executables/master_heartbeat.c:865
MARK_WORKER_PAUSED
hold_stop.gdb:25: Error in sourced command file:
Couldn't write extended state status: Bad address.
[Inferior 1 (process 45537) detached]
...
cbrd_27494-4 : NOK the worker was not held while hb stop reached the shutdown: ... MARK_WORKER_PAUSED reinit.gdb:25: Error in sourced command file: Couldn't write extended state status: Bad address. ...
cbrd_27494-5 : NOK the worker was not held at hb_cluster_job_failover, or hb stop did not reach the shutdown: ... failover.gdb:25: ... Couldn't write extended state status: Bad address. ...
cbrd_27494-6 : NOK the failure was not injected, or the failed hb start did not reach the shutdown while the worker was held: ... start_failure.gdb:61: ... Couldn't write extended state status: Bad address. ...
```

`hold_stop.gdb` 등의 25행은 TC가 만드는 gdb 스크립트에서 첫 `set $r = (int) usleep (100000)` 줄이다. 엔진의 동작은 판정 단계에 이르지 못했으므로, 이 실패는 CBRD-27494 수정의 성공이나 실패를 말해 주지 않는다.

### 발생 빈도 (2026-12-03, develop 기반 PR CI)

- 실패 16회, 통과 0회. PR 12개: #8894, #8891, #8878, #8864, #8836, #8822, #8815, #8780, #8756, #8703, #8688, #8525. 첫 실패 2026-12-03 10:58 KST.
- 실패한 러너 호스트는 실행마다 다르다. CI debug 빌드(`optdebug`), 실행 시간은 약 140초다.
- 수정 포함 여부를 확인한 엔진 커밋 `d9c745e0d3`, `5759292626`, `3e316879c8`는 모두 `196a2a76a`를 포함한다.

### 실패 예시

- <https://github.com/CUBRID/cubrid/actions/runs/47029250057> (PR #8780, shell shard 21, 2026-12-03)
- <https://github.com/CUBRID/cubrid/actions/runs/47026779611> (PR #8894, shell shard 46, 2026-12-03)
- <https://github.com/CUBRID/cubrid/actions/runs/47015204791> (PR #8878, shell shard 34, 2026-12-03)

### 같은 오류가 나는 다른 TC

CBRD-28579의 `cbrd_27139.sh`도 CI에서 gdb inferior call(`qo_plan_cmp` 직접 호출)이 같은 `Couldn't write extended state status: Bad address`로 실패해 매번 NOK다. 대상 프로세스(csql과 cub_master)와 작성자가 다른 두 TC에서 같은 오류가 나므로, 원인은 각 TC의 스크립트보다 CI 러너에서 gdb inferior call 자체가 실패하는 데 있을 가능성이 크다(추론).

`Couldn't write extended state status`는 gdb가 대상 스레드의 x86 확장 레지스터 상태(XSAVE 영역)를 다시 쓰지 못할 때 내는 오류다. inferior call은 레지스터를 저장하고 바꾼 뒤 되돌려야 하므로 이 단계에서 실패할 수 있다. TC PR #5320에 따르면 작성자는 같은 CI 이미지(`cubridci/cubridci:test_rl8.10`, gdb 8.2)에서 8개 판정이 모두 OK임을 확인했다. 그러므로 이미지보다 러너 호스트의 CPU나 커널(확장 레지스터 크기)과 구버전 gdb의 조합이 원인 후보다. 러너 환경은 직접 확인하지 못했다.

### ANALYSIS 확인 사항

- CI 러너에서 임의의 프로그램에 gdb inferior call(`call usleep(1)` 등)을 하면 같은 오류가 나는지, 러너의 gdb 버전과 CPU 기능(`/proc/cpuinfo`의 확장 레지스터 관련 플래그)이 작성자 검증 환경과 어떻게 다른지.
- CI 환경(gdb 버전 등)을 고칠지, TC가 inferior call 없이 worker를 붙잡도록 바꿀지. 후자의 후보로는 non-stop 모드로 worker만 세운 채 gdb에서 `shell sleep`으로 기다리며 `cluster_Jobs->shutdown`만 읽는 방식이 있다. 후보일 뿐이며 결정은 ANALYSIS에서 한다.
- 원인이 CI 환경이면 CBRD-28579와 함께 처리할지.
- 수정 전까지 CI에서 이 TC를 어떻게 다룰지(제외 또는 유지).

### 관련 이슈

- CBRD-28582: 2026년 12월 develop CI TC health 추적 EPIC(상위 이슈).
- CBRD-27494: 이 TC가 검증하는 원래 결함. 수정은 CUBRID/cubrid PR #8167로 develop에 들어갔다.
- CBRD-28579: 같은 gdb 오류로 CI에서 매번 실패하는 `cbrd_27139.sh`.

# [TC][flaky] cbrd_27286.sh: 서버 기동 중 PL 서버 감시 상태 assert로 cub_server가 core를 남기고 기동에 실패한다

`shell/_06_issues/_26_2h/cbrd_27286/cases/cbrd_27286.sh`

**한 줄 요약**: develop CI의 cbrd_27286 TC가 간헐적으로 실패하며, 실패할 때마다 세 번째 단계의 `cubrid server start`에서 `cubpl::server_monitor_task::do_initialize ()`의 상태 assert가 실패해 서버가 core를 남기고 뜨지 않으므로, PL 서버 감시 상태가 기동 중에 어긋나는 원인을 확인할 이슈다.

## Issue Triage

**이슈 수행 목적**: 서버 기동 중 PL 서버 감시 작업이 assert로 서버를 중단시키지 않게 한다. cbrd_27286이 안정적으로 통과하게 한다.

**이슈 수행 이유**: 최근 14일 동안 3회 core가 났다(실행 2개, 통과 474회). 실패는 서로 무관한 PR 2개(8632 OOS 파라미터, 8793 CBRD-28416)에서 났고, 두 PR 모두 같은 엔진·TC 커밋의 재실행에서 통과했다. 2회 모두 같은 assert이므로 PR 변경보다는 기동 시점에 따른 간헐 결함으로 보인다.

**영향**: 무관한 PR의 CI가 core로 실패한다. assert는 debug 빌드에서만 서버를 중단시킨다. release 빌드에서 같은 상태 어긋남이 생기면 PL 서버 연결 상태가 어떻게 되는지는 확인하지 않았다. 이 assert는 TC와 무관하게 모든 서버 기동 경로에 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 증상

TC의 검사 1(SA 모드)과 검사 2(CS 모드)는 통과하고, 검사 3의 서버 기동이 실패한다.

```
cbrd_27286-3 : NOK server start failed: ... ++ cubrid server start: fail
cub_server: src/sp/pl_sr.cpp:436: int cubpl::server_monitor_task::do_initialize(): Assertion `m_state == SERVER_MONITOR_STATE_READY_TO_INITIALIZE' failed.
SUMMARY     : [Core dumped in cubpl::server_monitor_task::do_initialize at src/sp/pl_sr.cpp:466]
#4  cubpl::server_monitor_task::do_initialize () at src/sp/pl_sr.cpp:466
#5  cubpl::server_monitor_task::wait_for_ready () at src/sp/pl_sr.cpp:400
#6  cubpl::server_manager::wait_for_server_ready () at src/sp/pl_sr.cpp:275
#7  boot_restart_server (..., db_name="db27286", ...) at src/transaction/boot_sr.c:2710
```

### 코드 읽기 (미검증)

`wait_for_ready ()`는 잠금 없이 `m_state == SERVER_MONITOR_STATE_READY_TO_INITIALIZE`를 확인한 뒤 `do_initialize ()`를 부른다. `do_initialize ()`는 첫 줄에서 같은 조건을 assert하고, 그 뒤에야 `m_monitor_mutex`를 잡는다. 감시 스레드가 두 확인 사이에 `m_state`를 바꾸면 assert가 실패할 수 있다. 이 경합이 실제 원인인지는 core로 확인하지 않았다. `pl_sr.cpp`는 2026-04 이후 바뀌지 않았다.

### 발생 빈도 (2026-11-18 ~ 2026-12-02, develop 대상 CI)

- core 3회(실행 2개) / PR 2개, 같은 엔진·TC 커밋에서 통과와 실패가 함께 나온 묶음 2개
- TC는 2026-11-26에 추가되었다.

### 실패 예시

- https://github.com/CUBRID/cubrid/actions/runs/46610484194 (PR 8793, shard 43, 2026-12-01)
- https://github.com/CUBRID/cubrid/actions/runs/46358400165 (PR 8632, shard 15, 2026-11-30)

### ANALYSIS 확인 사항

- core에서 assert 시점의 `m_state` 값과 감시 스레드의 위치는 무엇인가? 위 경합 가설을 확인하거나 배제해야 한다.
- 검사 3 직전 단계(서버 중지, 크래시 복구 등)가 PL 서버 재시작 시점과 겹쳐 이 상태를 만드는가? 다른 TC의 서버 기동에서도 같은 assert가 나는지 확인해야 한다.

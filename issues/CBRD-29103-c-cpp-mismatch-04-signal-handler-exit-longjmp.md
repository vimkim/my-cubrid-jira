# [C/C++] 신호 핸들러가 exit()나 longjmp로 C++ 소멸자와 RAII lock을 건너뛰거나 실행해 cub_master와 createdb가 멈출 수 있다

**한 줄 요약**: cub_master의 SIGTERM/SIGINT 핸들러는 `exit (1)`로 mutex를 잡고 스레드를 join하는 전역 `std::unique_ptr` 소멸자를 실행하고, createdb의 Ctrl-C 핸들러는 `_longjmp`로 `std::unique_lock`과 `scope_exit`를 건너뛴다. 신호 핸들러 안에서 C++ 소멸자가 실행되거나 생략되어 교착, `std::terminate`로 이어질 수 있는 세 가지 경로를 묶어 정리하는 Sub-task다.

## Issue Triage

**이슈 수행 목적**: 신호 핸들러가 C++ 소멸자를 실행하거나 건너뛰지 않게 한다. 그래서 `kill`(SIGTERM)이나 Ctrl-C(SIGINT)로 cub_master나 createdb를 멈출 때 프로세스가 교착이나 `std::terminate` 없이 끝나게 한다.

**이슈 수행 이유**: 신호 핸들러에서 `exit()`나 `longjmp`를 부르는 설계는 C 시절 것이다. 당시에는 전역 객체에 소멸자가 없었고, 비서버 모드의 오류 로그 잠금은 no-op이었다. 지금은 `exit()`가 C++ 정적 소멸자를 실행하고, `longjmp`는 RAII 객체의 소멸자를 건너뛰며, 오류 로그 잠금은 재진입할 수 없는 `std::mutex`다. cub_master의 서버 모니터는 기본값(`auto_restart_server=yes`)에서 항상 만들어진다. 메커니즘은 코드로 확인했고, 실제 교착이나 terminate는 재현하지 않았다.

**영향**: 운영자와 QA 스크립트가 대상이다. cub_master에 SIGTERM이나 SIGINT를 보낸 시점에 따라 cub_master가 끝나지 않거나(교착) `std::terminate`로 abort한다고 추정한다. createdb 도중 Ctrl-C를 누른 시점이 오류 로그를 쓰는 중이면 createdb가 끝나지 않는다고 추정한다. 둘 다 신호가 특정 구간에 들어올 때만 일어나는 타이밍 의존 결함이다. 나머지 핸들러(C-9)는 C 수준의 async-signal-safety 위반이며 영향은 낮다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. (ANALYSIS 후보: 핸들러는 `volatile sig_atomic_t` 플래그만 세우거나 self-pipe에 쓰고, 정리와 종료는 메인 루프에서 한다. createdb는 Windows 분기가 이미 쓰는 플래그 방식을 모든 플랫폼에 적용하고 안전한 지점에서 플래그를 확인한다.)

---

## Description

상위 Epic [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) (`[Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리`)의 Sub-task로, 신호 핸들러가 `exit()`나 `longjmp`로 C++ 소멸자를 실행하거나 건너뛰는 경로를 다룬다. 기준은 `develop` `ee957d8b63`, GCC 11.5 `-std=c++17`, Linux x86-64이다.

| # | 모듈 | 대상 함수 | 소스 위치 | 근거/검출 도구 |
|---|---|---|---|---|
| 1 | executables (cub_master) | `css_master_cleanup()` | `src/executables/master.c:236-250`, 등록 `:287-290` | 코드 확인. 결과는 추정 |
| 2 | transaction (createdb) | `boot_ctrl_c_in_init_server()` | `src/transaction/boot_sr.c:1317-1325`, 등록 `:1792`, `setjmp` `:1795` | 코드 확인 |
| 3 | loaddb, executables | `ldr_signal_handler()`, `abort_handler()` | `src/loaddb/load_sa_loader.cpp:7338-7342`, `src/executables/server.c:225-265` | 코드 확인. C 수준 문제 |

### 1. cub_master: SIGTERM/SIGINT 핸들러의 `exit (1)`이 joining 소멸자를 실행한다 (C-3)

- `css_master_cleanup ()`(`master.c:236-250`)는 소켓을 닫고, HA가 켜져 있으면 `MASTER_ER_SET (...)`(`:245`)으로 `er_set`을 부른 뒤 `exit (1);`(`:249`)를 호출한다. Linux에서는 SIGTERM, SIGINT 핸들러로 등록된다(`:287-290`). `MASTER_ER_SET`은 `pthread_mutex_lock (&css_Master_er_log_lock)` 뒤 `er_set`을 부르고(`master_util.h:47-54`), `er_set`은 다시 `std::unique_lock<std::mutex>`로 `er_Log_file_mutex`를 잡는다(`error_manager.c:1622`).
- 전역 `std::unique_ptr<server_monitor> master_Server_monitor`(`master_server_monitor.cpp:34`)는 `auto_restart_server`가 참이면 만들어진다(`master.c:1530-1539`). 이 파라미터의 기본값은 `true`다(`system_parameter.c:2299-2300`).
- `exit (1)`이 이 `unique_ptr`의 정적 소멸자를 실행하면 `~server_monitor ()`(`master_server_monitor.cpp:53-57`) → `stop_monitoring_thread ()`가 `std::lock_guard<std::mutex> lock (m_server_monitor_mutex)`를 잡고 `m_monitoring_thread->join ()`을 부른다(`:66-75`).
- 결과(추정):
  - 신호가 메인 스레드에 전달되고, 메인 스레드가 마침 `produce_job_internal ()`(`m_server_monitor_mutex` 보유, `:349-352`)이나 `er_set`(`er_Log_file_mutex` 보유) 안에 있었다면, 핸들러가 같은 mutex를 다시 잡으려다 self-deadlock한다. cub_master가 끝나지 않는다.
  - master 코드는 `pthread_sigmask`로 신호를 막지 않으므로 커널이 신호를 모니터 스레드에 전달할 수 있다. 그러면 모니터 스레드가 자기 자신을 `join ()`하게 되어 `std::system_error`가 소멸자(암시적 `noexcept`) 밖으로 나가고 `std::terminate`로 abort한다.
- 정상 종료 요청(`cubrid service stop`)은 `css_process_shutdown ()`에서 `master_Server_monitor.reset ()`(`master_request.c:789`)으로 모니터를 먼저 해제하므로 이 경로와 다르다. 이 이슈는 외부에서 보낸 SIGTERM/SIGINT 경로만 다룬다.

### 2. createdb: Ctrl-C 핸들러의 `_longjmp`가 RAII lock을 건너뛴다 (C-4)

- `xboot_initialize_server ()`가 `os_set_signal_handler (SIGINT, boot_ctrl_c_in_init_server)`(`boot_sr.c:1792`)를 걸고 `_setjmp (boot_Init_server_jmpbuf)`(`:1795`) 뒤에 `boot_create_all_volumes ()`(`:1800`)로 볼륨을 포맷한다. 핸들러는 Linux에서 `_longjmp (boot_Init_server_jmpbuf, 1);`(`:1321`)만 한다. Windows 분기는 이미 `boot_Init_server_is_canceled = true;`(`:1323`)로 플래그만 세운다.
- SIGINT가 `er_set_internal ()`의 `std::unique_lock<std::mutex> log_file_lock (er_Log_file_mutex);`(`error_manager.c:1622`) 구간에서 들어오면 `_longjmp`가 이 `unique_lock`의 소멸자를 건너뛰고 mutex는 잠긴 채 남는다. 착지 코드는 `boot_remove_all_volumes ()` 뒤 `er_set (ER_ERROR_SEVERITY, ..., ER_INTERRUPTED, 0);`(`boot_sr.c:1883-1886`)을 부르는데, 이 `er_set`이 같은 `er_Log_file_mutex`를 다시 잡으려다 self-deadlock한다. 기본 `er_log_level`(NOTIFICATION)에서는 ERROR severity가 항상 이 잠금을 탄다.
- 같은 `_longjmp`가 `pgbuf_latch_bcb_upon_fix ()`의 `scope_exit unlock_BCB`(`page_buffer.c:7064-7067`)도 건너뛸 수 있다. 다만 createdb는 SA 모드이고 SA 모드의 `PGBUF_BCB_UNLOCK`은 빈 매크로(`page_buffer.c:1011`)이므로, 이 부분은 형식상 UB일 뿐 실제로 남는 lock은 없다.
- 신호 핸들러에서 `longjmp`로 빠져나가는 것 자체가 C에서도 async-signal-unsafe하다. 예를 들어 `malloc` 내부 잠금을 쥔 채 빠져나가면 이후 `malloc`이 멈출 수 있다. 이 부분은 C++와 무관한 기존 문제다.

### 3. 그 밖의 async-signal-unsafe 핸들러 (C-9, C 수준)

- `ldr_signal_handler ()`(`load_sa_loader.cpp:7338-7342`): loaddb SA의 SIGINT/SIGQUIT 핸들러(`util_arm_signal_handlers ()`, `util_func.c:224-243`)로, `msgcat_message ()`와 `print_log_msg ()`를 부른다. `print_log_msg ()`는 `vprintf`, `vfprintf`, `fflush`를 호출한다(`load_db.c:104-127`). 이 함수들은 async-signal-safe가 아니다.
- `abort_handler ()`(`server.c:225-265`, debug 빌드 전용): `logtb_collect_local_clients ()`로 메모리를 할당하고 `free ()`, `er_print_crash_callstack ()`을 부른다.
- 이 두 항목은 C++ 고유 문제가 아니다. 수정 방향(핸들러는 플래그만 세운다)이 1, 2와 같아서 함께 묶었다. `server.c`의 `crash_handler ()`가 콜스택을 출력하는 것은 크래시 경로에서 관례적으로 허용하는 방식이므로 대상에서 뺐다.

### 왜 C/C++ 불일치인가

- `exit()`: C에서는 전역 변수에 소멸자가 없으므로 핸들러의 `exit (1)`은 `atexit` hook과 stdio flush만 실행했다. `master.c`를 C++로 빌드하고 C++ 파일(`master_server_monitor.cpp`)과 링크하면서, 같은 `exit (1)`이 mutex를 잡고 스레드를 join하는 소멸자를 신호 핸들러 안에서 실행하게 되었다.
- `longjmp`: C에서 `longjmp`는 중간 프레임을 버릴 뿐이다. C++17 [csetjmp.syn]/2는 버려지는 프레임에 비자명한 소멸자를 가진 자동 객체가 있으면 UB로 정한다. `error_manager.c`와 `page_buffer.c`가 C++로 컴파일되면서 RAII 객체(`std::unique_lock`, `scope_exit`)가 이 프레임들에 들어왔다.
- 오류 로그 잠금의 종류: 2018년 `a7eed68853`(CBRD-21804) 전에는 오류 로그 잠금이 `ER_CSECT_ENTER_LOG_FILE ()`이었다. 이 매크로는 SERVER_MODE에서만 `csect_enter (NULL, CSECT_ER_LOG_FILE, INF_WAIT)`였고, SA와 CS 모드에서는 `NO_ERROR`인 no-op이었다. 따라서 SA 모드인 createdb와 CS 라이브러리를 쓰는 cub_master에서는 핸들러가 `er_set`에 다시 들어가도 잡힌 잠금이 없었다. 이 커밋이 C++ `std::mutex`와 `std::unique_lock`을 도입하면서 모든 모드에서 실제 non-recursive 잠금이 되었다.

### 관련 이슈

- [CBRD-28467](https://jira.cubrid.org/browse/CBRD-28467): `cubrid service stop`의 START_SHUTDOWN 처리 중 `master_Server_monitor.reset ()`이 모니터 스레드와 소켓 목록 잠금을 사이에 두고 교착하는 문제다. 같은 `~server_monitor ()` join이 원인이지만, 저쪽은 정상 종료 요청 경로이고 이쪽은 신호 핸들러의 `exit (1)` 경로이므로 중복이 아니다. 수정할 때 함께 검토하면 좋다. 저쪽 기록에 따르면 서버 모니터는 CBRD-24741로 v11.4부터 들어왔다.
- [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093): C++ 예외가 C 에러코드 경계를 넘는 문제의 Epic이다. 정리 코드가 생략된다는 축은 같지만 이쪽은 신호 핸들러의 `exit`/`longjmp`가 원인이므로 중복이 아니다. 1의 `std::terminate`는 소멸자 안 예외라는 점에서 저쪽과 겹친다.

## Test Build

- `develop` `ee957d8b63`, GCC 11.5, Linux x86-64
- 근거는 소스 읽기다. 아래 Repro는 실행하지 않은 제안이다.

## Repro

제안 절차(미실행). 타이밍 의존 결함이므로 디버거로 신호가 들어오는 시점을 고정한다.

1. cub_master, 신호가 모니터 스레드에 전달되는 경우

```bash
cubrid service start            # auto_restart_server=yes(기본값), HA 꺼짐
gdb -p <cub_master PID>
(gdb) info threads              # server_monitor_thread_worker 스레드를 찾는다
(gdb) thread <모니터 스레드 번호>
(gdb) signal SIGTERM            # 이 스레드에서 css_master_cleanup 이 실행된다
```

2. cub_master, 메인 스레드가 `m_server_monitor_mutex`를 쥐고 있을 때

```bash
gdb -p <cub_master PID>
(gdb) break server_monitor::produce_job_internal
(gdb) continue                  # 다른 터미널에서 cubrid server start testdb 로 REGISTER_SERVER 작업을 만든다
(gdb) next                      # lock_guard 획득 직후까지 진행
(gdb) signal SIGTERM
```

3. createdb, `er_Log_file_mutex` 보유 중 Ctrl-C

```bash
# createdb를 실행하는 SA 프로세스를 gdb로 띄우거나 붙인다.
(gdb) break er_notify_event_on_error   # er_set_internal 이 er_Log_file_mutex 를 쥔 지점
(gdb) run                              # 볼륨 생성 중 er_set 이 불릴 때 멈춘다
(gdb) signal SIGINT
```

## Expected Result

- 1, 2: cub_master가 소켓을 정리하고 종료 코드 1로 끝난다.
- 3: createdb가 만든 볼륨을 지우고 `ER_INTERRUPTED`를 보고한 뒤 끝난다.

## Actual Result

- 예상(미실행):
  - 1: `terminate called after throwing an instance of 'std::system_error'`(`Resource deadlock avoided`)와 함께 cub_master가 abort한다.
  - 2: 핸들러의 `~server_monitor ()`가 같은 `m_server_monitor_mutex`를 기다리며 cub_master가 끝나지 않는다.
  - 3: 착지 코드의 `er_set`이 `er_Log_file_mutex`를 기다리며 createdb가 끝나지 않는다.

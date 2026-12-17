# [Error Manager] event handler pipe가 끊기면 er_event가 er_Log_file_mutex를 쥔 채 er_set을 다시 불러 self-deadlock한다

**한 줄 요약**: `er_set_internal ()`은 오류 로그 mutex `er_Log_file_mutex`를 쥔 채 `er_event ()`로 event handler에 오류를 보내는데, handler 프로세스가 죽어 pipe가 끊기면 `er_event ()`가 `er_set ()`을 다시 불러 같은 mutex를 잠그려다 멈춘다. 2018년 오류 로그 잠금이 재진입 가능한 critical section에서 C++ `std::mutex`로 바뀌면서 생긴 self-deadlock과, 같은 코드의 프로세스 전역 jump buffer 문제를 정리하는 Sub-task다.

## Issue Triage

**이슈 수행 목적**: `event_handler`로 지정한 프로세스가 죽거나 pipe가 끊겨도 오류를 기록하던 스레드가 멈추지 않고, broken pipe를 한 번 보고한 뒤 계속 동작하게 한다.

**이슈 수행 이유**: `er_set_internal ()`은 `std::unique_lock<std::mutex>`로 `er_Log_file_mutex`를 잡은 채 `er_notify_event_on_error ()` → `er_event ()`를 부른다. pipe 쓰기에서 SIGPIPE가 나면 핸들러가 `er_event ()` 안으로 `_longjmp`하고, 착지 코드가 `er_set (... ER_EV_BROKEN_PIPE ...)`을 부른다. 이 `er_set`이 같은 스레드에서 `er_Log_file_mutex`를 다시 잠근다. `std::mutex`는 재진입할 수 없으므로 표준상 미정의 동작(UB)이고 glibc에서는 교착이다. 2018년 `a7eed68853`(CBRD-21804) 전에는 이 잠금이 소유 스레드의 재진입을 허용하는 CUBRID critical section이었으므로 같은 호출이 안전했다. 코드 읽기로 확인했고 실행 재현은 하지 않았다.

**영향**: `event_handler`와 `event_activation_list`를 설정한 운영 환경이 대상이다. handler 프로세스가 죽은 뒤 목록에 있는 오류가 처음 나면 그 오류를 기록하던 스레드가 멈춘다. `er_Log_file_mutex`는 프로세스 전역이므로, 그 뒤 기본 `er_log_level`(NOTIFICATION) 이하의 오류나 알림을 기록하려는 모든 스레드가 같은 mutex에서 멈춘다. cub_server라면 사실상 서버 hang이다. 이 파라미터는 클라이언트에도 적용되므로(`PRM_FOR_CLIENT | PRM_FOR_SERVER`) CS 클라이언트 프로세스도 같은 방식으로 멈출 수 있다. 기본 설정(`event_handler` 비어 있음)에서는 해당하지 않는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. (ANALYSIS 후보: `er_event ()`에서 신호 핸들러와 `longjmp` 대신 SIGPIPE를 막고(`SIG_IGN` 또는 스레드 신호 마스크) `EPIPE`를 확인하며, broken pipe 보고는 `er_Log_file_mutex`를 푼 뒤에 한다.)

---

## Description

상위 Epic [CBRD-29099](https://jira.cubrid.org/browse/CBRD-29099) (`[Epic] .c 소스의 C++ 컴파일에 따른 C/C++ 불일치 정리`)의 Sub-task로, `er_event ()`의 broken pipe 처리가 `er_Log_file_mutex`를 재진입하는 self-deadlock을 다룬다. 기준은 `develop` `ee957d8b63`, GCC 11.5 `-std=c++17`, Linux x86-64이다.

### 교착 경로 (코드로 확인)

1. `er_set_internal ()`(`src/base/error_manager.c:1500`)이 로그 조건(`severity <= er_log_level` 등, `:1611-1613`)을 만족하면 `std::unique_lock<std::mutex> log_file_lock (er_Log_file_mutex);`(`:1622`)로 mutex를 잡는다. `er_Log_file_mutex`는 `std::mutex`다(`:144`).
2. 같은 블록에서 `er_notify_event_on_error (err_id);`(`:1627`)를 부르고, 오류 번호가 `event_activation_list`에 있으면 `er_event ();`(`:1388`)를 부른다.
3. `er_event ()`(`:454-490`)는 SIGPIPE 핸들러를 `er_event_sigpipe_handler`로 바꾸고(`:468`) `_setjmp (er_Event_jmp_buf)`(`:470`)를 건 뒤 `fprintf`/`fflush`로 pipe에 쓴다.
4. handler 프로세스가 끝나 읽는 쪽이 닫혀 있으면 쓰기에서 SIGPIPE가 나고, 핸들러가 `_longjmp (er_Event_jmp_buf, 1);`(`:446`)로 돌아온다.
5. 착지 코드가 `er_Hasalready_initiated`(초기화가 끝난 프로세스에서는 참)이면 `er_set (ER_ERROR_SEVERITY, ARG_FILE_LINE, ER_EV_BROKEN_PIPE, ...)`(`:475-485`)을 부른다. 이 호출이 `er_set_internal ()`로 들어가 1의 조건을 다시 만족하고(ERROR severity는 기본 `er_log_level` NOTIFICATION(`system_parameter.c:1151`) 이하), 같은 스레드가 이미 쥔 `er_Log_file_mutex`를 `:1622`에서 다시 잠그려 한다.
6. `std::mutex`를 소유 스레드가 다시 잠그는 것은 C++ 표준상 UB다. glibc의 기본 mutex에서는 그대로 교착한다.

`er_event_init ()`(`:497`)과 `er_event_final ()`(`:571`)의 착지 코드도 `er_set`을 부르지만, 각각 `er_init`의 초기화 단계(`:825`)와 `er_final`에서 mutex를 잡기 전(`:1228`)에 실행되므로 이 교착에 해당하지 않는다.

### 무엇이 C++ 고유이고 무엇이 기존 결함인가

`git log -S er_Log_file_mutex -- src/base/error_manager.c`로 이력을 확인했다.

- 2018년 `a7eed68853`(CBRD-21804 "Separate error context management from thread") 전에는 오류 로그 잠금이 `ER_CSECT_ENTER_LOG_FILE ()` 매크로였다. SERVER_MODE에서는 `csect_enter (NULL, CSECT_ER_LOG_FILE, INF_WAIT)`, SA/CS 모드에서는 `NO_ERROR`인 no-op이었다. 그 시점의 `critical_section.c`는 writer로 잡은 스레드가 다시 들어오면 "I am holding the csect, and reenter it again as writer" 분기에서 `nreenter`를 늘리고 통과시킨다. 즉 같은 `er_event ()` → `er_set ()` 재진입이 서버에서는 재진입 가능한 잠금이었고, 클라이언트에서는 잠금 자체가 없었다. pthread mutex였던 적은 없다.
- 이 커밋이 잠금을 `std::mutex er_Log_file_mutex`와 `std::unique_lock`(RAII)으로 바꿨다. `error_manager.c`가 C++로 컴파일되기 때문에 가능한 변경이었고, 이때 재진입 허용이 사라졌다. 모든 모드에서 실제 non-recursive 잠금이 되었으므로 클라이언트 프로세스도 영향을 받게 되었다. 이것이 C++ 전환에서 생긴 부분이다.
- C++와 무관한 기존 결함:
  - 잠금을 쥔 채 오류 보고 함수를 다시 부르는 설계 자체.
  - 신호 핸들러에서 `_longjmp`로 `fprintf`/`fflush` 내부를 빠져나가는 것은 C에서도 async-signal-unsafe하다. 이 구간에는 C++ 객체가 없으므로 이 `longjmp` 자체는 C++ 규칙 위반이 아니다.
  - `er_Event_jmp_buf`(`:310`)와 `saved_Sig_handler`(`:311`)는 프로세스 전역 변수 하나씩이고, SIGPIPE disposition도 프로세스 전역이다(`:468`, `:503`, `:576`). `er_event ()`끼리는 `er_Log_file_mutex`로 직렬화되지만, 핸들러가 걸려 있는 동안 다른 스레드에서 SIGPIPE가 나면 그 스레드가 다른 스레드 스택의 jump buffer로 점프한다. cub_server는 소켓 쓰기에 `MSG_NOSIGNAL`을 쓰고 평소 SIGPIPE를 `SIG_IGN`으로 두므로(`src/connection/connection_pool.cpp:64`) 가능성은 낮다.

### 버전 범위 (소스 확인)

- `a7eed68853`은 `v10.2`, `v11.0`, `v11.1`, `v11.2`, `v11.3`, `v11.4` 태그에 포함된다(`git tag --contains`). `v10.2`, `v11.0`, `v11.4`의 `error_manager.c`에서 `std::mutex er_Log_file_mutex`, `er_set_internal ()` 안의 `std::unique_lock`과 `er_notify_event_on_error (err_id)`, `er_event ()`의 `ER_EV_BROKEN_PIPE` 착지 코드가 같은 구조로 있음을 확인했다. 해당 버전에서 실행 재현은 하지 않았다.

### 관련 이슈

- [CBRD-28877](https://jira.cubrid.org/browse/CBRD-28877) (Done): `er_set_internal ()`이 `er_Log_file_mutex`를 쥔 채 콜스택 덤프를 해 다른 스레드가 수 초 멈추던 문제다. 같은 mutex 구간에서 무거운 일을 하는 문제라는 점에서 관련 있지만, 이쪽은 같은 스레드의 재진입 교착이므로 중복이 아니다.
- [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093): C++ 예외 Epic과는 원인이 다르다(예외가 아니라 신호 핸들러의 `longjmp`와 non-recursive mutex). 중복이 아니다.

## Test Build

- `develop` `ee957d8b63`, GCC 11.5, Linux x86-64
- 근거는 소스 읽기와 `git log -S`, `git tag --contains` 이력 확인이다. 아래 Repro는 실행하지 않은 제안이다.

## Repro

제안 절차(미실행). 곧바로 끝나는 프로그램을 event handler로 지정해 pipe가 끊긴 상태를 만든다.

```bash
cat >> $CUBRID/conf/cubrid.conf <<'EOF'
event_handler="/bin/true"
event_activation_list=-670
EOF
cubrid createdb --db-volume-size=128M testdb en_US
cubrid server start testdb
csql -u dba testdb -c "CREATE TABLE t (a INT PRIMARY KEY); INSERT INTO t VALUES (1);"
csql -u dba testdb -c "INSERT INTO t VALUES (1);"     # 서버에서 -670 발생
csql -u dba testdb -c "SELECT 1;"                     # 다른 세션
gdb -p <cub_server PID> -batch -ex 'thread apply all bt' > bt.txt
```

## Expected Result

- 두 번째 INSERT가 -670 오류로 끝나고, 서버 오류 로그에 `ER_EV_BROKEN_PIPE`가 한 번 기록된다. 이후 세션은 정상 동작한다.

## Actual Result

- 예상(미실행): 두 번째 INSERT가 돌아오지 않는다. `bt.txt`에서 한 스레드가 `er_event ()` → `er_set ()` → `er_set_internal ()`의 `er_Log_file_mutex` 잠금에서 멈춰 있고, 이후 오류나 알림을 기록하려는 다른 스레드들도 같은 mutex에서 멈춘 것이 보일 것으로 예상한다. `cubrid server stop`도 끝나지 않을 수 있다.

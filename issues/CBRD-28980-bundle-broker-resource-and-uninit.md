# [Bug][broker] 브로커·샤드·유틸 파일 핸들 누수·이중 fclose·미초기화 결함 4건 수정

**한 줄 요약**: broker 모듈과 부속 유틸리티(shard_metadata, broker_log_replay, broker, cas_runner)의 자원 누수·이중 닫기·스택 미초기화·반환값 오판 결함 4건을 묶어 수정한다.

## Issue Triage

**이슈 수행 목적**: 브로커 메타데이터 읽기 FD 누수, 로그 리플레이 이중 fclose, CAS 재시작·드라이버 오류 응답의 미초기화 읽기, cas_runner pthread_create 반환값 오류를 함께 해결한다.

**이슈 수행 이유**: develop b6b1a0b827 기준 Clang-SA와 Clang-Tidy가 src/broker/에서 검출한 자원/초기화 결함 4건이 모두 동일 모듈 내 소규모 방어 수정이라 하나의 브로커 PR 단위로 묶었다.

**영향**: 샤드 메타데이터 반복 조회 시 FD 누수, 로그 리플레이 실패 시 이중 fclose UB, 비정상 프로토콜/빈 PID 파일 처리 시 미초기화 값 참조 및 cas_runner pthread_join UB가 발생할 수 있다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 영향 범위를 확정한다.

---

## AI-Generated Context

## Description

본 이슈는 `CUBRID/CUBRID` `develop` (`b6b1a0b827`) 정적 분석(`CBRD-28952`)에서 소스 검증으로 확인된 동일 모듈/패턴 결함 **4건**을 한 번의 PR 및 리뷰 단위로 묶어 수정하기 위한 번들 Sub-task다.

| # | 모듈 | 대상 함수 | 소스 위치 | 검출 도구 / 규칙 |
| --- | --- | --- | --- | --- |
| 1 | `broker` | `shard_metadata_read_key(), shard_metadata_read_conn()` | `src/broker/shard_metadata.c:248, 337` | Clang-SA (`unix.Stream`) |
| 2 | `broker` | `close_file(), open_file(), log_replay()` | `src/broker/broker_log_replay.c:1687` | Clang-SA (`unix.Stream`) |
| 3 | `broker` | `send_error_to_driver(), restart_appl_server()` | `src/broker/broker.c:756, 1758` | Clang-SA (`core.UndefinedBinaryOperatorResult, core.CallAndMessage`) |
| 4 | `broker` | `main()` | `src/broker/cas_runner.c:330, 340` | Clang-Tidy (`bugprone-posix-return`) |

### 1. shard_metadata_read_key()와 shard_metadata_read_conn()이 정상 반환 경로에서 FILE 핸들을 닫지 않고 누수한다

`shard_metadata_read_key()`는 `fopen(path, "r")`로 연 `file`을 루프 파싱 후 248행 `return 0;`으로 반환하면서 `fclose(file)`을 호출하지 않는다(`fclose(file)`은 253행 `error_return:`에만 존재). 같은 파일 `shard_metadata_read_conn()`(278행 `fopen`, 337행 `return 0;`, 342행 `error_return:`)도 동일하게 정상 반환 경로에서 `fclose(file)`이 누락되어 있다.

- **대상 함수**: `shard_metadata_read_key(), shard_metadata_read_conn()`
- **소스 위치**: `src/broker/shard_metadata.c:248, 337` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`unix.Stream`)

### 2. broker_log_replay의 open_file() 실패 시 log_replay() 종료 경로에서 FILE 포인터를 이중 fclose()한다

`open_file()`(1623~1669행)에서 `*infp`를 연 뒤 후속 파일(`outfp`, `br_tmpfp`, `cci_errfp`, `skip_sqlfp`) 열기에 실패하면 `PROC_ERR(ER_FAILED)`가 `close_file(*infp, *outfp, ...)`를 호출하지만 호출자 포인터를 `NULL`로 초기화하지 않는다. 이후 `log_replay()` 210행이 `if (open_file(...) < 0)`로 `goto end;`(375행)하여 `close_file(infp, ...)`를 재호출하므로 1687행에서 이미 닫힌 `FILE *`에 `fclose()`가 실행된다.

- **대상 함수**: `close_file(), open_file(), log_replay()`
- **소스 위치**: `src/broker/broker_log_replay.c:1687` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`unix.Stream`)

### 3. broker의 send_error_to_driver()와 restart_appl_server()가 미초기화 스택 변수(driver_info, old_pid)를 읽는다

(1) 1050~1054행 `'X'` 취소 요청 처리에서 `char driver_info[SRV_CON_CLIENT_INFO_SIZE];`를 초기화 없이 두 바이트만 채워 `send_error_to_driver()`로 넘기므로, `CAS_PROTO_INDICATOR` 비트가 꺼진 경우 756행 `CAS_MAKE_PROTO_VER(driver_info)`가 미초기화 `MAJOR/MINOR/PATCH` 바이트를 OR 연산한다. (2) 1748~1758행 `restart_appl_server()`는 `int old_pid;`를 초기화하지 않고 `fscanf(fp, "%d", &old_pid)` 반환값을 확인하지 않아, PID 파일이 비었거나 숫자가 아니면 1758행 `getsize(old_pid)`에 쓰레기 PID가 전달된다.

- **대상 함수**: `send_error_to_driver(), restart_appl_server()`
- **소스 위치**: `src/broker/broker.c:756, 1758` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-SA (`core.UndefinedBinaryOperatorResult, core.CallAndMessage`)

### 4. cas_runner의 main()이 pthread_create() 반환값을 < 0으로 검사해 실패를 놓치고 미초기화 thr_id에 pthread_join()을 호출한다

`pthread_create()`와 `pthread_join()`은 성공 시 `0`, 실패 시 양수 `errno`를 반환한다. 그러나 `cas_runner.c` 330행과 340행은 모두 `< 0`으로 실패를 판정하고 있어 오류가 절대 감지되지 않으며, 생성 실패 시 `malloc`으로 할당된 미초기화 `thr_id[i]`가 340행 `pthread_join()`에 그대로 전달된다.

- **대상 함수**: `main()`
- **소스 위치**: `src/broker/cas_runner.c:330, 340` (`develop` `b6b1a0b827`)
- **검출 도구 / 규칙**: Clang-Tidy (`bugprone-posix-return`)

## Test Build

- **기준 커밋**: `CUBRID/CUBRID` `develop` (`b6b1a0b827`)
- **분석 환경**: Linux x86_64, Debug GCC 프리셋 컴파일 DB(`SERVER_MODE` / `SA_MODE` / `CS_MODE`)

## Repro

### 항목별 트리거 경로

- **(1) `src/broker/shard_metadata.c:248, 337`**: `shard_metadata_read_key()` 또는 `shard_metadata_read_conn()`이 정상적으로 파일을 읽고 반환할 때마다 열린 `FILE *` 및 FD가 1개씩 누수된다.
- **(2) `src/broker/broker_log_replay.c:1687`**: `broker_log_replay` 실행 시 입력 파일 열기는 성공하고 출력/오류 로그 파일 열기가 실패할 때 발생한다.
- **(3) `src/broker/broker.c:756, 1758`**: (1) `cas_req_header[2]`에 `CAS_PROTO_INDICATOR`가 없는 `'X'` 취소 패킷 수신, (2) `as_info_p->psize <= 1`이고 PID 파일이 비어 있거나 손상된 경우 발생한다.
- **(4) `src/broker/cas_runner.c:330, 340`**: `cas_runner` 실행 중 `pthread_create()`가 `EAGAIN` 등으로 양수 오류를 반환할 때 발생한다.

### 정적 분석 재현 명령

- Clang-SA: `clang++ --analyze -Xanalyzer -analyzer-output=sarif -Wno-unknown-warning-option -Wno-error <compile_flags> <source_file>`
- Clang-Tidy: `clang-tidy -p build_preset_debug_gcc -checks='-*,bugprone-*' <source_file>`

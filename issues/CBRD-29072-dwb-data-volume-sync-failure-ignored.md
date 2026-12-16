# DWB를 켜면 데이터 볼륨 sync가 실패해도 checkpoint가 완료된다

**한 줄 요약**: double write buffer(DWB)를 켠 기본 설정에서는 데이터 볼륨의 fsync()/fdatasync()가 실패해도 그 결과를 버리므로, 디스크에 확정되지 않은 페이지가 있는데도 checkpoint가 완료로 기록된다.

## Issue Triage

**이슈 수행 목적**: DWB를 켠 상태에서도 데이터 볼륨 sync 실패가 호출자에게 전달되어, 디스크에 확정되지 않은 페이지를 확정된 것으로 보고 checkpoint가 완료되지 않게 한다.

**이슈 수행 이유**: DWB를 끄면 sync 실패 때 checkpoint가 중단되지만, 기본값인 DWB를 켠 상태에서는 같은 실패가 무시된다. CBRD-28873의 원인을 분석하다가 발견했고, 서버 모드에서 재현했다.

**영향**: 스토리지 I/O 오류가 일시적으로 발생한 DB에서, checkpoint가 완료된 것으로 기록된 뒤 전원 장애가 나면 커밋된 변경이 유실될 수 있다. checkpoint 이전의 로그는 재시작 때 다시 적용되지 않기 때문이다. 유실 자체는 코드로 추론한 것이며 재현하지 않았다. sync 실패는 서버 오류 로그에 -599로 남는다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

DWB는 페이지를 DWB 볼륨에 먼저 쓰고 sync한 뒤, 데이터 볼륨에 쓰고 sync한다. 데이터 볼륨 sync가 끝나야 DWB 볼륨의 해당 블록을 다음 페이지로 덮어써도 되고, checkpoint도 그 시점까지의 페이지가 디스크에 있다고 볼 수 있다.

그런데 데이터 볼륨을 sync하는 세 곳이 모두 `fileio_synchronize()`의 반환값을 버린다.

| 함수 | 위치(develop 5ec2446b1c) |
|---|---|
| `dwb_flush_block()`: 블록을 쓰기 전, 이전 블록의 남은 볼륨 sync | [double_write_buffer.cpp#L2301](https://github.com/CUBRID/cubrid/blob/5ec2446b1cd5f042a22b5f7e7607c6dfed1d9d5c/src/storage/double_write_buffer.cpp#L2301) |
| `dwb_flush_block()`: 블록을 쓴 뒤 볼륨별 sync | [double_write_buffer.cpp#L2405](https://github.com/CUBRID/cubrid/blob/5ec2446b1cd5f042a22b5f7e7607c6dfed1d9d5c/src/storage/double_write_buffer.cpp#L2405) |
| `dwb_file_sync_helper()`: sync helper 스레드의 볼륨별 sync | [double_write_buffer.cpp#L3899](https://github.com/CUBRID/cubrid/blob/5ec2446b1cd5f042a22b5f7e7607c6dfed1d9d5c/src/storage/double_write_buffer.cpp#L3899) |

반면 같은 파일에서 DWB 볼륨 자체의 sync와 복구 때의 데이터 볼륨 sync는 반환값을 검사한다. checkpoint를 수행하는 `logpb_checkpoint()`도 `fileio_synchronize_all()`이 실패하면 checkpoint를 중단하지만, DWB 안에서 일어난 실패는 여기까지 전달되지 않는다.

Linux에서는 fsync()가 한 번 실패를 알린 페이지가 이후 clean으로 처리될 수 있어, 다음 fsync()가 성공해도 앞서 실패한 쓰기가 디스크에 있다고 볼 수 없다. 따라서 일시적인 오류라도 실패를 알린 시점에 처리해야 한다.

### 확인한 범위

- 서버 모드(develop): 아래 재현으로 확인했다.
- SA 모드: CBRD-28873 수정 전에는 DWB를 켜면 블록마다 해야 할 데이터 볼륨 sync가 아예 빠져 있었다. 수정 뒤에는 SA 모드도 `dwb_flush_block()`의 같은 sync를 거치므로 실패가 같은 방식으로 무시된다. 이것은 코드로만 확인했다.
- release/10.2, 11.0, 11.2, 11.3, 11.4: 세 곳 모두 같은 코드다. 빌드해서 재현하지는 않았다.

### ANALYSIS에서 정할 점

- DWB flush 스레드나 sync helper 스레드에서 일어난 실패를 `dwb_flush_force()`를 기다리는 checkpoint에 어떻게 전달할지
- 실패한 블록을 어떻게 처리할지. 실패한 채로 DWB 볼륨의 블록을 덮어쓰면 그 페이지의 사본도 사라진다.
- DWB 볼륨 쓰기 실패 처리(CBRD-29023), 종료 중 checkpoint 실패 처리(CBRD-28874)와 함께 정할지

## Test Build

- CUBRID 11.5.0.3515-5ec2446 (64bit release build for Linux)
- CUBRID 11.5.0.3515-5ec2446 (64bit debug build for Linux)

두 빌드 모두 CBRD-28873의 수정을 포함해 로컬에서 빌드했다. 이 수정은 SA 모드의 동작만 바꾸며, 서버 모드로 컴파일되는 코드는 바뀌지 않는다.

## Repro

첨부한 `failsync.c`는 LD_PRELOAD 라이브러리로, 지정한 파일이 있는 동안 데이터 볼륨의 fsync()/fdatasync()만 EIO로 실패시킨다. 같은 디렉터리에 첨부 파일 두 개를 두고 실행한다.

```bash
gcc -O2 -shared -fPIC -o failsync.so failsync.c -ldl
CUBRID=<설치 경로> bash repro_server.sh <작업 디렉터리>
```

스크립트는 DWB를 켠 DB와 끈 DB를 차례로 만들어 다음을 수행한다.

1. 서버를 시작하고 100,000행을 INSERT한다.
2. 데이터 볼륨의 sync가 실패하게 만든다.
3. `csql --sysadm`에서 `;checkpoint`를 실행한다.
4. 서버 오류 로그에서 sync 실패(-599)와 checkpoint 완료(-978)를 센다.

## Expected Result

DWB를 켜든 끄든, 데이터 볼륨 sync가 실패하면 checkpoint가 완료되지 않는다.

## Actual Result

DWB를 켜면 sync가 27번 모두 실패했는데도 checkpoint가 완료된다. DWB를 끄면 완료되지 않는다. release와 debug의 결과가 같다.

```text
=== double_write_buffer_size=2097152: data volume syncs refused 27; after the checkpoint started:
    I/O sync errors logged: 27
    Checkpoint finished:    1
=== double_write_buffer_size=0: data volume syncs refused 10; after the checkpoint started:
    I/O sync errors logged: 10
    Checkpoint finished:    0
```

DWB를 켰을 때의 -599 메시지는 볼륨 이름을 `"Unknown"`으로 기록한다. 세 곳 모두 볼륨 이름으로 NULL을 넘기기 때문이다.

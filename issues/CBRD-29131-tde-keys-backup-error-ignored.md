# [backup] TDE 키 파일 복사가 도중에 실패해도 backupdb 가 성공으로 끝나 복원할 수 없는 백업이 남는다

**한 줄 요약**: C++ 예외 전수조사 Epic(CBRD-29093)의 첫 PR [#9305](https://github.com/CUBRID/cubrid/pull/9305) 를 리뷰하다가 찾은 결함이다. 백업이 TDE 키 파일 복사 오류를 모두 무시하는데, 그 시점에는 키 파일의 헤더가 이미 백업에 쓰여 있다. 그래서 복원할 수 없는 백업이 성공으로 보고된다. 이 Sub-task 는 그 결함을 다룬다.

## Issue Triage

**이슈 수행 목적**: TDE 키 파일 복사가 시작된 뒤에 실패하면 `backupdb` 가 실패로 끝나게 한다. 또는 백업 파일에 일부만 쓰인 키 항목이 남지 않게 한다.

**이슈 수행 이유**:

- `logpb_backup` 은 TDE 키 파일(`LOG_DBTDE_KEYS_VOLID`)을 백업할 때 `fileio_backup_volume` 의 오류를 모두 무시한다. 주석은 "keys file can be omitted" 이다(`log_page_buffer.c:8893-8900`).
- 그런데 `fileio_backup_volume` 은 페이지를 복사하기 전에 그 파일의 시작 헤더를 먼저 백업에 쓴다(`file_io_backup.c:2274-2282`).
- 그 뒤 페이지 복사나 reader task 생성(`fileio_start_backup_thread`)이 실패해도 백업은 계속된다. 그 결과 백업에는 헤더만 있고 페이지와 끝 표시가 없는 키 항목이 남는다.
- 이 결함은 원래 키 파일을 읽다가 오류가 나거나 사용자가 중단할 때 드러났다. PR #9305 이후에는 메모리 부족만으로도 드러난다. 이전에는 같은 상황에서 서버가 비정상 종료했다.

**영향**: 운영자는 `backupdb` 가 성공했다고 보고 그 백업에 의존한다. 그런데 나중에 `restoredb` 가 다음 항목을 읽다가 실패할 수 있다. 이것은 소스를 읽어 추론한 결과이고, 실제로 재현하지는 않았다. 복원이 필요한 시점에야 백업이 쓸모없다는 것을 알게 된다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

Epic [CBRD-29093](https://jira.cubrid.org/browse/CBRD-29093) 아래 Sub-task 다. PR [#9305](https://github.com/CUBRID/cubrid/pull/9305) (CBRD-29094) 의 self-review 에서 리뷰어 두 명이 각각 찾았다(리뷰 항목 M1). 라인은 develop `dd8965df30` 기준이다.

### 현재 동작

| 단계 | 위치 | 동작 |
|---|---|---|
| 1 | `log_page_buffer.c:8843-8900` (`logpb_backup`, Step 7) | 키 파일, 볼륨 정보 파일, 영구 볼륨을 차례로 `fileio_backup_volume` 으로 복사한다. 키 파일에서 난 오류는 무시한다. |
| 2 | `file_io_backup.c:2274-2282` (`fileio_backup_volume`) | 파일 시작 헤더(`FILEIO_BACKUP_FILE_START_PAGE_ID`)를 백업 버퍼에 쓴다. |
| 3 | `file_io_backup.c:2313` 이후 | reader task 를 시작하거나 직접 페이지를 복사한다. 여기서 실패하면 그 항목은 끝 표시 없이 끝난다. |

### 확인할 점

- 장애 주입 100103 은 마지막 reader task 할당을 실패시킨다. 이것으로는 이 경우를 재현할 수 없다. 키 파일 복사가 먼저 실패해서 무시되고, 백업은 그다음 볼륨 정보 파일에서 실패하기 때문이다.
- 재현 방법(제안, 미실행): debug 서버, 키 파일을 백업에 포함하는 설정, `backupdb -t 3` 을 쓴다.
  - gdb 에서 `fileio_start_backup_thread` 에 `session_p->dbfile.volid == -6` 조건으로 중단점을 건다.
  - 중단되면 `-3` 을 반환하게 한다.
  - `backupdb` 가 성공으로 끝나는지, 그 백업으로 `restoredb` 가 실패하는지 본다.

### 처리 후보 (ANALYSIS 에서 확정)

- 키 파일이 없거나 열 수 없을 때만 오류를 무시한다. 헤더를 쓴 뒤의 오류는 백업 실패로 처리한다.
- 또는 헤더를 쓰기 전에 reader task 와 필요한 자원을 모두 확보한다.

### 관련 이슈

- [CBRD-28534](https://jira.cubrid.org/browse/CBRD-28534) (Resolved): 같은 키 파일 백업 경로에서 mount 실패 시 fd 0 을 닫던 결함이다. 이 이슈는 mount 가 성공한 뒤 복사 도중의 실패를 다룬다.
- [CBRD-28533](https://jira.cubrid.org/browse/CBRD-28533) (Resolved): 다중 스레드 백업의 압축 실패 처리 결함이다.

### Acceptance Criteria

- 키 파일 복사가 헤더를 쓴 뒤에 실패하면 `backupdb` 가 실패로 끝난다. 또는 복원할 수 있는 백업만 남는다.
- 키 파일이 없는 데이터베이스의 백업 동작은 바뀌지 않는다.
- 재현 테스트가 있다.
- CUBRID GitHub Actions CI 가 통과한다.

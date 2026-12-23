# [Bug][VACUUM] first_log_pageid로 만든 DB가 첫 vacuum 전에 죽으면 재시작이 없는 로그 페이지 31을 읽다 FATAL로 끝난다

**한 줄 요약**: shell TC `cbrd_28971.sh` 의 간헐 실패를 조사하다 찾은 결함으로, 로그를 0이 아닌 페이지에서 시작하는 시험용 DB의 서버가 첫 vacuum 블록을 기록하기 전에 죽으면 재시작이 존재하지 않는 로그 페이지 31을 읽으려다 core를 남기고 끝난다.

## Issue Triage

**이슈 수행 목적**: `first_log_pageid` 로 만든 DB도 어느 시점에 서버가 죽든 재시작 복구가 끝나고 DB가 열리게 한다.

**이슈 수행 이유**: 서로 다른 PR의 CI run 4개에서 같은 위치, 같은 페이지 번호로 서버가 죽었다. 로컬 debug 빌드에서 vacuum master의 주기를 늘리면 3회 중 3회 재현된다. 초기값을 다룬 CBRD-29067 수정이 들어간 빌드에서도 재현된다.

**영향**: `first_log_pageid` 는 시험용 숨은 파라미터이므로 이 파라미터를 쓰는 개발자와 QA가 영향을 받는다. `cbrd_28971.sh` 가 가끔 실패해 관련 없는 PR의 `test_shell` 을 막는다. 한 번 실패한 DB는 다시 기동해도 같은 오류로 끝난다. 로그가 페이지 0에서 시작하는 일반 DB는 같은 조건에서 3회 모두 정상 기동했다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

[AI 작성] CI 로그 분석, 로컬 재현, 코드 확인을 AI가 수행하고 작성했다.

재시작 때 `vacuum_boot ()` 는 vacuum이 아직 처리하지 않은 로그 블록을 다시 찾는다. 이때 "마지막으로 처리한 블록"의 다음 블록부터 로그를 읽는데, 새 DB에서는 이 값이 실제 로그 시작 위치와 상관없이 0이다.

1. `createdb` 가 vacuum data의 첫 페이지를 만들 때 마지막 블록 번호를 0으로 기록한다([`vacuum_create_file_for_vacuum_data ()`, vacuum.c:5148](https://github.com/CUBRID/cubrid/blob/9c63c1786c5d0f3a98191eaa5bf4c2f4b5d7c528/src/query/vacuum.c#L5148)).
2. 서버가 첫 블록을 vacuum data에 기록하기 전에 죽으면, 재시작은 로그 헤더의 값(-1)과 vacuum data의 값(0) 중 큰 값인 0을 마지막 블록으로 정한다([`vacuum_data_load_and_recover ()`, vacuum.c:4942-4947](https://github.com/CUBRID/cubrid/blob/9c63c1786c5d0f3a98191eaa5bf4c2f4b5d7c528/src/query/vacuum.c#L4942-L4947)).
3. `vacuum_collect_dropped_files_in_log ()` 가 블록 1의 첫 페이지부터 로그를 앞으로 읽는다([vacuum.c:6284](https://github.com/CUBRID/cubrid/blob/9c63c1786c5d0f3a98191eaa5bf4c2f4b5d7c528/src/query/vacuum.c#L6284)). 블록 하나는 기본 31페이지이므로 그 페이지는 31이다.
4. 이 DB의 로그는 2147483648에서 시작하므로 페이지 31은 활성 로그에도 아카이브에도 없다. 오류 -97이 나고 `logpb_fatal_error ()` 로 서버가 끝난다.

3번의 함수는 CBRD-27966([#8534](https://github.com/CUBRID/cubrid/pull/8534))에서 추가되었다. 이 함수가 없던 이전 버전은 시험하지 않았다.

TC가 가끔만 실패하는 이유는 vacuum master와 서버 종료의 순서 때문이다. master는 기본 10ms마다 깨어나므로 대개 서버가 죽기 전에 블록을 기록한다. 로컬에서 기본 주기로 실행한 6회는 모두 마지막 블록이 69273671로 기록되어 정상 기동했다.

### CBRD-29067과의 관계

[CBRD-29067](https://jira.cubrid.org/browse/CBRD-29067)([#9353](https://github.com/CUBRID/cubrid/pull/9353))은 새 로그 헤더의 `vacuum_last_blockid` 초기값을 0에서 -1로 바꾸었다. `createdb` 가 vacuum data에 쓰는 0은 그대로여서 이 문제는 남아 있다.

### ANALYSIS에서 확인할 점

- 새 DB의 마지막 블록 초기값과 로그를 읽기 시작할 위치 중 어느 쪽을 실제 로그 시작 페이지에 맞출지 정해야 한다.
- 초기값을 -1로만 바꾸면 이 DB에서는 페이지 31 대신 페이지 0을 읽게 되므로, 그것만으로는 해결되지 않을 것으로 보인다(코드로만 추정했고 실행하지 않았다).

## Test Build

- 로컬 재현: `11.5.0.3677-c93445a` debug (develop `8b3df338a9` + 관련 없는 PR #9389, CBRD-29067 수정 포함)
- 코드 확인: develop `9c63c1786c`
- CI에서 확인한 가장 최근 실패: develop `683b9d6af7` 을 병합한 PR #7566 빌드 (CBRD-29067 수정 포함)

## Repro

debug 빌드에서 실행한다. vacuum master의 주기를 30초로 늘려 첫 블록이 기록되기 전에 서버를 죽인다.

1. `cubrid.conf` 의 `[common]` 에 다음을 넣는다.

```
first_log_pageid=2147483648
vacuum_master_interval_in_msecs=30000
checkpoint_interval=60min
auto_restart_server=no
```

2. DB를 만들고 행을 넣은 뒤, 30초가 지나기 전에 서버를 죽이고 다시 기동한다.

```
cubrid createdb --db-volume-size=20M --log-volume-size=20M testdb en_US.utf8
cubrid server start testdb
csql -u dba testdb -c "create table t1 (a int, b varchar(40))"
csql -u dba testdb -c "insert into t1 select rownum, 'x' from db_class a, db_class b, db_class c limit 3000"
kill -9 <testdb의 cub_server PID>
cubrid server start testdb
```

| `first_log_pageid` | `vacuum_master_interval_in_msecs` | 재시작 결과 |
|---|---|---|
| 2147483648 | 30000 | 3회 중 3회 실패 (페이지 31) |
| 2147483648 | 10 (기본값) | 6회 중 6회 성공 |
| 0 (기본값) | 30000 | 3회 중 3회 성공 |

## Expected Result

재시작 복구가 끝나고 DB가 열린다.

## Actual Result

두 번째 `cubrid server start` 가 실패하고 서버가 `logpb_fatal_error ()` 로 끝난다. CI에서는 core 파일도 남았다. 로컬에서 주기를 기본값으로 되돌려 두 번 더 기동해도 같은 오류로 끝난다.

```
vacuum_data_load_and_recover: set last_blockid = 0 to MAX(log_Gl.hdr.vacuum_last_blockid=-1, vacuum_Data.last_page->data->blockid=0)
ERROR CODE = -97   Internal error: unable to find log page 31 in log archives.
ERROR CODE = -644  LOG FATAL ERROR: vacuum_recover_lost_block_data

logpb_fatal_error
vacuum_recover_lost_block_data
vacuum_data_load_and_recover
vacuum_boot
boot_restart_server
```

첫 번째 줄은 `er_log_vacuum=-1` 일 때 서버 로그에 남는다.

## Additional Information

같은 TC, 같은 스택, 같은 페이지 31로 실패한 CI run은 다음과 같다. PR의 변경과는 관련이 없다.

| Run | PR | CBRD-29067 수정 |
|---|---|---|
| [50825371649](https://github.com/CUBRID/cubrid/actions/runs/50825371649) | [#9388](https://github.com/CUBRID/cubrid/pull/9388) | 없음 |
| [50913800561](https://github.com/CUBRID/cubrid/actions/runs/50913800561) | [#9389](https://github.com/CUBRID/cubrid/pull/9389) | 없음 |
| [51108225357](https://github.com/CUBRID/cubrid/actions/runs/51108225357) | [#9330](https://github.com/CUBRID/cubrid/pull/9330) | 있음 |
| [51275285284](https://github.com/CUBRID/cubrid/actions/runs/51275285284) | [#7566](https://github.com/CUBRID/cubrid/pull/7566) | 있음 |

- TC: `shell/_40_guava/cbrd_28971/cases/cbrd_28971.sh` ([cubrid-testcases-private-ex#5896](https://github.com/CUBRID/cubrid-testcases-private-ex/pull/5896)). TC가 검증하려는 [CBRD-28971](https://jira.cubrid.org/browse/CBRD-28971)의 동작과는 별개의 결함이다.
- [CBRD-28504](https://jira.cubrid.org/browse/CBRD-28504)도 `vacuum_recover_lost_block_data ()` 에서 FATAL로 끝나지만, 로그 끝보다 뒤의 페이지를 읽는 -81 오류로 원인이 다르다.

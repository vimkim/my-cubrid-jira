# [PGBUF] 사용자 lock timeout 설정이 내부 page latch의 대기 여부를 바꾸지 않게 두 정책을 분리한다

**한 줄 요약**: `lock_timeout`을 0으로 설정한 세션에서는 "반드시 기다려야 하는" 내부 page latch 요청까지 즉시 실패로 바뀌며, 2026-09-29 댓글에서 이 때문에 DROP TABLE 커밋 중 debug 서버가 abort하는 것이 확인되어 두 정책의 분리를 검토한다.

## Issue Triage

**이슈 수행 목적**: 사용자의 `lock_timeout`은 트랜잭션 lock 대기에만 적용하고, page latch를 기다릴지 즉시 포기할지는 그 페이지를 요청한 엔진 코드가 정하게 한다.

**이슈 수행 이유**: 페이지 버퍼는 호출부가 기다리겠다고 요청해도(`PGBUF_UNCONDITIONAL_LATCH`) 세션의 lock 대기 값이 0이면 기다리지 않는 요청으로 바꾼다. 실패를 처리할 수 없는 커밋 경로도 예외가 아니다. 지금은 문제가 드러난 호출부마다 예외를 넣고 있으며, 그런 곳이 이미 4곳이다. 댓글이 보고한 abort 지점 2곳에는 아직 예외가 없다.

**영향**: `lock_timeout` 0을 쓰는 세션이 다른 세션과 페이지에서 경합하면, DROP TABLE 커밋 중 debug 서버가 abort한다(댓글: 10/10회, 8/14회). 서버가 죽으면 다른 세션도 함께 끊긴다. release 빌드의 결과, 운영 발생 빈도, 데이터 영향은 확인되지 않았다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

### 서로 다른 두 가지 대기

| 구분 | 트랜잭션 lock | page latch |
|---|---|---|
| 보호 대상 | 테이블, 행 같은 논리 객체 | 메모리에 올라온 페이지의 내용 |
| 유지 시간 | 보통 트랜잭션이 끝날 때까지 | 페이지를 읽거나 고치는 짧은 시간 |
| 대기 정책을 정하는 주체 | 사용자(`lock_timeout`) | 페이지를 요청한 엔진 코드(conditional 또는 unconditional) |
| 얻지 못했을 때 | 사용자에게 오류를 돌려주고 문장을 되돌린다 | 호출부마다 다르다. 다른 페이지를 찾을 수도 있고, 실패하면 안 되는 곳도 있다 |

사용자가 `lock_timeout`을 0으로 설정하는 것은 "잠긴 행을 기다리지 않겠다"는 뜻이다. 커밋을 마무리하는 내부 페이지 접근까지 포기하겠다는 뜻으로 보기는 어렵다.

### 현재 두 정책이 섞이는 지점

줄 번호는 develop `ee957d8b6339` 기준이다. 소스에서 확인했으며 각 분기를 실행한 것은 아니다.

`pgbuf_find_current_wait_msecs`는 스레드에 임시로 지정한 값이 있으면 그 값을, 없으면 트랜잭션의 lock 대기 값(`LOG_TDES::wait_msecs`)을 읽는다([page_buffer.c 18342-18363](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/storage/page_buffer.c#L18342-L18363)). 다음 네 곳이 이 값으로 latch의 동작을 정한다.

| 지점 | 동작 |
|---|---|
| [pgbuf_fix_internal 2340-2350](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/storage/page_buffer.c#L2340-L2350) | 값이 `LK_ZERO_WAIT`(0) 또는 `LK_FORCE_ZERO_WAIT`(-2)이면 unconditional 요청을 conditional로 바꾼다. |
| [latch 거절 7343-7377](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/storage/page_buffer.c#L7343-L7377) | 0이면 `ER_LK_PAGE_TIMEOUT`(-76)을 설정한다. -2이면 오류 없이 실패만 돌려준다. |
| [pgbuf_timed_sleep 8107-8119](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/storage/page_buffer.c#L8107-L8119) | 0과 -2는 0ms, 그 밖의 값은 모두 별도 설정인 `page_latch_timeout_in_msecs`(기본 300초)만큼 기다린다. 시간이 다 되었을 때의 오류 종류도 이 값에 따라 달라진다. |
| [pgbuf_ordered_fix 13527-13542](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/storage/page_buffer.c#L13527-L13542) | 0과 -2이면 순서를 맞춰 다시 잡는 과정을 건너뛰고 실패를 돌려준다. |

양수 `lock_timeout`의 크기는 latch 대기 시간에 쓰이지 않는다. 문제의 중심은 0 값이 "기다릴지 말지"를 바꾸는 데 있다.

### 확인된 서버 abort

Il Han, Song이 CBRD-27486을 검증하다 발견해 2026-09-29 이 이슈에 [댓글](https://jira.cubrid.org/browse/CBRD-27356?focusedCommentId=4776561&page=com.atlassian.jira.plugin.system.issuetabpanels:comment-tabpanel#comment-4776561)로 남긴 결과다. CBRD-27486의 수정 전후 빌드에서 모두 발생하므로 그 수정과는 별개의 문제다.

1. 세션 A가 `lock_timeout` 0으로 DROP TABLE을 커밋한다.
2. 커밋 때 실행하는 postpone 작업이 unconditional로 페이지를 요청하지만, 0 값 때문에 conditional로 바뀐다.
3. 세션 B가 그 페이지를 쓰고 있으면 -76으로 거절된다.
4. 실패를 예상하지 않은 호출부가 `assert (false)`에 닿아 서버가 abort한다.

| abort 지점 | 실패했을 때의 코드 | release 빌드에서의 코드상 동작 |
|---|---|---|
| [vacuum_add_dropped_file, vacuum.c 6829-6835](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/query/vacuum.c#L6829-L6835) | 페이지가 NULL이면 `assert (false)` | `ER_FAILED`를 돌려준다 |
| [log_execute_run_postpone, log_manager.c 9166-9174](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/transaction/log_manager.c#L9166-L9174) | 오류이면 `assert (false)` | 미디어 복구가 필요할 수 있다는 `ER_LOG_MAYNEED_MEDIA_RECOVERY`를 돌려준다 |

두 지점은 `ee957d8b6339`와 `cb3ff81e08fd`(2026-12-22)에 모두 그대로 남아 있다. 이 빌드들에서 다시 실행하지는 않았다.

### 호출부별 예외로는 부족한 이유

`pgbuf_force_latch_wait`는 0과 -2를 잠시 무한 대기로 바꾸는 보완 함수다. 현재 다음 4곳이 쓴다.

| 호출부 | 추가한 이슈 |
|---|---|
| `disk_get_volheader_internal`, `disk_stab_cursor_fix` | [CBRD-27198](https://jira.cubrid.org/browse/CBRD-27198) |
| `oos_rv_reclaim_on_postpone` | [CBRD-26357](https://jira.cubrid.org/browse/CBRD-26357) |
| `btree_get_next_page` | [CBRD-28426](https://jira.cubrid.org/browse/CBRD-28426) |

문제가 드러날 때마다 한 곳씩 막는 방식이라, 새로 추가하는 커밋 경로도 같은 처리를 빠뜨릴 수 있다. 위의 abort 지점 2곳이 그 예다.

반대로 0 값의 효과를 모두 없앨 수도 없다. 다음 코드는 사용자 설정과 무관하게 `LK_FORCE_ZERO_WAIT`를 임시로 지정해, 일부러 기다리지 않는다.

- `bestspace::shard::L1_fix`, `heap_get_insert_location_with_lock` 등: 다른 스레드가 쓰는 페이지를 건너뛰고 다른 페이지에 삽입한다.
- `btree_set_error`: B-tree latch를 쥔 채 클래스 이름을 읽다가 서로 기다리는 상태를 피한다.

따라서 사용자가 정한 0과 엔진이 정한 -2를 구분해 다뤄야 한다.

## Test Build

| 구분 | 내용 |
|---|---|
| 댓글의 재현 빌드 | debug `11.5.0.2623-8787dec`(develop `e1c3db198`에 무관한 커밋 1개 추가), debug `099afcf`(CBRD-27486 수정 빌드) |
| 이번 소스 분석 | develop `ee957d8b6339d2fa2a641a089f873ec35f04a62e`. 재현을 실행하지 않았다. |
| 확인되지 않음 | release 빌드, 11.4 이하 버전 |

## Repro

댓글의 절차다. 128M DB에서 두 세션이 동시에 아래 SQL을 5회 반복한다. 세션 A만 먼저 `set transaction lock timeout 0;`을 실행하고 세션 B는 기본값을 쓴다. 테이블 이름은 세션과 회차마다 다르게 한다.

```sql
create table ta_a_1 (a int, b varchar(300));
insert into ta_a_1 select rownum, repeat('x', 300)
  from db_class a, db_class b, db_class c limit 60000;
create index i_ta_a_1 on ta_a_1 (a);
drop table ta_a_1;
```

## Expected Result

세션 A의 `lock_timeout`과 관계없이 커밋이 끝나고 서버가 계속 동작한다. 트랜잭션 lock이 충돌하면 지금처럼 기다리지 않고 바로 실패한다.

## Actual Result

| 조건 | 댓글에 보고된 결과 |
|---|---|
| A만 0, `8787dec` | 10/10회 서버 abort |
| A만 0, `099afcf` | 8/14회 서버 abort |
| 두 세션 모두 기본값 | 5/5회 이상 없음 |
| A만 0, INSERT만 반복 | abort 없이 세션 A만 -76으로 실패 |

## Options for Analysis

아래는 후보이며 합의된 설계가 아니다.

| 후보 | 기대 효과 | 한계와 위험 | ANALYSIS에서 확인할 것 |
|---|---|---|---|
| A. abort 지점 2곳에도 `pgbuf_force_latch_wait`를 적용한다 | 변경이 작고, 보고된 abort를 바로 막는다. | 정책은 여전히 섞여 있다. 같은 문제가 다른 호출부에 남을 수 있다. | 실패를 처리하지 못하는 unconditional 호출부가 더 있는지 |
| B. 사용자의 0은 lock에만 적용하고, latch는 호출부의 요청과 엔진이 정한 -2만 따른다 | 원인을 없애고 호출부별 예외를 줄인다. | 지금 -76으로 바로 실패하던 문장이 latch를 기다리게 된다. 숨어 있던 latch 교착이 300초 대기로 드러날 수 있다. | latch 획득 순서, 지금의 -76 실패에 기대는 코드와 테스트 |

보고된 abort를 빨리 막는 것이 우선이면 A가, 같은 종류의 결함이 반복되는 것을 막으려면 B가 유리하다. A를 먼저 적용하고 B를 이어서 하는 것도 가능하다. 실패를 처리하지 못하는 호출부가 2곳 외에 얼마나 더 있는지가 판단의 핵심 근거다.

## Acceptance Criteria

- [ ] 위 재현 절차에서 debug 서버가 abort하지 않는다. release 빌드의 결과도 기록한다.
- [ ] `lock_timeout` 0일 때 트랜잭션 lock 충돌은 지금처럼 즉시 실패한다.
- [ ] 엔진이 일부러 기다리지 않는 호출부의 동작이 유지된다.
- [ ] 선택한 범위와 이유, 남긴 호출부를 기록한다.

이 이슈는 `page_latch_timeout_in_msecs`의 기본값(300초)이나 대기 시간이 다 되었을 때의 오류 종류를 바꾸는 일을 전제로 하지 않는다. 필요하면 별도 이슈로 나눈다.

## Additional Information

- 상위 이슈: [CBRD-27193](https://jira.cubrid.org/browse/CBRD-27193)(page buffer EPIC)
- [CBRD-28171](https://jira.cubrid.org/browse/CBRD-28171)(해결됨): `lock_timeout` 0 세션의 latch 승격 실패가 debug 서버 abort로 이어진 다른 사례다. 추적 기록 누락을 고친 것으로, 위 두 지점과는 다르다.
- [CBRD-27486](https://jira.cubrid.org/browse/CBRD-27486)(수정됨): 병렬 실행 뒤 lock 대기 값이 잘못 남는 문제다. 이 이슈는 값이 올바르게 0일 때도 생기는 문제를 다룬다.

## Triage Request

보고된 abort가 최신 develop 소스에도 남아 있으므로, 이 이슈를 다시 검토해 ANALYSIS 진행 여부를 판단해 주기를 요청한다.

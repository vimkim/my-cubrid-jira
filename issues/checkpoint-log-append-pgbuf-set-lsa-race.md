# [Checkpoint] 로그를 붙인 뒤 페이지 LSA를 기록하기 전에 checkpoint가 지나가면, 장애 뒤 커밋된 변경이 사라질 위험이 있다 (미재현)

**한 줄 요약**: PR [#9341](https://github.com/CUBRID/cubrid/pull/9341)(CBRD-28527)을 리뷰하다 소스에서 찾은 develop 기존 위험으로, writer가 로그 레코드를 붙이고 페이지에 LSA를 기록하기까지의 짧은 구간에 checkpoint가 그 페이지를 깨끗하다고 보고 건너뛰는 문제를 다룬다. 아직 재현하지 않았다.

## Issue Triage

**이슈 수행 목적**: checkpoint가 끝났을 때 redo 시작점이, 로그에는 있지만 디스크에는 없는 가장 오래된 페이지 변경보다 뒤에 있지 않게 한다.

**이슈 수행 이유**: 로그 레코드를 붙이는 단계와 페이지의 `oldest_unflush_lsa`를 기록하는 단계가 나뉘어 있고, 둘을 함께 보호하는 잠금이 없다. UPDATE와 DELETE의 힙 경로는 로그를 먼저 쓰고 페이지를 나중에 고치므로, 그 사이 페이지에는 dirty 표시가 없다. 이때 checkpoint가 시작되어 그 페이지를 검사하면 건너뛴다. 이 순서를 막는 코드를 찾지 못했다.

**영향**: 아래 조건이 모두 겹치면 checkpoint 전에 로그에 기록되고 커밋된 변경이 재시작 뒤 사라질 수 있다(데이터 유실). **미재현이며 소스 분석으로만 확인했다.** 실제 유실, 발생 빈도, 구간의 길이는 측정하지 않았다. 구간은 보통 매우 짧아 자연 발생 가능성은 낮아 보인다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 먼저 아래 제안 절차로 재현 여부를 판정한다.

---

## Description

### 문제가 생기는 순서

checkpoint는 dirty 페이지를 디스크에 쓰고, 재시작 복구가 로그를 다시 적용하기 시작할 위치(redo 시작점)를 기록한다. 따라서 "checkpoint가 못 본 변경"은 redo 시작점보다 앞에 있으면 안 된다. 다음 순서에서는 이 조건이 깨진다.

```
writer (페이지 P의 WRITE latch 보유)             checkpoint
로그 레코드 L1을 붙인다
(prior_lsa_mutex 해제)
                                                 LOG_START_CHKPT를 붙인다: C1 > L1
                                                 P 검사: dirty 아님 -> 건너뜀
P에 LSA L1을 기록한다 (oldest_unflush_lsa = L1)
P를 고치고 dirty로 표시한다, 커밋한다
                                                 redo 시작점 = C1 을 기록하고 끝난다
P를 디스크에 쓰기 전에 서버가 죽는다
재시작: redo가 C1부터 시작하므로 L1을 적용하지 않는다
```

### 소스 근거

줄 번호는 develop `ee957d8b6339` 기준이다. `cb3ff81e08fd`(2026-12-22)에도 로그 추가와 LSA 기록의 순서, checkpoint의 dirty 검사가 같은 구조로 남아 있다.

| 단계 | 확인한 동작 | 위치 |
|---|---|---|
| 로그 추가와 LSA 기록이 분리됨 | `prior_lsa_next_record`가 돌아온 뒤 별도로 `pgbuf_set_lsa`를 부른다. undo, redo 전용 함수도 같다. | [log_manager.c 2432-2442](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/transaction/log_manager.c#L2432-L2442) |
| 구간 안에 대기가 있음 | mutex를 푼 뒤 LSA를 돌려주기 전에, prior list가 로그 버퍼 크기 이상이면 1ms 잠든다. | [log_append.cpp 1580-1584](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/transaction/log_append.cpp#L1580-L1584), [1599-1611](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/transaction/log_append.cpp#L1599-L1611) |
| 로그가 페이지 수정보다 먼저임 | `heap_update_home`은 로그를 쓴 뒤 `heap_update_physical`에서 페이지를 고치고 dirty로 표시한다. `heap_delete_home`도 같은 순서다. | [heap_file.c 32617](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/storage/heap_file.c#L32617), [32639](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/storage/heap_file.c#L32639), [31541-31562](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/storage/heap_file.c#L31541-L31562) |
| checkpoint가 건너뜀 | 수집 루프는 BCB(버퍼 제어 블록) mutex만 잡고, dirty가 아니면 넘어간다. 페이지의 WRITE latch는 보지 않는다. | [page_buffer.c 4824-4834](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/storage/page_buffer.c#L4824-L4834) |
| redo 시작점이 L1을 넘음 | flush하지 못한 페이지가 없으면 redo 시작점은 `LOG_START_CHKPT`의 LSA가 된다. | [log_page_buffer.c 7546](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/transaction/log_page_buffer.c#L7546), [7590-7593](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/transaction/log_page_buffer.c#L7590-L7593) |

힙 INSERT는 이 순서에 해당하지 않는 것으로 보인다. `spage_insert_data`가 로그보다 먼저 페이지를 dirty로 표시하므로([slotted_page.c 2081](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/storage/slotted_page.c#L2081)), checkpoint가 페이지를 수집하고 WRITE latch가 풀리기를 기다린다. B-tree 등 다른 호출부의 순서는 조사하지 않았다.

### 유실에 필요한 조건

1. L1이 `LOG_START_CHKPT`보다 앞에 붙는다.
2. 로그를 붙일 때 페이지가 dirty가 아니다.
3. checkpoint가 시작 레코드를 붙이고 로그를 flush한 뒤 그 페이지를 검사할 때까지 writer가 이 구간에 머문다.
4. 다른 페이지 때문에 redo 시작점이 L1 이전으로 내려가지 않는다.
5. checkpoint가 끝난 뒤, 그 페이지가 디스크에 쓰이기 전에 서버가 죽는다.

### 이미 있는 진단

같은 상태를 사후에 알리는 검사가 두 곳에 있다. 둘 다 `ER_LOG_CHECKPOINT_SKIP_INVALID_PAGE`(-1084)를 기록하고 debug 빌드에서는 assert로 멈춘다. 유실을 막지는 않는다.

- `pgbuf_set_lsa`: 기록하려는 LSA가 이미 끝난 checkpoint의 redo 시작점보다 앞이면 알린다([page_buffer.c 5720-5743](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/storage/page_buffer.c#L5720-L5743)).
- 다음 checkpoint의 수집 루프: 페이지의 `oldest_unflush_lsa`가 이전 redo 시작점보다 앞이면 알린다([page_buffer.c 4836-4848](https://github.com/CUBRID/cubrid/blob/ee957d8b6339d2fa2a641a089f873ec35f04a62e/src/storage/page_buffer.c#L4836-L4848)).

[CBRD-22859](https://jira.cubrid.org/browse/CBRD-22859)(2019년, 10.2 debug, Valgrind)는 두 번째 검사에서 서버가 멈춘 사례다. 당시 값은 `oldest_unflush_lsa` 10854|10184, 이전 redo 시작점 10854|10240이었다. 변경이 redo 시작점 바로 앞에 있다는 점이 위 순서와 들어맞는다. 그 이슈는 9회 재시험에서 재현되지 않아 원인을 모른 채 종료되었다. **같은 원인인지는 확인하지 않았다.**

### 확인한 것과 확인하지 않은 것

| 구분 | 내용 |
|---|---|
| 소스에서 확인 | 위 표의 호출 순서, dirty 검사, redo 시작점 계산, 사후 진단 |
| 코드 대조만 함 | `release/10.2`, `11.0`, `11.2`, `11.3`, `11.4` 브랜치의 `log_append_undoredo_crumbs`와 `pgbuf_flush_checkpoint`에도 같은 순서와 검사가 있다. 이 버전들의 영향은 판정하지 않았다. |
| 확인하지 않음 | 실제 재현과 데이터 유실, 구간의 길이와 발생 빈도, 힙 이외의 호출부, HA 영향, CBRD-22859와의 관계 |

## Test Build

실행한 빌드가 없다. 위 내용은 develop `ee957d8b6339d2fa2a641a089f873ec35f04a62e`의 소스 분석 결과다.

## Repro

**제안 절차이며 실행하지 않았다.** release 계열 빌드에서 gdb로 writer 스레드 하나만 멈춰(non-stop 모드) 구간을 넓힌다.

1. 테이블 `t`에 한 행을 넣고 커밋한 뒤 checkpoint를 실행해 그 힙 페이지를 dirty가 아닌 상태로 만든다.
2. 세션 A에서 그 행을 UPDATE한다. `log_append_undoredo_crumbs`에서 `prior_lsa_next_record`가 돌아온 직후, `pgbuf_set_lsa`를 부르기 전에 A의 스레드를 멈춘다.
3. checkpoint를 실행하고, 페이지 수집이 끝난 뒤 A를 재개해 커밋한다. checkpoint가 완료되었는지 확인한다.
4. 그 힙 페이지가 디스크에 쓰이기 전에 서버를 `kill -9`로 종료하고 재시작해 행을 조회한다.
5. 대조군으로 2번의 멈춤 없이 같은 절차를 실행한다.

debug 빌드에서는 checkpoint가 완전히 끝난 뒤 A를 재개하면 `pgbuf_set_lsa`의 assert에서 멈출 것으로 예상한다. 이 결과만으로도 순서가 실제로 가능한지 판정할 수 있다.

## Expected Result

재시작 뒤 커밋된 UPDATE 값이 조회된다.

## Actual Result

실행하지 않았다. 소스대로라면 UPDATE 이전 값이 조회될 것으로 예상한다.

## Additional Information

모두 checkpoint의 redo 시작점이 미반영 변경을 넘는 문제지만, 아래 이슈는 페이지 쓰기(flush)와 겹치는 경우다. 이 이슈는 쓰기 실패나 진행 중인 쓰기가 없어도 성립한다.

- [CBRD-28527](https://jira.cubrid.org/browse/CBRD-28527): checkpoint가 쓰는 중인 페이지를 건너뛴다. PR #9341의 수정은 flush 구간만 다루므로 이 순서를 막지 않는다.
- [CBRD-28526](https://jira.cubrid.org/browse/CBRD-28526): checkpoint가 기다린 쓰기의 실패를 성공으로 센다.
- [CBRD-28528](https://jira.cubrid.org/browse/CBRD-28528): 쓰기 실패 뒤의 LSA 복원과 `pgbuf_set_lsa`가 겹친다.

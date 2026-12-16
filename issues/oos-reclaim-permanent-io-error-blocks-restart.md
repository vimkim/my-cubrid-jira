# [OOS] 커밋된 OOS 회수가 영구 I/O 오류를 만나면 재시작할 때마다 서버가 멈춰 DB를 열 수 없다

**한 줄 요약**: PR #7990(OOS) 최종 리뷰에서 나온 문제([CBRD-28276](https://jira.cubrid.org/browse/CBRD-28276) 체크리스트 3번)로, 읽을 수 없는 OOS 페이지 하나 때문에 DB를 열지 못하는 상황에서 빠져나갈 방법을 정하는 후속 이슈다.

## Issue Triage

**이슈 수행 목적**: 지울 예정이던 OOS 페이지를 읽을 수 없어도 운영자가 DB를 열 수 있게 하고, 회수하지 못한 범위를 알 수 있게 한다.

**이슈 수행 이유**: 커밋된 OOS 회수가 실패하면 서버는 의도적으로 멈추고, 재시작 복구가 같은 회수를 다시 실행한다. 오류가 일시적이면 재시작으로 해결되지만, 매체 오류처럼 계속되는 오류면 복구가 매번 같은 곳에서 멈춘다. CBRD-28276을 처리한 PR #9124는 vacuum 재시도 간격만 다루고 이 항목은 별도 결정으로 남겼다.

**영향**: 해당 DB는 백업 복구나 로그 조작 없이는 열 수 없다. 읽지 못한 페이지는 이미 삭제가 확정된 값이므로, 잃어도 되는 데이터 때문에 DB 전체를 쓰지 못하게 된다. 코드로 확인한 위험이며 재현하지 않았다. 발생 빈도는 알 수 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## Description

OOS(큰 컬럼 값을 행 밖에 저장하는 방식) 값을 지우는 트랜잭션은 회수할 값의 목록을 로그에 남기고, 커밋한 뒤 [`oos_rv_reclaim_on_postpone()`](https://github.com/CUBRID/cubrid/blob/9a89dff14a51cddbeb8e0589a907d3e6289673dd/src/storage/oos_file.cpp#L5105)으로 값을 지운다. 이 함수는 오류를 두 가지로 나눈다.

| 오류 | 처리 |
|---|---|
| `ER_HEAP_OOS_CORRUPTED_RECORD`, `ER_HEAP_OOS_INVALID_ARGUMENT` | 오류 로그에 남기고 건너뛴다. 그 값의 공간은 회수하지 못한다 ([`oos_reclaim_skip_if_permanent()`](https://github.com/CUBRID/cubrid/blob/9a89dff14a51cddbeb8e0589a907d3e6289673dd/src/storage/oos_file.cpp#L5004)) |
| 그 밖의 모든 오류 | 서버를 멈춘다 ([`oos_reclaim_fail_stop()`](https://github.com/CUBRID/cubrid/blob/9a89dff14a51cddbeb8e0589a907d3e6289673dd/src/storage/oos_file.cpp#L4966)) |

디스크 읽기 오류는 두 번째에 속한다. 서버가 멈추면 회수가 완료로 기록되지 않으므로, 재시작할 때 [`log_recovery_finish_all_postpone()`](https://github.com/CUBRID/cubrid/blob/9a89dff14a51cddbeb8e0589a907d3e6289673dd/src/transaction/log_recovery.c#L5038)이 같은 회수를 다시 실행한다. 오류가 계속되면 복구가 끝나지 않는다.

첫 번째 오류를 건너뛰는 이유도 코드 주석에 같은 논리로 적혀 있다. 다시 실행해도 같은 오류가 나면 DB가 열리지 않으므로, 공간을 회수하지 못하더라도 남겨 둔다는 것이다. 계속되는 I/O 오류는 이 기준에 해당하지만 지금은 구분하지 않는다.

ANALYSIS에서 정할 것은 다음과 같다.

- 정확성과 가용성 가운데 무엇을 우선할지. 건너뛰면 공간이 새고, 멈추면 DB를 열 수 없다.
- 검토할 후보. 하나는 재시작 복구 중의 페이지 읽기 오류를 건너뛸 수 있는 오류로 분류하는 것이다. 다른 하나는 운영자가 명시적으로 켜는 파라미터나 비상 도구를 두는 것이다.
- 일시적 I/O 오류와 계속되는 오류를 구분할 수 있는지.

vacuum 블록의 재시도 간격(CBRD-28276), 실패한 heap만 다시 처리하는 작업([CBRD-28819](https://jira.cubrid.org/browse/CBRD-28819)), 회수 경로의 TC 추가([CBRD-28820](https://jira.cubrid.org/browse/CBRD-28820))는 이 이슈에서 다루지 않는다.

## Test Build

실행한 재현은 없다. develop `9a89dff14a` 의 소스를 확인했다.

## Repro

아래는 실행하지 않은 검증 제안이다.

1. OOS 값이 있는 행을 지우고 커밋한다.
2. 회수가 OOS 페이지를 읽을 때 I/O 오류가 나도록 fault injection을 건다.
3. 서버가 멈춘 뒤 오류를 유지한 채 재시작한다.

## Expected Result

정해진 방법으로 DB를 열 수 있고, 회수하지 못한 OOS 값의 위치가 오류 로그에 남는다.

## Actual Result

코드에 따르면 재시작할 때마다 같은 회수에서 서버가 멈춘다.

## Additional Information

- 상위 이슈: [CBRD-26978](https://jira.cubrid.org/browse/CBRD-26978)
- 분리 원본: [CBRD-28276](https://jira.cubrid.org/browse/CBRD-28276) 체크리스트 3번, [PR #9124](https://github.com/CUBRID/cubrid/pull/9124)의 범위 밖 항목
- 관련 결정: [CBRD-28521](https://jira.cubrid.org/browse/CBRD-28521)은 일시적 오류(-1123)에서 서버를 멈추는 동작을 By Design으로 유지했다. 재시작 복구가 회수를 끝내기 때문이다. 이 이슈는 재시작해도 오류가 계속되어 그 근거가 성립하지 않는 경우를 다룬다.

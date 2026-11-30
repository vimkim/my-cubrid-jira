CBRD-28377(PR #8757, develop `26c69b7c69`)이 머지되어, OOS-CONTEXT §4 "Reclaim error policy"와 OOS-ADR-0008 decision 3의 문구 개정이 필요합니다.

- 현재 문구: vacuum의 notification consumer는 `ER_INTERRUPTED` 에서만 log block을 미완료로 남긴다.
- 실제 동작: 다음 세 경우에 블록을 미완료로 남기고, vacuum이 블록을 다시 처리합니다.
    - 종료 인터럽트(`ER_INTERRUPTED`)
    - OOS 파일 조회 실패(CBRD-27933, `ER_VACUUM_OOS_LOOKUP_DEFERRED`)
    - 회수 중 page latch·빈 버퍼 대기 시간 초과 또는 메모리 할당 실패(CBRD-28377, `ER_VACUUM_OOS_RECLAIM_DEFERRED`, -1425)
- 세 경우 모두 사양이 이미 `ER_INTERRUPTED` 에 인정한 성질에 기댑니다. 블록을 다시 처리하고, 회수기는 남은 prefix를 끝까지 지웁니다. 새 오류들은 chunk 삭제를 로그에 남기기 전에만 생깁니다.

제안 문구:

> Vacuum's notification consumer follows the same rule, except that it leaves the log block unfinished, so vacuum processes it again, on a shutdown interruption (`ER_INTERRUPTED`), on a failed OOS file lookup (CBRD-27933), and on a timed-out page latch or free-buffer wait or a failed allocation in the reclaim (CBRD-28377). These errors arise only before a chunk delete is logged.

커밋 postpone 경로(`oos_rv_reclaim_on_postpone ()`)는 바뀌지 않았고 fail-stop을 유지합니다. 이 경로의 정책은 [CBRD-28521](https://jira.cubrid.org/browse/CBRD-28521)에서 다룹니다.

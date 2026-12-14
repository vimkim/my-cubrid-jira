[post-merge-followups] CUBRID/cubrid#9033

CUBRID/cubrid#9033 강제 머지 시 GitHub `@mhoh3963` 자동 확인이 남긴 후속 확인 사항을 기록합니다.

- 원 댓글: https://github.com/CUBRID/cubrid/pull/9033#issuecomment-7553239869

- [verify] 워커 스레드마다 record 스크래치 16KB와 payload 스크래치(최대 64KB)가 스레드 종료 때까지 남으므로, 스레드 수가 많은 환경에서 서버 상주 메모리 추이를 확인해 달라는 요청입니다.\
  → 처리: 후속 work-tracker 등록 예정(개인 추적 항목, 확인 결과는 이 이슈에 댓글로 남김)
- [verify] `oos_insert_record_in_fixed_page()` 가 스택에 16KB(`stack_block<IO_MAX_PAGE_SIZE>`)를 더 쓰므로, FK cascade와 트리거가 중첩된 깊은 경로에서 스택 여유를 확인해 달라는 요청입니다.\
  → 처리: 후속 work-tracker 등록 예정(개인 추적 항목, 확인 결과는 이 이슈에 댓글로 남김)
- [info] 강제 머지 요청 댓글의 실패 목록에서 `sql/_13_issues/_26_2h/cbrd_28565.sql`, sql_by_cci의 `_014_repeat.sql`, `_015_substring_index.sql` 이 빠졌습니다. PR #9043 실행(run 48238739422)에서도 실패하는 develop 문제로 확인되었습니다.\
  → 처리: record-only

QA 문의(2026-12-11, cbrd_28399 NOK)에 대한 답은 별도 댓글로 남깁니다.

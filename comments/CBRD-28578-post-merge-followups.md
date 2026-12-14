[post-merge-followups] CUBRID/cubrid#8903

CUBRID/cubrid#8903 강제 머지 시 GitHub `@mhoh3963` 자동 확인이 남긴 후속 확인 사항을 기록합니다.

- 원 댓글: https://github.com/CUBRID/cubrid/pull/8903#issuecomment-7549562556

- [verify] `sql_by_cci` shard 09(run 47474747819)의 실패 12건(cbrd_27929~cbrd_28205, cbrd_28520)은 cbrd_27929 직후 `LOG FATAL ERROR: log_archive_active_log` 로 서버가 종료되며 생긴 연쇄 실패라 PR과 무관하다고 판단했습니다. 머지 후 develop 실행에서 재발하는지 확인이 필요합니다.\
  → 처리: 확인 결과: develop 재발 없음 (run 48513700992 cbrd_27929 단독 NOK, FATAL 로그 0건; diff 미보존). 머지 뒤 develop 정기 실행 run 48513700992(2026-12-10, develop `749cf28b9d`, sql shard 09)에서 `cbrd_27929.sql` 이 한 번 NOK였지만, 작업 로그 전체에 `LOG FATAL` 과 `log_archive_active_log` 가 없고 바로 뒤 케이스들은 통과해 서버가 계속 동작했습니다. #8903 실행처럼 서버가 끝나며 뒤 케이스가 연쇄로 실패한 양상이 아닙니다. 그 밖의 develop 정기 실행 120회와 2026-12-14 실행은 모두 통과했습니다. record-only

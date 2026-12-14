[post-merge-followups] CUBRID/cubrid#8903

CUBRID/cubrid#8903 강제 머지 시 GitHub `@mhoh3963` 자동 확인이 남긴 후속 확인 사항을 기록합니다.

- 원 댓글: https://github.com/CUBRID/cubrid/pull/8903#issuecomment-7549562556

- [verify] `sql_by_cci` shard 09(run 47474747819)의 실패 12건(cbrd_27929~cbrd_28205, cbrd_28520)은 cbrd_27929 직후 `LOG FATAL ERROR: log_archive_active_log` 로 서버가 종료되며 생긴 연쇄 실패라 PR과 무관하다고 판단했습니다. 머지 후 develop 실행에서 재발하는지 확인이 필요합니다.\
  → 처리: 후속 work-tracker 등록 예정(개인 추적 항목, 확인 결과는 이 이슈에 댓글로 남김). 확인 결과(일부): 머지 뒤 develop 정기 실행 run 48513700992(2026-12-10, develop `749cf28b9d`)에서 `cbrd_27929.sql` 이 FAIL했습니다. 같은 FATAL인지는 아직 분석하지 않았습니다.

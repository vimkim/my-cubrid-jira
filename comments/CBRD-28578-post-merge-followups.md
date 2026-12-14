[post-merge-followups] CUBRID/cubrid#8903

CUBRID/cubrid#8903 강제 머지 시 GitHub `@mhoh3963` 자동 확인이 남긴 후속 확인 사항을 기록합니다.

- 원 댓글: https://github.com/CUBRID/cubrid/pull/8903#issuecomment-7549562556

- [verify] `sql_by_cci` shard 09(run 47474747819)의 실패 12건(cbrd_27929~cbrd_28205, cbrd_28520)은 cbrd_27929 직후 `LOG FATAL ERROR: log_archive_active_log` 로 서버가 종료되며 생긴 연쇄 실패라 PR과 무관하다고 판단했습니다. 머지 후 develop 실행에서 재발하는지 확인이 필요합니다.\
  → 처리: 확인 결과: develop 재발 없음. run 48513700992(2026-12-10, develop `749cf28b9d`) sql shard 09 job 149041189772 로그에 `LOG FATAL`·`log_archive_active_log` 0건이고, `cbrd_27929` 는 단독 NOK(596/664)였으며 뒤 케이스는 정상 통과했습니다. 14일간 debug PASS 841 / FAIL 6, 다른 develop dispatch 실행 120회 PASS, 12/14 실행 모두 PASS. NOK diff는 보존되지 않았습니다. 추가 조치 없음.

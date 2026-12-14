[post-merge-followups] CUBRID/cubrid#8895

CUBRID/cubrid#8895 강제 머지 시 GitHub `@mhoh3963` 자동 확인이 남긴 후속 확인 사항을 기록합니다.

- 원 댓글: https://github.com/CUBRID/cubrid/pull/8895#issuecomment-7553482370

- [defect] Release + `-DUNIT_TEST_OOS=ON` 빌드가 `unit_tests/oos/sql/test_oos_sql_ownership.cpp:145` 의 `-Werror=format` 으로 실패합니다(hornetmj 리뷰). `%d` 에 `LOG_LSA::offset`(`int64_t : 16` 비트 필드)을 넘기는 줄이 develop에 그대로 있습니다. 로컬 GCC 11.5에서는 경고가 재현되지 않아 컴파일러에 따라 다른 것으로 보입니다.\
  → 처리: 기존 이슈 CBRD-28818 연결. 같은 종류(OOS 단위 테스트 경고로 Release 빌드 실패)라 CBRD-28818에 범위 추가를 제안하는 댓글을 남깁니다(초안 `CBRD-28818-add-test-oos-sql-ownership-format.md`).
- [defect] gha-ci sql 실행의 `cbrd_26659_oos_fk_actions.sql` 에서 서버 assert(`page_buffer.c:2633` `fetch_mode != NEW_PAGE || pgbuf_is_lsa_temporary (pgptr)`)가 났습니다(run 46882227666, develop `fc874e82ad` 기준). develop의 간헐 결함으로 추적이 필요합니다.\
  → 처리: 확인 결과: 같은 assert를 CBRD-28578(PR #8903, 2026-12-09 머지)이 고친 것으로 봅니다. gha-ci 기록(2026-11-30~12-14)에서 이 TC는 1287회 중 FAIL 7회이고, 마지막 FAIL은 PR #8903 머지 전인 2026-12-07(run 47806017580)입니다. record-only

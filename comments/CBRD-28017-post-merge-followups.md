[post-merge-followups] CUBRID/cubrid#8837

CUBRID/cubrid#8837 강제 머지 시 GitHub `@mhoh3963` 자동 확인이 남긴 후속 확인 사항을 기록합니다.

- 원 댓글: https://github.com/CUBRID/cubrid/pull/8837#issuecomment-7694664208

- [doc] 의도된 동작 변화: 헤더 latch timeout(특히 `lock_timeout = 0` 세션)이나 인터럽트에서 OOS INSERT가 새 페이지 할당으로 넘어가지 않고 오류로 끝납니다.\
  → 처리: record-only. 11.5 릴리스 노트 후보로 기록합니다.
- [info] 승인 뒤 develop 병합(6f8858a4e)의 22줄 변경은 같은 내용의 +/- 쌍(diff 정렬 차이)이라 재승인 없이 진행했습니다.\
  → 처리: record-only
- [verify] 새 unit test(`test_oos_growth_sweep` 헤더 fix 실패 주입 5건)는 gha-ci에서 돌지 않으므로 `-DUNIT_TEST_OOS=ON` 빌드에서 확인이 필요합니다.\
  → 처리: 후속 work-tracker 등록 예정(개인 추적 항목, 확인 결과는 이 이슈에 댓글로 남김). develop에서 OOS ctest 전체를 한 번 돌려 CBRD-28273, CBRD-28614, CBRD-28022의 같은 요청도 함께 확인합니다.

[post-merge-followups] CUBRID/cubrid#8964

CUBRID/cubrid#8964 강제 머지 시 GitHub `@mhoh3963` 자동 확인이 남긴 후속 확인 사항을 기록합니다.

- 원 댓글: https://github.com/CUBRID/cubrid/pull/8964#issuecomment-7553258191

- [verify] 래치를 놓은 사이 home 페이지가 해제 후 다른 heap 파일 페이지로 재할당되면 다시 fix할 때 PAGE_HEAP 확인만으로는 구분되지 않습니다(`vacuum_heap_commit_oos_sysop`, 기존 `was_interrupted` 첫 fix와 같은 수준의 한계). 머지 후 vacuum/OOS 관련 TC와 debug assert(`vacuum.c:1916`, `:1933`) 발생 여부를 확인해 달라는 요청입니다.\
  → 처리: 후속 work-tracker 등록 예정(개인 추적 항목, 확인 결과는 이 이슈에 댓글로 남김)
- [info] 추가된 검증은 OOS 단위 테스트(ctest)뿐이며 gha-ci sql/shell 스위트에서는 돌지 않아, 단위 테스트 통과는 작성자 실행 결과에 의존합니다.\
  → 처리: record-only. develop OOS ctest 전체 재확인(CBRD-28017 댓글의 후속 항목)에 함께 포함합니다.

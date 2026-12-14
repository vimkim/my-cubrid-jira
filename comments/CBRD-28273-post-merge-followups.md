[post-merge-followups] CUBRID/cubrid#8953

CUBRID/cubrid#8953 강제 머지 시 GitHub `@mhoh3963` 자동 확인이 남긴 후속 확인 사항을 기록합니다.

- 원 댓글: https://github.com/CUBRID/cubrid/pull/8953#issuecomment-7549555246

- [verify] 추가된 ctest는 PR CI에서 돌지 않아 작성자 로컬 결과(debug, `ctest -R serial` 통과)에만 근거합니다. 당시 develop의 OOS unit 빌드가 깨져 있어 PR #8895 머지 후 전체 OOS ctest 재확인이 필요합니다.\
  → 처리: 확인 결과(간접): 2026-12-10 PR #9040 브랜치(develop `dd84074ab8` 위, PR #8895 포함)에서 OOS ctest 22/22가 통과했습니다(로컬 실행). develop 자체 결과는 아니므로 후속 work-tracker 등록 예정(개인 추적 항목, 확인 결과는 이 이슈에 댓글로 남김).

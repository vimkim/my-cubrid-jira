[post-merge-followups] CUBRID/cubrid#8956

CUBRID/cubrid#8956 강제 머지 전 GitHub `@mhoh3963` 이 develop 충돌 해결 커밋을 올리며 남긴 후속 확인 요청을 기록합니다.

- 원 댓글: https://github.com/CUBRID/cubrid/pull/8956#issuecomment-7569708012

- [verify] develop 병합 커밋 f2e07a474로 `heap_oos_finalize_record ()` 의 충돌을 해소했습니다(PR #9033의 `reused` 표시 방식에 맞춤). OOS 단위 테스트는 CI가 돌리지 않으니 로컬 `ctest` 로 한 번 확인해 달라는 요청입니다.\
  → 처리: 확인 결과(간접): 2026-12-10 PR #9040 브랜치(develop `dd84074ab8` 위, 이 PR 포함)에서 OOS ctest 22/22가 통과했습니다(로컬 실행). develop 자체 결과는 아니므로 후속 work-tracker 등록 예정(개인 추적 항목, 확인 결과는 이 이슈에 댓글로 남김).

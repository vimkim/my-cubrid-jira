[post-merge-followups] CUBRID/cubrid#8754

CUBRID/cubrid#8754 강제 머지 시 GitHub `@mhoh3963` 자동 확인이 남긴 후속 확인 사항을 기록합니다.

- 원 댓글: https://github.com/CUBRID/cubrid/pull/8754#issuecomment-7555259054

- [review_followup] H2SU 님 리뷰(64edeb1904)의 비차단 의견: best[] 중복 기록과 Phase B 바쁜 후보 미기록, claim 뒤 롤백 시 hint 소실 주석, 낡은 '공개는 unfix 뒤' 주석, 0 공간 공개, publisher 소멸자의 `er_set` 덮어쓰기. 작성자가 후속에서 고치기로 답했습니다([리뷰](https://github.com/CUBRID/cubrid/pull/8754#pullrequestreview-6188127022), [답글](https://github.com/CUBRID/cubrid/pull/8754#issuecomment-7542938097)). develop `0e61c6cdb8` 에 그대로 남아 있습니다(코드 확인).\
  → 처리: 신규 이슈 [CBRD-28911](https://jira.cubrid.org/browse/CBRD-28911)(CBRD-26978 하위, Relates CBRD-28378, CBRD-27213). 신규 이슈는 publisher와 주석 관련 4건(낡은 주석 두 건, 0 공간 공개, `er_set` 덮어쓰기)만 다루고, best[]·hash 관련 3건(best[] 중복, Phase B 바쁜 후보, 롤백 시 hint 소실)은 CBRD-27213에서 처리합니다.

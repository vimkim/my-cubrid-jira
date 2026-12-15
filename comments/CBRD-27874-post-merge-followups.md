[post-merge-followups] CUBRID/cubrid#8838

CUBRID/cubrid#8838 강제 머지 시 GitHub `@mhoh3963` 자동 확인이 남긴 후속 확인 사항을 기록합니다.

- 원 댓글: https://github.com/CUBRID/cubrid/pull/8838#issuecomment-7554335376

- [defect] PR 범위 밖으로 남긴 midxkey 크기 `int` 합산 overflow는 별도 이슈로 추적이 필요합니다. `heap_attrinfo_generate_key()` 와 `heap_attrvalue_get_key()` 가 OOS 값 길이를 `int midxkey_size` 에 overflow 검사 없이 더하는 것을 develop `0e61c6cdb8` 에서 확인했습니다(재현하지 않음).\
  → 처리: 신규 이슈 [CBRD-28910](https://jira.cubrid.org/browse/CBRD-28910)(CBRD-26978 하위, Relates CBRD-27874). 중복 이슈는 찾지 못했습니다.

참고: 이 이슈는 PR #8838이 2026-12-09에 머지된 뒤에도 Open 상태입니다. triage가 필요합니다.

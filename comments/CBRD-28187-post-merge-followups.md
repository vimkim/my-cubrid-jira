[post-merge-followups] CUBRID/cubrid#9030

CUBRID/cubrid#9030 강제 머지 시 GitHub `@mhoh3963` 자동 확인이 남긴 후속 확인 사항을 기록합니다.

- 원 댓글: https://github.com/CUBRID/cubrid/pull/9030#issuecomment-7694656981

- [verify] debug 빌드에서 페이지 fix마다 하던 섹터 확인이 캐시로 바뀌어, cbrd_25619 외에도 trace fetch 수를 담은 `*.answer_debug` TC가 있으면 debug 정기 테스트에서 수치가 바뀔 수 있습니다(gha-ci로는 확인되지 않음).\
  → 처리: 후속 work-tracker 등록 예정(개인 추적 항목, 확인 결과는 이 이슈에 댓글로 남김)
- [verify] 섹터 예약 확인이 락프리 스냅샷으로 바뀌었으므로 재시작, 복구(restoredb 포함), checkdb 관련 정기 테스트 결과를 머지 후 확인해 달라는 요청입니다.\
  → 처리: 후속 work-tracker 등록 예정(개인 추적 항목, 확인 결과는 이 이슈에 댓글로 남김)
- [info] 커밋 메시지 정정: 'stab_snapshot pointers in DISK_CACHE_VOLINFO'는 실제로 `DISK_CACHE` 의 `stab_snapshots` 배열이고, 동기화 함수 목록에 `disk_rv_volhead_extend_undo ()` 가 빠졌습니다. 코드에는 반영되어 있습니다(develop `disk_manager.c` 에서 확인).\
  → 처리: record-only. 머지된 커밋 메시지(`2731937312`)는 고칠 수 없어 이 댓글로 정정 기록을 남깁니다.

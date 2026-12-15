[post-merge-followups] CUBRID/cubrid#8963

CUBRID/cubrid#8963 강제 머지 시 GitHub `@mhoh3963` 자동 확인이 남긴 후속 확인 사항을 기록합니다.

- 원 댓글: https://github.com/CUBRID/cubrid/pull/8963#issuecomment-7553268275

- [crossteam] CMS `cm_cmd_exec.cpp` 의 `is_valid_file_description()` 이 `INDEX`/`HEAP`/`SYSTEM`/`TEMP` 행만 읽어 새 `OOS` 행을 건너뜁니다. CM dbspaceinfo의 HEAP 값이 OOS만큼 줄고 OOS는 표시되지 않습니다. CMS develop `6dbc069afd` 에서 코드 확인했습니다(`cm_cmd_exec.cpp:1035-1043`, 행 수 상수 `FILES_DESCRIPTION_NUM_LINES` = 4).\
  → 처리: 신규 이슈 [TOOLS-5123](https://jira.cubrid.org/browse/TOOLS-5123)(TOOLS, CM Server, Relates CBRD-27350)
- [doc] 매뉴얼 `spacedb -p` 출력 예제 갱신이 별도로 필요합니다. 현재 예제(cubrid-manual develop `admin/admin_utils.rst`)는 네 행만 보여 줍니다.\
  → 처리: 신규 이슈 [CUBRIDMAN-368](https://jira.cubrid.org/browse/CUBRIDMAN-368)
- [doc] spacedb 응답에 항목 수와 버전이 없어 `SPACEDB_FILE_COUNT` 가 다른 client/server 조합은 지원하지 않습니다(PR 본문 명시).\
  → 처리: record-only. 11.5 릴리스 노트 후보로 기록하고, 같은 매뉴얼 이슈 초안에 안내 항목으로 넣었습니다.

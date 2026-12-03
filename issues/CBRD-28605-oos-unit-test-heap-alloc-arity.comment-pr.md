수정 PR: CUBRID/cubrid#8895 (https://github.com/CUBRID/cubrid/pull/8895, draft, head `59128a630c`)

- 두 OOS vacuum 단위 시험 파일의 `heap_alloc_new_pages` 호출 4곳에 여섯 번째 인자로 `NULL`을 넘깁니다.
- 이 시험들은 heap 헤더와 heap 데이터 페이지를 잡는 latch 순서만 재현합니다. 새 페이지를 bestspace 맵에 등록할 필요가 없고, 함수는 `bestspace`가 `NULL`이면 맵을 쓰지 않습니다. 그래서 시험 의도는 그대로 유지됩니다.
- 검증: `UNIT_TEST_OOS`를 켠 debug 빌드가 성공하고, OOS ctest 82건(`test_oos_vacuum_server`와 `test_oos_real_vacuum_server`로 실행하는 7건 포함)이 모두 통과했습니다.
- 이 PR은 CBRD-28012의 후속으로 열었고, CBRD-28012가 Resolved된 뒤 이 이슈로 다시 태깅했습니다.
- PR CI(run 46882227666)의 `test_sql`·`test_shell` 실패는 이 변경과 무관합니다. 각각 CBRD-28578(develop의 OOS 결함), CBRD-28579, CBRD-28580에서 다룹니다.

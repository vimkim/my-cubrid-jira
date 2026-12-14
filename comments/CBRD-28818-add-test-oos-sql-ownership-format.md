같은 종류의 Release 빌드 실패가 하나 더 있어 이 이슈 범위에 추가를 제안합니다. CUBRID/cubrid PR #8895(CBRD-28605) 리뷰와 강제 머지 자동 확인에서 후속 수정이 필요하다고 남긴 항목입니다([리뷰](https://github.com/CUBRID/cubrid/pull/8895#pullrequestreview-6240661957), [자동 확인](https://github.com/CUBRID/cubrid/pull/8895#issuecomment-7553482370)).

- 위치: `unit_tests/oos/sql/test_oos_sql_ownership.cpp:145-149` 의 `printf`. develop `0e61c6cdb8`(2026-12-14)에도 그대로 있고, PR #8128(2026-11-30) 이후 바뀌지 않았습니다.
- 원인: `%d` 에 `identity_stamp.offset` 을 넘깁니다. 이 필드는 `LOG_LSA::offset`(`std::int64_t : 16` 비트 필드, `src/transaction/log_lsa.hpp:41`)입니다.
- 리뷰어(hornetmj)가 보고한 Release + `-DUNIT_TEST_OOS=ON` 빌드 오류:

  ```
  unit_tests/oos/sql/test_oos_sql_ownership.cpp:145:11: error: format '%d' expects argument of type 'int', but argument 6 has type 'long int' [-Werror=format=]
  unit_tests/oos/sql/test_oos_sql_ownership.cpp:145:11: error: format '%d' expects argument of type 'int', but argument 11 has type 'long int' [-Werror=format=]
  ```

- 컴파일러 의존: 같은 줄을 GCC 11.5(Release 플래그 `-O2 -Wall -Werror -Wformat`, `-std=c++17`)로 컴파일하면 경고가 나지 않았고, GCC 14.2의 최소 예제도 경고하지 않았습니다. 리뷰어가 쓴 컴파일러 버전은 확인하지 못했습니다. 이 이슈 본문의 `-Wsign-compare` 처럼 컴파일러와 빌드 구성에 따라 드러나는 경고로 보입니다.
- 수정 후보(리뷰 제안): 두 인자를 `(int)` 로 변환합니다. offset은 16비트 값이라 잘리지 않고, `LSA_AS_ARGS`(`log_lsa.hpp`)도 같은 변환을 씁니다.

  ```diff
  -	  (long long) before.chain.identity_stamp.pageid, before.chain.identity_stamp.offset,
  +	  (long long) before.chain.identity_stamp.pageid, (int) before.chain.identity_stamp.offset,
  -	  (long long) committed.chain.identity_stamp.pageid, committed.chain.identity_stamp.offset);
  +	  (long long) committed.chain.identity_stamp.pageid, (int) committed.chain.identity_stamp.offset);
  ```

새 이슈 대신 이 이슈에 붙이는 이유: 같은 OOS 단위 테스트에서 경고가 Release(`-Werror`)에서만 빌드를 멈추는 같은 종류의 문제이고, 수정도 몇 줄이라 함께 고치는 편이 낫습니다. 범위에 넣기 어렵다면 알려 주세요. 별도 이슈로 등록하겠습니다.

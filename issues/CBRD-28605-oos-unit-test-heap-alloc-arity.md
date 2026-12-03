# [OOS] CBRD-27761 이후 UNIT_TEST_OOS 빌드에서 OOS vacuum 단위 시험 2개 파일이 heap_alloc_new_pages 인자 수 불일치로 컴파일되지 않는다

**한 줄 요약**: CBRD-27761(PR #8251)이 `heap_alloc_new_pages`에 `cubstorage::bestspace *` 인자를 추가했지만 OOS 단위 시험 2개 파일은 예전 5인자 호출을 유지하고 있어, `UNIT_TEST_OOS=ON` 빌드가 실패하고 OOS vacuum ctest 7건이 실행되지 못한다. 이 이슈는 두 시험이 다시 빌드·실행되게 하는 것을 다룬다.

## Issue Triage

**이슈 수행 목적**: develop을 `UNIT_TEST_OOS=ON`으로 빌드할 때 `test_oos_vacuum_server`와 `test_oos_real_vacuum_server`가 컴파일되고, 이 두 실행 파일을 쓰는 ctest 7건이 다시 실행되어야 한다.

**이슈 수행 이유**: CBRD-27761(PR #8251, `f4c1a82107`)이 `src/storage/heap_file.h`의 `heap_alloc_new_pages` 선언에 여섯 번째 인자 `cubstorage::bestspace * bestspace`를 추가했다. 그런데 `unit_tests/oos/test_oos_vacuum_server.cpp`와 `unit_tests/oos/test_oos_real_vacuum_server.cpp`는 이 함수를 여전히 인자 5개로 호출한다. 그래서 두 파일이 `too few arguments to function` 오류로 컴파일되지 않는다.

**영향**: OOS 개발자와 리뷰어가 OOS 변경을 단위 시험으로 검증할 때, vacuum이 OOS 값을 회수하는 경로와 latch 경합 경로를 다루는 ctest 7건을 실행할 수 없다. 나머지 OOS ctest는 통과하므로 이 7건이 빠진 것을 놓치기 쉽다. 그 사이에 이 경로에 회귀가 생겨도 단위 시험으로는 잡히지 않는다. 기본 빌드(`UNIT_TEST_OOS` 미사용)와 엔진 동작에는 영향이 없다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

`heap_alloc_new_pages`는 heap 파일에 새 페이지를 할당하는 함수다. CBRD-27761은 heap의 모든 페이지 빈 공간을 기억하는 bestspace 맵을 도입하면서, 이 함수가 그 맵을 받도록 인자를 하나 늘렸다. 엔진 안의 호출부는 함께 바뀌었지만, `UNIT_TEST_OOS` 옵션을 켤 때만 빌드되는 OOS 단위 시험 2개 파일은 바뀌지 않았다.

현재 `origin/develop`(`9f39f237da`)에서 선언과 호출부는 다음과 같다.

| 위치 | 내용 |
|---|---|
| `src/storage/heap_file.h:878` | `heap_alloc_new_pages (THREAD_ENTRY *, HFID *, int, VPID *, PGBUF_WATCHER *, cubstorage::bestspace *)` (인자 6개) |
| `unit_tests/oos/test_oos_vacuum_server.cpp:1243` | 인자 5개로 호출 |
| `unit_tests/oos/test_oos_real_vacuum_server.cpp:1048` | 인자 5개로 호출 |
| `unit_tests/oos/test_oos_real_vacuum_server.cpp:1096` | 인자 5개로 호출 |
| `unit_tests/oos/test_oos_real_vacuum_server.cpp:1431` | 인자 5개로 호출 |

CBRD-27761 머지 뒤에 CBRD-28012(PR #8841)가 두 시험 파일을 수정했지만 이 호출들은 그대로 남았다. 이 호출들은 시험이 heap 헤더와 heap 데이터 페이지를 엔진과 같은 순서로 잡도록 재현하는 부분이어서, 단순히 인자를 맞추는 것으로 시험 의도가 유지되는지는 ANALYSIS에서 확인해야 한다.

### Test Build

- develop `860ee29c7e`를 기반으로 한 브랜치를 debug(gcc) 구성, `UNIT_TEST_OOS=ON`으로 빌드했다. 이 브랜치는 `src/storage/heap_file.c`만 바꿨고, 위 헤더와 시험 파일은 develop과 같다.
- 위 표의 선언과 호출부는 현재 `origin/develop` `9f39f237da`에서 다시 확인했다.

### Repro

```bash
cmake --preset debug -DUNIT_TEST_OOS=ON
cmake --build --preset debug --target test_oos_vacuum_server test_oos_real_vacuum_server
```

위 명령은 관찰한 빌드와 같은 조건을 공식 preset으로 옮긴 것이다. 이 형태 그대로는 실행하지 않았다.

### Expected Result

두 실행 파일이 컴파일되고, 전체 ctest에서 아래 7건이 실행된다.

### Actual Result

컴파일 오류 4건(두 파일 합계)이 난다.

```text
unit_tests/oos/test_oos_vacuum_server.cpp:1243:35: error: too few arguments to function 'int heap_alloc_new_pages(THREAD_ENTRY*, HFID*, int, VPID*, PGBUF_WATCHER*, cubstorage::bestspace*)'
unit_tests/oos/test_oos_real_vacuum_server.cpp:1048:35: error: too few arguments to function ...
unit_tests/oos/test_oos_real_vacuum_server.cpp:1096:54: error: too few arguments to function ...
unit_tests/oos/test_oos_real_vacuum_server.cpp:1431:39: error: too few arguments to function ...
```

나머지 대상을 계속 빌드한 뒤 ctest를 실행하면 82건 중 75건이 통과하고, 실행 파일이 없는 7건이 `Not Run`이 된다.

| ctest | 실행 파일 |
|---|---|
| `test_oos_vacuum_server` | `test_oos_vacuum_server` |
| `test_oos_real_vacuum_rows` | `test_oos_real_vacuum_server` |
| `test_oos_real_vacuum_snapshots` | `test_oos_real_vacuum_server` |
| `test_oos_real_vacuum_latch_timeout` | `test_oos_real_vacuum_server` |
| `test_oos_real_vacuum_latch_timeout_retry` | `test_oos_real_vacuum_server` |
| `test_oos_real_vacuum_latch_timeout_shutdown` | `test_oos_real_vacuum_server` |
| `test_oos_real_vacuum_reclaim_fault` | `test_oos_real_vacuum_server` |

### Additional Information

- `.github/workflows/`의 PR CI 정의에서는 `UNIT_TEST_OOS` 빌드나 ctest 실행 단계를 찾지 못했다. 그래서 PR #8251 CI가 이 오류를 잡지 못한 것으로 보인다. 단위 시험을 PR CI에 넣을지는 이 이슈의 범위가 아니다.
- 관련 이슈: CBRD-28522는 `test_oos_real_vacuum_server`의 다른 시험 5개가 ctest에 등록되지 않은 문제를 다룬다. 같은 실행 파일을 다루지만 문제가 다르다. 이 이슈가 먼저 해결되어야 그 시험들도 실행할 수 있다.
- ANALYSIS 확인 사항: 시험이 넘길 `bestspace` 인자로 엔진 호출부와 같은 값을 쓸 수 있는지, 아니면 시험이 재현하려는 latch 순서를 지키려면 다른 값이 필요한지 확인한다.

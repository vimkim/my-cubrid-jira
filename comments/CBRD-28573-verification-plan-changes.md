PR [#9454](https://github.com/CUBRID/cubrid/pull/9454)에서 2026-12-05 분석의 검증 계획을 다음과 같이 바꿨습니다.

| 계획 | 실제 | 이유 |
|---|---|---|
| gdb shell TC `cbrd_28573` (D1·D2) | 만들지 않음. 단위 시험 `unit_tests/oos/test_pgbuf_ordered_refix_server.cpp` 9건으로 대신함 | 결함이 내부 카운터에만 나타나고, 스레드 순서를 sleep이나 gdb 주입 없이 고정할 수 있음 |
| D3 `pgbuf_ordered_callback()` 은 코드 대조 | 같은 단위 시험에서 실측함 | 두 함수를 같은 조건으로 시험할 수 있음 |
| `cbrd_27120`, `cbrd_27062`, `cbrd_27263` 수정 전후 비교 | 따로 비교하지 않음. 수정 후 결과는 PR의 `test_shell` CI로 확인함 | CI shell 전체 실행에 포함됨 |
| debug 부하 10분 | 실행하지 않음 | 분석의 자연 부하 탐침에서 `pgbuf_ordered_fix()` 의 보유 페이지 보호 등록이 0회였음. 새 시험의 반복 실행으로 대신함(release 약 220회, 실패 없음) |

- 수정 전 debug 엔진에서는 9건 중 4건이 다른 요청의 보호를 잃어 실패하고 2건이 `assert (false)` 로 중단됩니다. 수정 후에는 debug와 release 모두 9건이 통과합니다.
- 단위 시험은 CI에서 자동으로 실행되지 않으므로, 이 부분의 회귀는 로컬 `ctest` 로만 확인됩니다.

(AI 작성)

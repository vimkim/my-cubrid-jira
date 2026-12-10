# [OOS] 문장 abort, relocated 행 rollback, 회수 의도 기록 실패 경로의 OOS 회수 회귀 시험을 가장 상위 시험 계층에 추가한다

**한 줄 요약**: PR #7990(OOS) 최종 리뷰에서 회수 경로 중 세 가지가 시험되지 않았다는 점을 찾았다(CBRD-28276 체크리스트 5번). 이 이슈는 세 경로의 회귀 시험을 SQL, Shell, Unit test 순서로 따져 각 경로를 결정적으로 검증할 수 있는 가장 상위 계층에 더한다.

## Issue Triage

**이슈 수행 목적**: 문장 단위 abort, relocated 행 UPDATE rollback, REC_RELOCATION 행 vacuum의 회수 의도 기록 실패가 OOS 값을 잃지 않고 살아 있는 chain을 회수하지 않는다는 것을 CI의 자동 시험으로 보장한다.

**이슈 수행 이유**: 세 경로 모두 OOS chain의 소유가 바뀌거나 되돌려지는 지점이다. 잘못되면 살아 있는 행의 OOS 값을 잃거나 다른 행의 slot을 덮어쓴다. CBRD-27858(CUBRID/cubrid#8348)은 세 번째 경로의 결함을 고쳤지만 시험은 넣지 않았다. develop `dd84074ab8` 의 `unit_tests/oos`, SQL TC(`sql/_36_guava/cbrd_26659`), Shell TC에서 vacuum 이후까지 이 경로들을 겨냥한 시험을 찾지 못했다.

**영향**: 현재 알려진 결함은 없다. 시험이 없어서 이 경로를 건드리는 이후 변경(vacuum, 회수, slot 재사용 수정)이 회귀를 내도 CI가 잡지 못한다. 결과는 OOS 값 손실이나 slot 덮어쓰기라 발견이 늦으면 비용이 크다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다. 시험 계층 배정은 아래 "시험 계층 배정" 의 초안을 출발점으로 ANALYSIS에서 확정한다.

---

## AI-Generated Context

## Description

### 시험 계층 선정 원칙

각 검증 항목을 다음 순서로 따져, 그 항목을 결정적으로 검증할 수 있는 가장 상위 계층 한 곳에 둔다.

1. **SQL** (`CUBRID/cubrid-testcases`): SQL 문, 에러 코드, 결과 집합만으로 판정할 수 있는 항목.
2. **Shell** (`CUBRID/cubrid-testcases-private-ex`): 서버 정지·재기동, CLI 유틸리티, 여러 세션, 설정 변경이 필요해 SQL로는 판정할 수 없는 항목.
3. **Unit test** (엔진 저장소 `unit_tests/`): 내부 경계값, fault injection, 외부에서 결정적으로 재현할 수 없는 항목.

- 배정된 항목이 없는 계층에는 TC를 억지로 만들지 않는다.
- SQL이나 Shell로 재현하려면 `sleep`, 반복 재시도, 타이밍에 기대야 하거나 내부 경합·fault injection이 필요한 항목은 결정적인 Unit test로 내린다(flaky 방지 예외).
- SQL·Shell TC는 각 TC 저장소의 규칙서(`sql/rules/`, `shell/rules/` 의 `test-perspectives.md`, `writing-rules.md`)를 따른다.

### 시험할 경로

1. **다행 UPDATE의 unique 위반 뒤 COMMIT**: 여러 행을 바꾸는 UPDATE가 중간에 unique 위반으로 실패하면 문장 단위 system operation(topop)이 abort되고, 트랜잭션은 이어서 COMMIT한다. 이미 바뀌었다가 되돌려진 행의 OOS chain이 vacuum 뒤에도 남아야 한다. 같은 메커니즘의 savepoint 시험(`unit_tests/oos/test_oos_real_vacuum_server.cpp`, `SavepointRolledBackUpdateKeepsItsChainAndLaterCommitDoesNotReclaimIt`)은 있지만, 문장 abort 경로는 따로 시험하지 않는다.
2. **relocated 행 UPDATE rollback**: 행이 다른 페이지로 옮겨진(REC_RELOCATION) 상태에서 UPDATE를 rollback한다. vacuum 뒤 원래 OOS 값이 그대로여야 한다. 일반 행의 rollback 시험(`RolledBackUpdateKeepsTheRestoredVersionsChainThroughVacuum`)이 relocated 행을 다루는지는 확인하지 못했다.
3. **REC_RELOCATION 행 vacuum의 회수 의도 기록 실패**: vacuum이 relocated OOS 행을 지우면서 회수 의도를 기록하다 실패하면 sysop이 abort된다. 이때 동시에 INSERT가 forward slot을 재사용하면, abort의 undo가 그 slot을 덮어쓰지 않아야 한다(CBRD-27858이 고친 결함).

### 시험 계층 배정 (초안)

| 경로 | 배정 계층 | 근거 |
|---|---|---|
| 1. 문장 abort 뒤 COMMIT | Shell | 판정은 vacuum이 끝난 뒤의 상태여야 한다. SQL TC는 vacuum 완료를 `sleep` 없이 기다릴 수 없다. Shell TC는 서버를 멈추고 `cubrid vacuumdb -S` 로 vacuum을 끝까지 돌린 뒤 판정할 수 있다(같은 방식의 기존 TC: `shell/_06_issues/_26_2h/cbrd_27966`). |
| 2. relocated 행 UPDATE rollback | Shell | 1번과 같다. relocation은 행을 페이지 여유 공간보다 크게 UPDATE해 SQL로 만들 수 있다. |
| 3. 회수 의도 기록 실패와 동시 INSERT | Unit test | 회수 의도 기록 실패는 fault injection으로만 만들 수 있고, 동시 INSERT가 abort 전에 forward slot을 재사용하는 순서는 내부 경합이다. flaky 방지 예외에 해당한다. fault injection 코드는 `NDEBUG` 빌드에서 비활성이다(`src/base/fault_injection.h`). |
| (SQL 계층) | 없음 | 세 경로 모두 판정에 vacuum 완료나 내부 경합이 필요하다. vacuum 전의 결과는 기존 SQL TC가 다룬다: 거부된 다행 UPDATE가 행을 바꾸지 않는다(`cbrd_26659_oos_constraints.sql` Case 9), rollback이 값을 되돌린다(`cbrd_26659_oos_transactions.sql`). |

### 판정 기준

- 1, 2번(Shell): `cubrid vacuumdb -S` 가 끝난 뒤 SELECT 결과가 원래 값과 같고, `SHOW HEAP OOS OF <table>` 의 `Oos_num_recs` 가 살아 있는 OOS 값의 수와 같으며, `cubrid checkdb` 가 오류를 보고하지 않는다. 각 시나리오 옆에 같은 검사를 지나 성공해야 하는 대조 시나리오를 둔다(Shell 규칙서 `test-perspectives.md`).
- 3번(Unit test): sysop abort 뒤 동시 INSERT한 행과 원래 행이 모두 그대로 읽히고, forward slot이 덮어쓰이지 않는다.

### 시험 수단

- 3번은 기존 fault injection 코드(`FI_TEST_VACUUM_OOS_HEADER_WAIT_TIMEOUT`, `FI_TEST_OOS_RECLAIM_HEAD_FIX_TIMEOUT`, `src/base/fault_injection.h`)처럼 회수 의도 기록 실패용 코드를 더해야 할 수 있다.
- `unit_tests/oos` 빌드는 CBRD-28605(CUBRID/cubrid#8895)로 develop에서 다시 된다.
- `test_oos_real_vacuum_server.cpp` 의 일부 시험은 ctest에 등록되지 않아 실행되지 않는다(CBRD-28522, Develop). 새 시험을 이 파일에 넣으면 ctest 등록 여부를 함께 확인한다.
- Shell TC는 엔진 PR의 `tc/pr-<N>` 브랜치(`CUBRID/cubrid-testcases-private-ex`)에 올려 그 PR의 CI에서 실행한다.

### ANALYSIS 확인 사항

- 1번: 문장 abort로 되돌려진 새 버전의 OOS chain을 undo가 바로 지우는지, vacuum이 지우는지. 판정에 쓸 `Oos_num_recs` 의 vacuum 전후 기대값이 여기에 달려 있다.
- 2번: Shell TC에서 행이 실제로 REC_RELOCATION이 되었는지 확인할 방법. 기존 Unit test가 relocated 행을 이미 다루면 2번의 Shell TC가 여전히 필요한지.
- 3번: 경합 순서를 결정적으로 만드는 방법(fault injection 지점에서 대기시키고 그동안 INSERT를 실행하는 방식 등).

### 범위

- 포함: 위 세 경로의 시험(Shell TC, Unit test)과 필요한 fault injection 코드.
- 제외: 시험에서 결함이 나오면 그 수정은 별도 이슈로 낸다.

## Definition of done

- 1, 2번의 Shell TC가 `CUBRID/cubrid-testcases-private-ex` 의 Shell 규칙서를 따라 추가되고, 엔진 PR의 CI Shell 수행에서 통과한다.
- 3번의 Unit test가 `unit_tests/oos` 에 추가되고, ctest에 등록되어 통과한다.
- 3번 시험은 CBRD-27858 수정을 되돌린 빌드에서 실패한다(시험이 그 결함을 잡는다는 확인).
- ANALYSIS에서 배정 계층을 바꾸면 그 근거를 이 이슈에 남긴다. SQL로 판정할 수 있는 항목이 새로 나오면 SQL TC로 옮긴다.

## Related

- 상위: [CBRD-26978](https://jira.cubrid.org/browse/CBRD-26978)
- 분리 원본: [CBRD-28276](https://jira.cubrid.org/browse/CBRD-28276) 체크리스트 5번
- ctest 미등록 시험: [CBRD-28522](https://jira.cubrid.org/browse/CBRD-28522)
- 관련 결함: [CBRD-27858](https://jira.cubrid.org/browse/CBRD-27858)([CUBRID/cubrid#8348](https://github.com/CUBRID/cubrid/pull/8348))
- 같은 영역의 과거 결함(rollback된 UPDATE의 옛 chain을 vacuum이 지움): [CBRD-27237](https://jira.cubrid.org/browse/CBRD-27237)
- vacuumdb -S를 쓰는 Shell TC 선례: [CBRD-27966](https://jira.cubrid.org/browse/CBRD-27966)

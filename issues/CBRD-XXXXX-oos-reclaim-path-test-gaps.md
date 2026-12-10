# [OOS] 문장 abort, relocated 행 rollback, 회수 의도 기록 실패 경로의 OOS 회수 단위 시험을 추가한다

**한 줄 요약**: PR #7990(OOS) 최종 리뷰에서 회수 경로 중 세 가지가 시험되지 않았다는 점을 찾았다(CBRD-28276 체크리스트 5번). 이 이슈는 그 세 경로에 `unit_tests/oos` 시험을 더한다.

## Issue Triage

**이슈 수행 목적**: 문장 단위 abort, relocated 행 UPDATE rollback, REC_RELOCATION 행 vacuum의 회수 의도 기록 실패가 OOS 값을 잃거나 살아 있는 chain을 회수하지 않는다는 것을 자동 시험으로 보장한다.

**이슈 수행 이유**: 세 경로 모두 OOS chain의 소유가 바뀌거나 되돌려지는 지점이다. 잘못되면 살아 있는 행의 OOS 값을 잃거나 다른 행의 slot을 덮어쓴다. CBRD-27858(CUBRID/cubrid#8348)은 세 번째 경로의 결함을 고쳤지만 시험은 넣지 않았다. develop `dd84074ab8` 의 `unit_tests/oos` 에서 이 경로들을 직접 겨냥한 시험을 찾지 못했다.

**영향**: 현재 알려진 결함은 없다. 시험이 없어서 이 경로를 건드리는 이후 변경(vacuum, 회수, slot 재사용 수정)이 회귀를 내도 CI가 잡지 못한다. 결과는 OOS 값 손실이나 slot 덮어쓰기라 발견이 늦으면 비용이 크다.

**이슈 수행 방안**: TBD - ANALYSIS 단계에서 해결 방안과 구현 범위를 결정한다.

---

## AI-Generated Context

## Description

### 시험이 없는 경로

1. **다행 UPDATE의 unique 위반 뒤 COMMIT**: 여러 행을 바꾸는 UPDATE가 중간에 unique 위반으로 실패하면 문장 단위 system operation(topop)이 abort되고, 트랜잭션은 이어서 COMMIT한다. 이미 바뀌었다가 되돌려진 행의 OOS chain이 vacuum 뒤에도 남아야 한다. 같은 메커니즘의 savepoint 시험(`unit_tests/oos/test_oos_real_vacuum_server.cpp`, `SavepointRolledBackUpdateKeepsItsChainAndLaterCommitDoesNotReclaimIt`)은 있지만, 문장 abort 경로는 따로 시험하지 않는다.
2. **relocated 행 UPDATE rollback**: 행이 다른 페이지로 옮겨진(REC_RELOCATION) 상태에서 UPDATE를 rollback한다. vacuum 뒤 SELECT로 원래 OOS 값이 그대로인지 본다. 일반 행의 rollback 시험(`RolledBackUpdateKeepsTheRestoredVersionsChainThroughVacuum`)이 relocated 행을 다루는지는 확인하지 못했다. ANALYSIS에서 확인한다.
3. **REC_RELOCATION 행 vacuum의 회수 의도 기록 실패**: vacuum이 relocated OOS 행을 지우면서 회수 의도를 기록하다 실패하면 sysop이 abort된다. 이때 동시에 INSERT가 forward slot을 재사용하면, abort의 undo가 그 slot을 덮어쓰지 않아야 한다(CBRD-27858이 고친 결함). fault injection으로 기록 실패를 만들고 동시 INSERT와 함께 시험한다.

### 판정 기준

- 1, 2번: 시나리오 뒤 vacuum을 끝까지 돌리고 SELECT 결과가 원래 값과 같다. OOS chain 수(`SHOW HEAP OOS` 의 레코드 수)가 살아 있는 값과 일치한다.
- 3번: sysop abort 뒤 동시 INSERT한 행과 원래 행이 모두 그대로 읽히고, forward slot이 덮어쓰이지 않는다.

### 시험 수단

- 기존 fault injection 코드(`FI_TEST_VACUUM_OOS_HEADER_WAIT_TIMEOUT`, `FI_TEST_OOS_RECLAIM_HEAD_FIX_TIMEOUT`, `src/base/fault_injection.h`)처럼 회수 의도 기록 실패용 코드를 더해야 할 수 있다.
- `unit_tests/oos` 빌드는 CBRD-28605(CUBRID/cubrid#8895)로 develop에서 다시 된다.
- `test_oos_real_vacuum_server.cpp` 의 일부 시험은 ctest에 등록되지 않아 실행되지 않는다(CBRD-28522, Develop). 새 시험을 이 파일에 넣으면 ctest 등록 여부를 함께 확인한다.

### 범위

- 포함: 위 세 경로의 시험과 필요한 fault injection 코드.
- 제외: 시험에서 결함이 나오면 그 수정은 별도 이슈로 낸다.

## Definition of done

- 세 경로의 시험이 `unit_tests/oos` 에 추가되고, ctest에 등록되어 통과한다.
- 3번 시험은 CBRD-27858 수정을 되돌린 빌드에서 실패한다(시험이 그 결함을 잡는다는 확인).

## Related

- 상위: [CBRD-26978](https://jira.cubrid.org/browse/CBRD-26978)
- 분리 원본: [CBRD-28276](https://jira.cubrid.org/browse/CBRD-28276) 체크리스트 5번
- ctest 미등록 시험: [CBRD-28522](https://jira.cubrid.org/browse/CBRD-28522)
- 관련 결함: [CBRD-27858](https://jira.cubrid.org/browse/CBRD-27858)([CUBRID/cubrid#8348](https://github.com/CUBRID/cubrid/pull/8348))

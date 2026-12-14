# [OOS] [TC] guava에서 해결된 OOS 이슈 9건의 누락 TC 보강 및 TC 불필요 사유 정리

**한 줄 요약**: QA가 guava resolved 이슈의 TC 공백 현황을 분석해 보강을 요청했다(마감 2026-12-18). 이 이슈는 그중 OOS 이슈 9건에 회귀 TC를 추가하거나 TC로 재현할 수 없는 사유를 남기는 작업을 한곳에서 추적한다.

## Issue Triage

**이슈 수행 목적**: guava에서 해결된 OOS 이슈 9건마다 결함 조건을 재현하는 회귀 TC가 머지되었거나, TC가 필요 없는 사유가 원 이슈에 남아 있는 상태를 만든다.

**이슈 수행 이유**: QA의 "guava resolved 대상 TC 공백 현황" 분석에서 아래 9건이 TC 없음 또는 일부만 cover로 분류되었다. 공지는 TC 보강을 12/18(금)까지 마치고, TC가 필요 없으면 QA 담당자(호일님)를 멘션해 사유를 남기도록 요청한다. 9건 모두 이미 Resolved/Closed라서 원 이슈의 상태로는 TC 작업 진행을 나타낼 수 없다.

**영향**: TC가 없는 결함은 이후 OOS 코드 변경에서 같은 문제가 다시 생겨도 CI가 잡지 못한다. 9건 중 다수는 서버 버퍼 오버런, vacuum 중 FATAL 종료, DB 손상처럼 결과가 큰 결함이다. 일부는 FI(fault injection)나 타이밍 주입이 있어야 재현되므로 일반 CTP TC로 만들 수 있는지 이슈마다 판단이 필요하다.

**이슈 수행 방안**: 이슈별로 일반 CTP TC, 기존 TC 보완, debug FI TC 중 가능한 방식을 정하고, 어느 방식으로도 안정적으로 재현할 수 없으면 원 이슈에 사유 댓글을 남긴다. TC PR은 원 이슈 키로 올린다.

---

## AI-Generated Context

## Description

QA 분석 결과의 분류와 필요한 것을 그대로 옮기고, 이슈별 계획·근거와 상태를 함께 적는다. CI용 엔진 PR은 TC를 CI에서 돌리기 위한 빈 draft PR이며, TC PR을 먼저 머지한 뒤 머지하지 않고 닫는다. 상태는 `할 일`, `작성 중`, `TC PR`, `머지됨`, `사유 남김` 중 하나로 갱신한다.

| 이슈 | QA 분류 | QA가 적은 필요한 것 | 계획·근거 | 상태 |
|---|---|---|---|---|
| CBRD-28254 | 1. 새 TC 작성 필요 | OOS 복합 인덱스 + 다른 가변 컬럼 DROP + 기존 행 DELETE/UPDATE | CTP SQL TC `sql/_36_guava/cbrd_28254`. TC PR [cubrid-testcases#4944](https://github.com/CUBRID/cubrid-testcases/pull/4944) 머지(2026-12-14, `b6dbd87844`). `/run sql`에서 이 TC 통과. `test_sql`의 다른 실패 2건은 다른 PR에서도 나는 실패로 이 TC와 무관. CI용 엔진 PR [cubrid#9126](https://github.com/CUBRID/cubrid/pull/9126)는 머지하지 않고 닫음 | 머지됨 |
| CBRD-26815 | 5. TC PR 머지 대기 | 열린 TC PR 머지 | draft TC PR 4개(cubrid-testcases #2779, #2785, cubrid-testcases-private-ex #3329, #3335)는 TC 변경이 없는 자동 생성 PR이라 머지하지 않고 닫았다(엔진 PR cubrid#7193도 닫음). 결함은 이를 발견한 기존 shell TC `shell/_35_cherry/issue_21654_server_side_loaddb/bigPageSize`가 검증하고, develop에서 통과한다. 사유 [댓글](https://jira.cubrid.org/browse/CBRD-26815?focusedCommentId=4781022#comment-4781022) | 사유 남김 |
| CBRD-27424 | 2. 기존 TC 보완 | `csql -S` + `insert_execution_mode=0` | `shell/_40_guava/cbrd_26659/cbrd_26659_utility`에 CSQL workspace 쓰기 판정 41–48 추가(CS·SA). TC PR [cubrid-testcases-private-ex#5704](https://github.com/CUBRID/cubrid-testcases-private-ex/pull/5704) 머지(2026-12-11, `85b418ba56`). `/run shell`에서 이 TC 통과. CI용 엔진 PR [cubrid#9139](https://github.com/CUBRID/cubrid/pull/9139)는 머지하지 않고 닫음 | 머지됨 |
| CBRD-27933 | 3. 특수 환경 필요 | debug FI 700000 TC 가능 | FI 번호는 develop에서 800000이다. 이 FI는 다른 스레드가 heap header를 잡고 있을 때만 결함 경로에 들어가 shell TC로 안정적으로 재현할 수 없다. 결함 경로는 단위 테스트 4개가 검증한다. 사유 [댓글](https://jira.cubrid.org/browse/CBRD-27933?focusedCommentId=4780951#comment-4780951) | 사유 남김 |
| CBRD-28377 | 3. 특수 환경 필요 | debug FI 1000000으로 -1123 주입 TC 가능 | debug FI 1000000 shell TC `shell/_40_guava/cbrd_28377`. TC PR [cubrid-testcases-private-ex#5702](https://github.com/CUBRID/cubrid-testcases-private-ex/pull/5702) 머지(2026-12-11, `ee5a19bb03`). `/run shell`에서 이 TC 통과. CI용 엔진 PR [cubrid#9137](https://github.com/CUBRID/cubrid/pull/9137)는 머지하지 않고 닫음 | 머지됨 |
| CBRD-27827 | 3. 특수 환경 필요 | 동시 OOS INSERT 결과 판정 없음 | 경합 재현이 확률적이라 결정적 TC를 만들 수 없다. 사유 [댓글](https://jira.cubrid.org/browse/CBRD-27827?focusedCommentId=4780952#comment-4780952) | 사유 남김 |
| CBRD-27858 | 3. 특수 환경 필요 | 계측 필요 | 재현하려면 서버 코드에 계측이 필요하고, 실행 순서를 고정할 FI가 없어 결정적 TC를 만들 수 없다. 수정은 계측 재현의 수정 전후 비교와 TLA+ 모델 검증으로 확인했다. 사유 [댓글](https://jira.cubrid.org/browse/CBRD-27858?focusedCommentId=4781023#comment-4781023) | 사유 남김 |
| CBRD-27860 | 3. 특수 환경 필요 | 타이밍 주입 필요 | 래치 순서를 고정할 FI가 없어 재현이 확률적이다. 결정적 단위 테스트로 검증했다. 사유 [댓글](https://jira.cubrid.org/browse/CBRD-27860?focusedCommentId=4780953#comment-4780953) | 사유 남김 |
| CBRD-26954 | 6. TC 권장 | 공간 증가 측정 | INSERT만으로 결정적으로 드러나는 OOS 페이지 수 비교 shell TC `shell/_40_guava/cbrd_26954`. TC PR [cubrid-testcases-private-ex#5701](https://github.com/CUBRID/cubrid-testcases-private-ex/pull/5701) 머지(2026-12-11, `cbfc7be760`). `/run shell`에서 이 TC 통과. CI용 엔진 PR [cubrid#9136](https://github.com/CUBRID/cubrid/pull/9136)는 머지하지 않고 닫음 | 머지됨 |

마지막 갱신: 2026-12-14. 머지됨 4건, 사유 남김 5건. 9건 모두 최종 상태다.

### 범위

- QA 표에서 같은 담당자 몫인 비-OOS 이슈 3건(CBRD-28379, CBRD-26500, CBRD-28386)은 OOS 작업이 아니므로 이 이슈에서 다루지 않는다. 각 원 이슈에서 따로 처리한다.
- JIRA 필드(`QA Scenario`, `Need Manual`) 정리는 이 이슈 범위가 아니다.

### 완료 조건

- 9건 각각에 대해 아래 중 하나가 확인된다.
  - 결함 조건을 재현하는 TC가 cubrid-testcases 또는 cubrid-testcases-private-ex에 머지되었다. 수정이 없는 빌드에서 실패하고 수정된 빌드에서 통과함을 확인했다.
  - 원 이슈에 QA 담당자를 멘션한 "TC 불필요" 사유 댓글이 있다.
- 위 표의 상태가 최종 상태로 갱신되어 있다.

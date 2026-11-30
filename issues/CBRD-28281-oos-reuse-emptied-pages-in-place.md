# [OOS] 빈 OOS 페이지를 반환하지 않고 제자리에서 재사용 (ADR-0011)

**한 줄 요약**: CBRD-27925를 PR #8434로 종결하면서 분리한 후속 이슈다. 빈 OOS 페이지를 파일 관리자에 반환했다가 다시 받는 대신 그 자리에서 다시 쓰고 vacuum fast path를 없애는 ADR-0011을 채택했으며, 구현은 [PR #8493](https://github.com/CUBRID/cubrid/pull/8493)(develop 대상, 전체 CI 대기)이다.

## Issue Triage

**이슈 수행 목적**: 같은 OOS 파일이 빈 페이지를 다시 쓸 때 거치는 페이지 반환과 재할당을 없애, 큰 값을 반복해서 넣고 지우는 테이블의 로그와 할당 비용을 줄인다. "회수 가능한 빈 페이지가 있으면 새 섹터를 예약하지 않는다"는 규칙(ADR-0009)은 그대로 지킨다.

**이슈 수행 이유**: PR #8434(ADR-0010)로 성장 전 회수 규칙은 충족했지만, 빈 페이지는 여전히 `file_dealloc`으로 파일 관리자에 반환한 뒤 다음 `file_alloc`으로 다시 받는다. 영구 파일의 섹터는 `file_destroy`에서만 디스크로 돌아가므로 이 반환은 공간을 만들지 않고, 반환된 페이지를 쓸 수 있는 것도 같은 파일의 다음 할당뿐이다. 그 대가로 재사용마다 system operation 두 번과 OOS 헤더 페이지 WRITE 래치가 들어 같은 파일의 다른 INSERT가 기다린다.

**영향**: 단일 세션 churn 측정(release 빌드)에서 INSERT 1,000건당 로그 레코드가 39% 줄고, DML 중 페이지 반환·할당 system operation이 사라졌다. 대량 UPDATE는 약 14% 빨라졌고 단건·동시 INSERT와 섹터 수는 같았다. 대가로 빈 페이지가 파일에 할당된 채 남아 `SHOW HEAP OOS`·`spacedb`의 사용 페이지 수가 커진다(섹터 수와 디스크 사용량은 같다). 여러 OOS 파일의 동시 churn, 쓰기와 rollback이 섞인 동시 churn, bestspace mutex가 다른 OOS 파일에 주는 영향은 아직 재지 않았다.

**이슈 수행 방안**: ADR-0011을 채택했다(상태 `accepted`, 결정 9·10 추가). 2026-11-05 미팅의 vacuum fast path 유지 결정, ADR-0009 결정 3, ADR-0010 결정 3을 이에 맞게 바꾼다. 구현은 develop 대상 PR #8493이며, 전체 CI(`/run all`)를 통과하면 Draft를 해제하고 리뷰·병합한다.

---

## AI-Generated Context

## Description

[OOS TODO CBRD-26978](https://jira.cubrid.org/browse/CBRD-26978)의 후속이다. [CBRD-27925](https://jira.cubrid.org/browse/CBRD-27925)에서 2단계로 계획했던 "반환을 제자리 재사용으로 바꾸고 vacuum fast path를 없앤다"(2026-11-09 결정)를 이 이슈로 옮겼다. ADR-0010까지의 OOS 코드는 2026-11-20 [PR #7990](https://github.com/CUBRID/cubrid/pull/7990)으로 develop에 들어갔으므로 이 변경도 develop 대상이다.

용어를 먼저 정리한다. OOS 파일에서 값을 지워 데이터 페이지가 완전히 비면, 그 페이지는 파일별 빈 페이지 집합(파일당 최대 4,096쪽)에 들어간다(ADR-0010). 새 페이지가 필요한 INSERT를 "성장"이라 부른다. 성장은 새 섹터를 잡기 전에 이 집합의 페이지를 먼저 쓴다. 집합이 넘치거나 재시작으로 사라지면 파일에 `unknown` 표시가 붙고, 다음 성장이 파일 전체를 훑는 lap으로 빈 페이지를 찾는다. vacuum fast path는 vacuum이 한 batch에서 비운 페이지를 batch 끝에서 바로 반환하는 최적화다.

### 이전 동작 (ADR-0010, develop `68a9c7766f`)

- 성장이 집합에서 빈 페이지를 찾으면 그 페이지를 READ fix하고, OOS 헤더 페이지의 WRITE 래치를 잡고, 다시 WRITE fix해서 별도 system operation으로 반환한다. 헤더 래치는 그 system operation이 commit할 때까지 유지된다.
- 이어서 `file_alloc`이 두 번째 system operation으로 같은 페이지를 다시 받아 초기화한다.
- vacuum fast path도 batch가 비운 페이지를 같은 방식으로 반환한다. 이를 위해 `oos_delete`부터 vacuum heap 코드까지 빈 페이지 목록을 넘긴다.

### 바뀐 동작 (ADR-0011, PR #8493)

- 성장은 집합의 후보를 조건부 WRITE 래치로 잡고, 그 래치 아래에서 이 파일의 빈 OOS 페이지이고 레코드가 들어갈 자리가 있는지 확인한 뒤 그대로 쓴다(`oos_try_reuse_page`). 반환하지 않으며 헤더 래치도 잡지 않는다. OOS 데이터 페이지는 `file_destroy`에서만 반환된다.
- 지워진 slot 때문에 자리가 모자라면 페이지를 새 OOS 페이지로 다시 초기화한다. 이 로그는 redo 전용(`RVPGBUF_NEW_PAGE`)이다. chunk 삭제가 redo 전용이고(ADR-0008) 아직 undo할 INSERT가 있는 페이지는 그 chunk를 갖고 있어 비어 있지 않으므로, 빈 OOS 페이지를 대상으로 하는 undo는 없다.
- 지우기로 빈 페이지는 bestspace 캐시(모든 OOS 파일이 함께 쓰는 1,000칸)에 넣지 않고 집합에만 넣는다. 그렇지 않으면 빈 페이지가 캐시를 채워 반쯤 찬 페이지가 들어가지 못하고, 파일이 첫 cycle 뒤 약 5% 커졌다.
- lap은 READ 래치로 비었다고 확인한 페이지를 집합에 넘기고, 이번 성장에 쓸 한 페이지만 바로 가져간다. 집합이 가득 차면 `unknown` 표시를 남겨 다음 성장이 lap을 이어 돈다(결정 9).
- 집합에서 후보를 고르는 검사(`oos_reclaim_check_emptied`)는 마지막으로 고른 페이지 다음부터 보고, 끝에 닿으면 처음으로 한 번만 돌아간다(결정 10).
- vacuum fast path와 이를 위한 빈 페이지 목록 전달 코드(`oos_delete`의 `emptied_vpids` 인자 등)를 지운다.
- 로그 레코드 종류와 저장 형식은 바뀌지 않는다.

설계 근거는 OOS 명세 [ADR-0011](https://github.com/vimkim/cubrid-oos-context/blob/cbfca71/docs/adr/0011-reuse-emptied-pages-in-place.md)(`accepted`)에 있고, [CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315)에 반영했다.

## Changed Decisions

ADR-0011 채택으로 아래 결정을 바꿨다. 섹터를 늘리지 않는다는 규칙 자체(ADR-0009 결정 2)는 그대로다.

| 기존 결정 | 내용 | ADR-0011에서 바뀐 점 |
| --- | --- | --- |
| 2026-11-05 미팅 결정(CBRD-27925 본문) | vacuum fast path·growth-gate sweep과 빈 페이지 반환·성장 전 재사용 요구를 유지한다. | fast path를 없애고, 빈 페이지를 `file_destroy` 전까지 반환하지 않는다. |
| ADR-0009 결정 3 | vacuum fast path와 성장 sweep을 유지한다. fast path는 최적화이고 sweep이 보장이다. | fast path를 없앤다. 빈 페이지는 집합이나 lap을 거쳐 성장으로만 재사용된다. |
| ADR-0010 결정 3 | 성장은 집합의 후보를 기존 2단계 회수(반환)로 검사한다. | 반환 대신 래치 아래 검증 뒤 그 자리에서 쓴다. |

쓰기가 없는 동안의 반환 요구는 미팅 당일 ADR-0009에서 이미 제외했다.

## Measured Benefit and Cost

출처: [성장 비용 측정: 재사용 우선 대 ADR-0010](https://github.com/vimkim/my-cubrid-docs/blob/0bb7ed8/cbrd-27872/growth-cost-reuse-measurement.md)([CBRD-27872](https://jira.cubrid.org/browse/CBRD-27872), 2026-11-11). release 빌드, 공용 서버에서 단일 세션으로 churn(UPDATE·DELETE·재INSERT 반복)을 돌렸다. 비교 대상은 PR #8434 당시 head `94ed2ea46`(ADR-0010)과 PR #8493 계열 `b24fe8741e`이다.

| 항목 | ADR-0010 | ADR-0011 |
| --- | --- | --- |
| INSERT 1,000건당 로그 레코드 (DML 구간) | 10,166 | 6,241 (−39%) |
| UPDATE·재INSERT 중 `file_alloc` / `file_dealloc` 호출 | 1,283 / 240 | 0 / 0 |
| UPDATE·재INSERT 로그 페이지 쓰기 | 183 | 134 |
| 대량 UPDATE, cycle 2 이후 중앙값 (2,000행 / 6,000행) | 129 / 386 ms | 111 / 334 ms |
| 단건 INSERT, 동시 8세션 INSERT | 기준 | 차이 없음 (서버 실행 간 변동 2~4 ms 안) |
| churn 뒤 섹터 수 (2,000행 / 6,000행) | 32 / 94 | 32 / 94 |
| UPDATE 뒤 vacuum이 옛 chunk를 다 지우는 시간 | 0.34 s | 2.4 s |

- 로그 감소분 가운데 fast path 제거가 약 19%, 제자리 재사용이 나머지를 줄였다.
- 2,000행 churn에서 drain 뒤 할당 페이지는 ADR-0010이 1,001쪽, ADR-0011이 2,101쪽이었다(`b24fe8741e` 이전 측정). 섹터 수가 같으므로 디스크 사용량은 늘지 않지만 `SHOW HEAP OOS`·`spacedb`에는 사용 중으로 보인다. ADR-0009는 idle 중 이렇게 보이는 것을 이미 정상으로 정했다.
- 측정 과정에서 결함 두 개를 찾아 고쳤다. 성장마다 집합 전체를 복사해 대량 UPDATE가 2.6배 느려진 문제(`f8cdfca747`)와, 빈 페이지가 bestspace 캐시를 채워 파일이 5% 커진 문제(`b24fe8741e`)다.

## Verification

상세는 [기술 검증 보고서](https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-28281/adr-0011-technical-verification.md)와 [자체 코드 리뷰 보고서](https://github.com/vimkim/my-cubrid-docs/blob/main/cbrd-28281/code-review-pr8493.md)에 있다.

- **vacuum drain 지연 원인**: `er_log_vacuum` 추적으로 규명했다. vacuum은 로그 블록(최대 31쪽)이 닫혀야 그 블록을 처리한다. ADR-0010에서는 vacuum worker가 fast path의 `file_dealloc` system operation 로그로 UPDATE 끝의 미완성 블록을 스스로 닫았다. fast path를 없앤 뒤에는 redo 전용 `RVOOS_DELETE`만 조금 기록하므로, 측정 harness의 filler INSERT가 그 블록을 닫을 때까지 기다린다(`REPEAT('f', 1500)` filler는 LZ4 압축 뒤 약 2.07쪽만 전진해 12~15개가 필요했다). 대기·filler 없는 연속 churn 3종(2,000행 20 cycle, 500/1,000행 30회 연속 UPDATE, 4세션 동시 15회 UPDATE)에서 끝없이 쌓이는 vacuum backlog는 없었고, 섹터 수도 ADR-0010과 같거나 작았다(500행 16 대 17, 1,000행 24 대 24, 동시 4세션 47 대 48, 2,000행 36 대 33~37).
- **재초기화와 INSERT 사이 crash**: 코드 감사로 빈 OOS 데이터 페이지를 대상으로 하는 undo 경로가 없음을 확인했다. 테스트 훅 `oos_test_exit_after_empty_page_reinit`으로 `RVPGBUF_NEW_PAGE` flush 직후·`RVOOS_INSERT` 전에 서버를 내리는 crash 테스트 2건(단독, 같은 트랜잭션의 미커밋 INSERT로 재시작 undo가 실제로 도는 경우)을 PR에 넣었다(`0127bbc769`, `42637ef730`). 재시작 뒤 그 페이지는 유효한 빈 OOS 페이지로 남아 새 할당 없이 재사용되고 값이 보존된다.
- **집합 overflow·재시작 뒤 반복 lap (코드 리뷰 U-1, 수정)**: 수정 전에는 lap이 처음 찾은 빈 페이지 하나만 가져가고 `unknown` 표시를 지우지 못해, 집합 상한을 넘거나 재시작한 뒤에는 성장마다 파일 크기에 비례하는 lap이 growth lock 아래에서 되풀이되었다. lap이 찾은 빈 페이지를 집합에 넘기도록 고친 뒤(`51c9de52fc`, `e255bd9e46`), 빈 페이지 12,000개인 파일에서 lap 수가 7,904회에서 2회로, 24,000개에서는 5회로 줄었고 INSERT당 시간은 파일 크기와 무관해졌다. 단위 테스트 `SetOverflowLapsOncePerSetRefill`, `RestartWithMoreEmptyPagesThanTheSetLapsOncePerSetRefill`이 이를 고정한다(수정 전 코드는 lap 18회로 실패). 같은 수정에서 집합 후보 검사가 매번 처음부터 훑던 O(B²) 스캔도 없앴다.
- **코드 리뷰 재검토**(`5ab9901540`): 확인된 결함은 없다. 남은 참고 사항은 두 가지다. 부하가 큰 상태에서 crash 테스트 1건이 40 s filler 기한을 넘겼다가 재실행에서 통과했다(원인 미확인). 재시작 뒤 첫 lap은 한 번의 성장에서 최대 4,096개 빈 페이지를 집합에 넘긴다(총 작업량은 같다).
- **유휴 섹터의 디스크 반환**: 기존 `overflow_file`과 CUBRID 영구 파일 전반에도 유휴 뒤 빈 섹터를 디스크로 돌려주는 경로는 없다(`file_destroy`만 섹터를 반납한다). TLA+ 모델 검사에서 ADR-0011은 집합 overflow와 재시작 뒤에도 기존 섹터 안의 빈 페이지를 모두 재사용해 섹터를 더 잡지 않았다. 살아 있는 파일의 섹터를 반납하려면 `file_manager` 수준의 새 펜싱이 필요하므로 이 이슈 범위 밖으로 둔다.
- **단위 테스트**: develop 병합 뒤 Debug 빌드 `ctest -R oos` 74/74 통과. `OosRealVacuumUpdateNotify.*`를 ctest에 등록했다.
- **아직 재지 않은 것**: 여러 OOS 파일의 동시 churn, 쓰기와 rollback이 섞인 동시 churn, bestspace mutex 점유가 다른 OOS 파일에 미치는 영향. 집합 상한 overflow는 위 lap 수정과 단위 테스트로 다뤘지만 release 빌드의 대규모 측정은 하지 않았다.

## PR State

- [PR #8493](https://github.com/CUBRID/cubrid/pull/8493): base develop, head `8f698e7746`. develop 병합 때 `unit_tests/oos/test_oos_real_vacuum_server.cpp`에서 CBRD-28436과 충돌해 develop의 `flush_log_through_last_record ()`를 택했다. 전체 CI(`/run all`)가 끝날 때까지 Draft로 둔다.
- TC PR [CUBRID/cubrid-testcases#4557](https://github.com/CUBRID/cubrid-testcases/pull/4557)과 [CUBRID/cubrid-testcases-private-ex#5257](https://github.com/CUBRID/cubrid-testcases-private-ex/pull/5257)은 변경 파일이 없다.

## Acceptance Criteria

- [x] 채택 결정과 ADR-0011의 상태(`accepted`), 2026-11-05 미팅 결정·ADR-0009 결정 3·ADR-0010 결정 3의 변경을 기록한다.
- [x] churn 뒤 단건·동시 INSERT와 대량 UPDATE 시간이 ADR-0010보다 나쁘지 않고, 섹터 수가 같다(CBRD-27872 측정).
- [x] vacuum drain 지연의 원인을 설명한다.
- [x] 재초기화와 INSERT 사이 crash 뒤에도 페이지가 다시 쓰이고 값이 보존됨을 테스트로 확인한다.
- [x] 집합 overflow나 재시작 뒤 성장이 파일 크기에 비례하는 lap을 되풀이하지 않는다(단위 테스트).
- [ ] 반복 churn에서 섹터 수와 cycle별 peak가 ADR-0009 결정 4의 기준을 넘지 않음을 CBRD-26659의 회수 TC 5건으로 PR #8493 코드에서 확인한다. 이 TC는 develop 병합 전 `feature/oos-merge` `8c478d8559`(ADR-0010 상태)에서만 로컬로 통과했다.
- [ ] PR #8493이 전체 CI를 통과하고 리뷰를 거쳐 develop에 병합된다.

## Related Work

- [CBRD-27925](https://jira.cubrid.org/browse/CBRD-27925): 성장 전 회수 규칙. PR #8434로 종결하고 2단계를 이 이슈로 옮겼다.
- [CBRD-27781](https://jira.cubrid.org/browse/CBRD-27781): 확정 뒤 postpone·redo-only 회수(ADR-0008). 이 회수 API는 더 이상 빈 페이지 목록을 돌려주지 않는다.
- [CBRD-27872](https://jira.cubrid.org/browse/CBRD-27872): 새 페이지 할당 때 회수 검사 비용이 파일 크기에 비례하는 문제다. 위 측정은 이 이슈에서 했다. 그 본문은 "빈 페이지는 결국 파일 관리자로 반환된다"는 보장을 적는데, ADR-0009가 이를 쓰기가 있을 때로 좁혔고 ADR-0011 채택으로 반환 자체가 없어졌다.
- [CBRD-27213](https://jira.cubrid.org/browse/CBRD-27213): OOS bestspace를 heap 재설계 기반으로 바꾸는 이슈다. ADR-0011은 빈 페이지를 bestspace 캐시에서 빼므로, 두 변경이 겹치면 함께 검증한다.
- [CBRD-26659](https://jira.cubrid.org/browse/CBRD-26659): 회수 TC 5건(ADR-0009 판정).
- [CBRD-28315](https://jira.cubrid.org/browse/CBRD-28315): OOS 명세 ADR 목록. ADR-0011 채택을 반영했다.
- [CBRD-28017](https://jira.cubrid.org/browse/CBRD-28017): OOS 페이지 탐색이 헤더 페이지 접근 실패를 버리고 새 페이지 할당으로 넘어가는 문제다. ADR-0011(결과 6)은 성장 중 헤더 페이지 조회가 실패하면 `file_alloc`으로 넘어가지 않고 INSERT를 실패시키므로 겹치는 부분이 있다. 그 이슈의 나머지 실패 경로가 해소되는지는 확인하지 않았다.

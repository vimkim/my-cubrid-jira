# 2026-12-17 자동 triage 결과 (report 대기열)

- 실행: ai3 무인 일일 triage (`--unattended --only report`), 대기열 스냅샷 2026-12-16T22:23:39Z (tcc 최신 2026-12-16T19:00:25Z, 경고 없음)
- 대상 EPIC: **CBRD-28582** `[관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)` (기존 EPIC 재사용, 이름 변경 불필요)
- 작업 브랜치: `/home/vimkim/gh/my-cubrid-jira-triage-2026-12` (`triage/2026-12`), sweep `triage-2026-12-17`
- 이전 실행에서 넘어온 보류 초안: 없음
- 대기열 4건(needs_analysis 4, noted_unlinked 0): 신규 Sub-task 2건, JIRA 없는 판정 2건

## TC별 판정

| TC | 버킷 | 단계 | 판정 | JIRA | 근거 요약 |
|---|---|---|---|---|---|
| `sql/_13_issues/_26_2h/cases/cbrd_28709.sql` | untriaged_repeated | analyze | resolved | - (TCR `origin` CBRD-28709) | TC가 12-16 01:18Z 엔진 #9210과 함께 추가, #9210이 #9058(CBRD-27790)과 충돌해 05:06Z 엔진 revert #9261 + TC revert(#5114)로 삭제. 실패 20회(PR 17개)는 그 사이 PR run과 develop 커밋 재실행. 현재 develop에 TC 없음. 재추가는 #9260(Draft) |
| `sql/_04_operator_function/_01_all_types/_002_arithmetic_op/cases/1025.sql` | flaky | analyze | pr_caused | - | CTP #820 + `bfe6a0dcd` 답지 통합 cluster. 실패 44 run이 12-16의 `_008_round/1021`과 동일 집합, 실패 TC sha 33개 중 32개가 `bfe6a0dcd` 없음(예외 1건은 PR #7566 feature/package). 마지막 실패 12-14 뒤 333회 통과 |
| `shell/_06_issues/_14_1h/bug_bts_13355/cases/bug_bts_13355.sh` | flaky | analyze | draft_subtask | CBRD-29080 | 현재 판정 로직(0e0b323a47, 12-03) 실패 2회: `used_page` 16,128(run 48399678173), 15,936(run 49698611643) > 13,376. PR #9117 같은 엔진에서 FAIL 뒤 PASS. 12-02~12-07 실패 9회는 이전 판정 로직 TC 브랜치(범위 밖) |
| `shell/_35_cherry/issue_21654_server_side_loaddb/with_dml_2/cases/with_dml_2.sh` | flaky | analyze | draft_subtask | CBRD-29081 | 실패 2회(run 49430176254, 49795178461)가 기록 중 가장 빠른 실행(22초, 통과 23.5~42.4초). scenario 2 `delete`가 중단되지 않고 성공해 행 수 불일치. 같은 엔진·TC 커밋에서 PASS 혼재 |

## 자동 승인됨 (Step 7에서 실행)

게이트 결과: 두 초안 모두 중복 후보 없음(`cubrid-jira-dup candidate-find` 상위 후보는 다른 TC, JIRA 텍스트 검색도 0건), 공유 링크·`just`·도구명 검사 0건, `cubrid-jira create` dry-run 성공, 각각 실패 run 2개.

- 신규 Sub-task 2건 (CBRD-28582 하위, Minor, QA Scenario=Not Required): 생성 완료
  - CBRD-29080 `issues/CBRD-29080-flaky-bug_bts_13355.md`
  - CBRD-29081 `issues/CBRD-29081-flaky-with_dml_2.md`
- Relates 링크: 없음(같은 run에서 함께 실패한 Sub-task나 같은 원인의 열린 이슈 없음)
- CBRD-28582 본문 갱신: 하위 이슈 표에 2건 추가(41 -> 43건), 추적 대상에서 뺀 TC에 2026-12-17 판정 2건 추가(176 -> 178건)
- TCR 쓰기 (명령과 본문은 `results/<id>.json`의 `proposed_commands`)
  - `link --relation tracks` x2 (CBRD-29080, CBRD-29081)
  - `link --relation origin CBRD-28709` x1, `note --reason resolved` x1 (`cbrd_28709.sql`)
  - `note --reason collateral` x1 (`1025.sql`)
- `triage/2026-12`를 `git-tier1-land`로 main에 반영

## 보류

- 보류 초안: 없음
- 참고(자동 실행 안 함): CBRD-28709 수정이 #9260으로 다시 머지되면 `cbrd_28709.sql`도 다시 추가된다. 그때 #9260 이전 develop에 기반한 PR에서 같은 실패가 나면 stale base 동반 실패로 보면 된다.

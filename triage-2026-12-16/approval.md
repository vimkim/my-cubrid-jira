# 2026-12-16 자동 triage 결과 (analyze 대기열)

- 실행: ai3 무인 일일 triage (`--unattended --only analyze`), 대기열 스냅샷 2026-12-15T22:25:57Z (tcc 최신 2026-12-15T21:59:30Z, 경고 없음)
- 대상 EPIC: **CBRD-28582** `[관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)` (기존 EPIC 재사용, 이름 변경 불필요)
- 작업 브랜치: `/home/vimkim/gh/my-cubrid-jira-triage-2026-12` (`triage/2026-12`), sweep `triage-2026-12-16`
- 이전 실행에서 넘어온 보류 초안: 없음
- 대기열 7건(needs_analysis 7, noted_unlinked 0): 신규 Sub-task 3건, JIRA 없는 판정 4건

## TC별 판정

| TC | 버킷 | 단계 | 판정 | JIRA | 근거 요약 |
|---|---|---|---|---|---|
| `sql/_36_guava/cbrd_28114/cases/cbrd_28114.sql` | untriaged_repeated | analyze | real_defect | 신규 `[TC][seems-broken]` Sub-task | TC(#4872)가 CBRD-28116(#8941, `bb02efa3e0`) 머지 11분 전 기준으로 만든 answer라 Case 1 계획의 `v.x is not null` 조건을 기대한다. 머지 이후 42회 모두 실패(PR 27개, develop 13회), 통과 3회는 머지 전 PR #9069 실행뿐 |
| `shell/_06_issues/_11_1h/bug_bts_5342/cases/bug_bts_5342.sh` | flaky | analyze | draft_subtask | 신규 `[TC][flaky]` Sub-task | 실패 7건 중 6건이 자정(KST)을 넘겨 끝났고 모두 CASE 2 삭제 간격 판정 NOK. TC가 `_lginf`의 날짜 필드를 버리고 시각만 `date`에 넘긴다. 1건(run 49436629099)은 CASE 1 아카이브 미삭제로 원인 미확인 |
| `sql/_36_guava/cbrd_27701/cases/cbrd_27701.sql` | flaky | analyze | draft_subtask | 신규 `[TC][flaky]` Sub-task | 같은 엔진 `17a6a8e7c0`에서 PASS 2/FAIL 1, develop push run 49576401410도 실패. 외부 스캔 `i_tb_cd`에 `(bitmap heap scan)`만 붙는다. 12-14부터 실패, CBRD-28060(`b4f3293605`) 시기와 겹침(인과 미확인) |
| `sql/_36_guava/cbrd_26006_float_numeric/_08_query_plan_and_optimization/cases/1_nl_join.sql` | untriaged_repeated | analyze | resolved | - (TCR `fixed_by` CBRD-27187) | 엔진 `3ba0ee2234`(CBRD-27187) 이후 계획 변경, TC `08c851316`(#5081, 12-15)이 answer 갱신. 마지막 실패 run 49533337599(수정 전 TC 브랜치), 이후 약 50회 통과 |
| `sql/_04_operator_function/_05_arighmetic_op/_008_round/cases/1021.sql` | flaky | analyze | pr_caused | - | CTP #820 + `bfe6a0dcd` 답지 통합 cluster. 실패 44 run 모두 `bfe6a0dcd` 없는 TC 브랜치(또는 옛 CTP의 feature/package 1건). `bfe6a0dcd` 포함 TC 브랜치는 통과 522회 |
| `sql/_04_operator_function/_05_arighmetic_op/_010_trunc/cases/1021.sql` | flaky | analyze | pr_caused | - | 위와 같은 run, 같은 원인 |
| `sql/_14_mysql_compatibility_2/_01_string_functions/cases/_014_repeat.sql` | flaky | analyze | pr_caused | - | 노트 이후 실패 1건(PR #9242 run 49515790762)은 같은 shard sql/03의 `cbrd_28775`·`cbrd_28800` core 뒤 -581/-493 연쇄 실패. PR 엔진에 두 수정 없음. develop push 23회 통과 |

## 자동 승인됨 (Step 7에서 실행)

게이트 결과: 세 초안 모두 중복 후보 없음(`cubrid-jira-dup candidate-find` 상위 후보는 다른 TC), 공유 링크·`just`·도구명 검사 0건, `cubrid-jira create` dry-run 성공, 실패 run 2개 이상.

- 신규 Sub-task 3건 (CBRD-28582 하위, Minor, QA Scenario=Not Required): 생성 완료 CBRD-29013(cbrd_28114), CBRD-29014(bug_bts_5342), CBRD-29015(cbrd_27701)
  - `issues/CBRD-29013-seems-broken-cbrd_28114.md`
  - `issues/CBRD-29014-flaky-bug_bts_5342.md`
  - `issues/CBRD-29015-flaky-cbrd_27701.md`
- Relates 링크: cbrd_28114 Sub-task -> CBRD-28114(원 이슈), CBRD-28116(answer와 다른 출력을 만든 변경)
- CBRD-28582 본문 갱신: 하위 이슈 표에 3건 추가(38 -> 41건), 추적 대상에서 뺀 TC에 2026-12-16 판정 4건 추가
- TCR 쓰기
  - `link --relation tracks` x3 (새 Sub-task)
  - `link --relation fixed_by CBRD-27187` x1 (`1_nl_join.sql`)
  - `note --reason resolved` x1 (`1_nl_join.sql`), `note --reason collateral` x3 (`_008_round/1021.sql`, `_010_trunc/1021.sql`, `_014_repeat.sql`). 명령과 본문은 `results/<id>.json`의 `proposed_commands`. `--ref`는 하나만 받으므로 round/trunc는 마지막 실패 run 49237950110만 남긴다
- `triage/2026-12`를 `git-tier1-land`로 main에 반영

## 보류

- 보류 초안: 없음
- 사람 판단 선택 사항(자동 실행 안 함): cbrd_28114는 모든 PR의 SQL 스위트를 실패시키므로 blocker로 등록할지 검토한다. 무인 모드는 `blocker add`를 stale_base·tc_ahead_of_engine에만 허용한다.

```bash
cubrid-tcr blocker add CBRD-29013 --title 'cbrd_28114.sql answer predates CBRD-28116 (bb02efa3e0) MIN/MAX IS NOT NULL change' --culprit tc#4872 --culprit-confidence confirmed --fix-issue CBRD-29013
```

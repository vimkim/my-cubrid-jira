# 2026-12-15 자동 triage 결과 (analyze 대기열)

- 실행: ai3 무인 일일 triage (`--unattended --only analyze`), 대기열 스냅샷 2026-12-14T22:27:47Z (tcc 최신 2026-12-14T19:06:52Z, 경고 없음)
- 대상 EPIC: **CBRD-28582** `[관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)` (기존 EPIC 재사용, 이름 변경 불필요)
- 작업 브랜치: `/home/vimkim/gh/my-cubrid-jira-triage-2026-12` (`triage/2026-12`)
- 이전 실행에서 넘어온 보류 초안: 없음
- 대기열 99건(모두 sql strict flaky, analyze 단계): 신규 JIRA 0건, 기존 이슈 연결 0건, JIRA 없는 판정 99건

## 핵심: 이전 노트 이후 PR 고유 run에서만 다시 실패했다

99개 모두 2026-12-04~2026-12-14에 `--reason collateral`(일부 `other-branch`) 노트가 있던 TC다. 노트 뒤에 실패가 한 번이라도 나면 사유가 풀리므로 다시 대기열에 올랐다. 노트 이후 실패는 아래 run 5개에서만 났고, develop TC 브랜치 실행은 99개 모두 실패 0회다.

| run | PR | 원인 | 대상 TC |
|---|---|---|---|
| 49206629703 | #8926 (merged) | TC 브랜치 86c07eedb8에 bfe6a0dcd(CTP 답지 통합) 없음 | 90개 |
| 49237950110 | #9017 | TC 브랜치 fd0bfc9533에 bfe6a0dcd 없음 | 90개 |
| 49225823403 | #9161 | develop에 없는 PR 엔진 ccf589f081, 같은 run에서 sql TC 수백 개 실패 | 4개 |
| 49216505535 | #9179 | develop에 없는 PR 엔진 bf875ce2e3, sql/03 `_26_2h` 15개 연속 실패. 같은 TC 커밋, 이전 PR 엔진 run 48734396557은 통과 | 7개 |
| 49241771025 | #9134 | develop에 없는 PR 엔진 a52828ae8f, sql/03 11개 실패 | 3개 |

판정: 99개 모두 `pr_caused`, `cubrid-tcr note --reason collateral`. 증거: `evidence/pr_only_cluster/` (`README.md`, `cluster-table.tsv`, shard summary_info 2개)

## TC별 판정

| TC | 버킷 | 단계 | 판정 | JIRA | TCR 쓰기 |
|---|---|---|---|---|---|
| sql TC 85개 (#8926·#9017 stale TC 브랜치만, `evidence/pr_only_cluster/cluster-table.tsv`의 kind=stale) | flaky | analyze | pr_caused | - | note `--reason collateral` x85 |
| `cbrd_28321.sql`, `bug_bts_13090.sql`, `1094.sql` x3 (stale + PR 엔진) | flaky | analyze | pr_caused | - | note `--reason collateral` x5 |
| `cbrd_28255.sql`, `cbrd_28295.sql`, `cbrd_28298.sql`, `cbrd_28325.sql`, `cbrd_28365.sql`, `cbrd_28372.sql` (PR #9179만) | flaky | analyze | pr_caused | - | note `--reason collateral` x6 |
| `_014_repeat.sql`, `_015_substring_index.sql`, `_016_insert.sql` (PR #9134만) | flaky | analyze | pr_caused | - | note `--reason collateral` x3 |

## 자동 승인됨 (Step 7에서 실행)

- 신규 JIRA 생성: 없음
- Relates 링크: 없음
- CBRD-28582 본문 갱신: `추적 대상에서 뺀 TC` 절에 2026-12-15 PR 고유 재실패 재확인 문단 추가(건수 175건 그대로, 99개 모두 이미 추적 제외 목록에 있음)
- TCR 쓰기 99건: note `--reason collateral` x99 (명령과 본문은 `results/<id>.json`의 `proposed_commands`)
- `triage/2026-12`를 `git-tier1-land`로 main에 반영

## 보류

- 없음 (보류 초안 0건)

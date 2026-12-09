# 2026-12-10 자동 triage 결과 (analyze 대기열)

- 실행: ai3 무인 일일 triage (`--unattended --only analyze`), 대기열 스냅샷 2026-12-09T22:26:50Z (tcc 최신 2026-12-09T22:04:09Z), develop HEAD `b3d5acc02d`
- 대상 EPIC: **CBRD-28582** `[관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)` (Confirmed, 기존 EPIC 재사용, 이름 변경 불필요)
- 작업 브랜치: `/home/vimkim/gh/my-cubrid-jira-triage-2026-12` (`triage/2026-12`)
- 이전 실행에서 넘어온 보류 초안: 없음
- 대기열 5건: 신규 JIRA 초안 0건. 기존 이슈 연결 3건(CBRD-28643 1건, CBRD-27966 2건), collateral 노트 2건

## TC별 판정

| TC | 버킷 | 단계 | 판정 | 기존 이슈 | TCR 쓰기 |
|---|---|---|---|---|---|
| `sql/_13_issues/_26_2h/cases/cbrd_28643.sql` | untriaged_repeated | analyze | existing | CBRD-28643 (Resolved, 정답 갱신 PR cubrid-testcases#4912 미머지) | link tracks + note |
| `shell/_06_issues/_26_2h/cbrd_27966/cases/cbrd_27966.sh` | untriaged_repeated | analyze | stale_base | CBRD-27966 (Resolved, 수정 #8534 머지) | blocker add + link fixed_by + note |
| `shell/_06_issues/_26_2h/cbrd_27966_1/cases/cbrd_27966_1.sh` | untriaged_repeated | analyze | stale_base | CBRD-27966 | link fixed_by + note (blocker 공유) |
| `sql/_14_mysql_compatibility_2/_01_string_functions/cases/_014_repeat.sql` | flaky | analyze | pr_caused | - | note `--reason collateral` |
| `sql/_14_mysql_compatibility_2/_01_string_functions/cases/_015_substring_index.sql` | flaky | analyze | pr_caused | - | note `--reason collateral` |

### 판정 근거 요약

- **cbrd_28643 (우선 처리 권장)**: CBRD-28642 엔진 커밋 `667c37be36`(#8947, 2026-12-09 06:00Z 머지)이 타입 검사에서 잘린 outer join ON 조건을 `ON 1 <> 0`으로 출력하게 바꿨다. 그래서 Case 5 `--@queryplan`의 Query stmt 줄에 `on ? <> ?`가 붙어 12-07 정답(#4722)과 달라진다. 이 커밋을 포함한 엔진은 51회 모두 실패했고 통과는 0회다. develop HEAD도 포함하므로 develop 기반 PR마다 `test_sql`이 실패한다. 나머지 실패 18건은 CBRD-28643 수정 `d98e2cb888`이 없는 PR 엔진 13건과 같은 shard의 core 뒤 연쇄 실패 5건이다. 정답 한 줄을 고치는 cubrid-testcases#4912(hornetmj, draft)가 이미 CBRD-28643 키로 열려 있어 새 Sub-task는 만들지 않았다. 증거: `triage-2026-12-10/evidence/cbrd_28643/ancestry-28642-667c37be36.tsv`
- **cbrd_27966, cbrd_27966_1**: 2026-12-09 11:00Z에 엔진 수정 #8534와 TC(cubrid-testcases-private-ex#5490)가 함께 머지됐다. 그 뒤 실패는 run 48287340072(PR #9090, 2026-12-08 develop 기반, 수정 `fe7078d4ff` 없음) 1건뿐이고 CBRD-27966 증상(checkdb not vacuumed HEAP record, `vacuum_check_not_vacuumed_rec_header` assert core)과 같다. 수정을 포함한 엔진에서는 14회 모두 통과했다. 해당 PR을 rebase하면 해소된다.
- **_014_repeat, _015_substring_index**: 최근 노트 이후 실패 5 run 모두, 같은 shard sql/03에서 앞선 회귀 TC(cbrd_28569, cbrd_28447, cbrd_28561, cbrd_28629, cbrd_28680)가 cub_server를 core로 죽이고 6~16초 뒤 실행되어 -581/-493/-494/-64로만 정답과 달랐다. 각 PR 엔진에는 해당 crasher의 develop 수정이 없다(`evidence/sql03_cluster/fix-ancestry.txt`). 새 crasher `cbrd_28680.sql`(CBRD-28680 수정 #9053 없음)이 추가되었다.

## 자동 승인됨 (Step 7에서 실행)

- 신규 JIRA 생성: 없음
- Relates 링크: 없음 (CBRD-28643, CBRD-27966 모두 Resolved)
- CBRD-28582 본문 갱신: 기존 이슈 표에 CBRD-28643, CBRD-27966 추가(27건 -> 30건), 추적 제외 TC 문단에 2026-12-10 재확인과 crasher 3개 추가
- TCR 쓰기 9건 (적용 완료, `triage-2026-12-10/tcr-apply.log`):
  - `cubrid-tcr blocker add CBRD-27966 --fix-issue CBRD-27966 --pr engine#8534 --title ...`
  - `cubrid-tcr link` cbrd_27966.sh, cbrd_27966_1.sh `--issue CBRD-27966 --relation fixed_by`
  - `cubrid-tcr link` cbrd_28643.sql `--issue CBRD-28643 --relation tracks`
  - `cubrid-tcr note` cbrd_28643.sql, cbrd_27966.sh, cbrd_27966_1.sh (reason 없음)
  - `cubrid-tcr note` _014_repeat.sql, _015_substring_index.sql `--reason collateral --ref run:48287340072`
- `triage/2026-12`를 `git-tier1-land`로 main에 반영

정확한 명령과 본문은 `triage-2026-12-10/results/<id>.json`의 `proposed_commands`에 있다.

## 보류

- JIRA 초안 보류: 없음
- 사람 판단 필요 (선택):
  - cbrd_28643은 develop 기반 모든 PR의 `test_sql`을 실패시키므로, PR 작성자가 readiness를 볼 수 있게 blocker로 등록할지 정한다. 무인 규칙은 blocker add를 stale_base/tc_ahead_of_engine에만 허용하므로 실행하지 않았다.

    cubrid-tcr blocker add CBRD-28643 --title 'cbrd_28643 answer predates CBRD-28642 ON 1 <> 0 print (#8947); every develop-based PR fails test_sql' --culprit engine#8947 --culprit-confidence confirmed --fix-issue CBRD-28643 --pr tc#4912

  - cubrid-testcases#4912는 draft 상태다. 머지가 늦어지면 PR 작성자(hornetmj)나 CBRD-28643 담당자에게 리뷰 요청을 권한다.

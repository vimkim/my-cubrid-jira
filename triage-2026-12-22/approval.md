# 자동 triage 2026-12-22 승인 요약

- 대상 EPIC: CBRD-28582 (`[관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)`, 기존 재사용)
- 큐: `--only report` 3건 (`needs_analysis` 3, 모두 shell flaky)
- 스냅샷: 2026-12-21T22:24:49Z 생성, tcc 최신 2026-12-21T18:19:29Z, 경고 없음

| TC | bucket | stage | 판정 | JIRA | 중복 후보 |
|---|---|---|---|---|---|
| `shell/_40_guava/cbrd_28802/cases/cbrd_28802.sh` | flaky | analyze | borderline | 새 CBRD Task (flaky-tc) | 없음 (CBRD-29186 등 유사 제목만) |
| `shell/_40_guava/cbrd_26923/cbrd_26923_forms/cases/cbrd_26923_forms.sh` | flaky | analyze | pr_caused | 없음 | - |
| `shell/_06_issues/_17_1h/cbrd_20759/hide_cubrid_replay/cases/hide_cubrid_replay.sh` | flaky | analyze | existing | CUBRIDQA-1136 (Open) | CUBRIDQA-1136, CUBRIDQA-1617(Closed) |

## 자동 승인됨

1. cbrd_28802 (borderline): 판정 3에서 z0·z1k 부분 redo 최대 길이가 16/24로 엇갈림(양방향). 2026-12-16 TC 추가 후 9회 실패(PR 6개 + develop 수동 실행 1회). 중복 없음, 링크·본문 검사 0건, dry-run 성공.
   - `cubrid-jira create --project CBRD --type Task --priority Minor --field 'QA Scenario={"value":"Not Required"}' --label flaky-tc --summary "<H1>" --description-file issues/flaky-2026-12-cbrd_28802.md --yes --output json`
   - `cubrid-jira link <NEW> --type Relates --to CBRD-28582 --yes`
   - `cubrid-jira link <NEW> --type Relates --to CBRD-28802 --yes` (원래 기능 이슈)
   - `cubrid-tcr link shell/_40_guava/cbrd_28802/cases/cbrd_28802.sh --suite shell --issue <NEW> --relation tracks`
2. hide_cubrid_replay (existing): `ps`로 잡은 출력이 비밀번호를 가리기 전 상태로 남는 TC 경쟁 상태. 이 TC를 다뤄 온 열린 CUBRIDQA-1136에 연결.
   - `cubrid-jira link CUBRIDQA-1136 --type Relates --to CBRD-28582 --yes`
   - `cubrid-tcr link ... --issue CUBRIDQA-1136 --relation tracks`, `cubrid-tcr note` (원인 설명)
3. cbrd_26923_forms (pr_caused): 실패 4회는 CBRD-26923 엔진 수정(48c8085da8, 2026-12-11) 전 엔진의 PR, 오류 1회는 PR #9330(CBRD-28848, 메모리 반환 변경) 한 실행의 DWB 대기 assert core(같은 엔진 다른 실행 통과).
   - `cubrid-tcr note ... --reason collateral`
4. CBRD-28582 본문 갱신(CBRD 표 1행, 기존 이슈 표 1행, 제외 TC 1행) 후 `cubrid-jira update CBRD-28582 --description-file issues/CBRD-28582-ci-health-2026-12.md --from markdown --yes`

## 보류

- 없음

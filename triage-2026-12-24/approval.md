# 자동 triage 2026-12-24 승인 요약

- 대상 EPIC: CBRD-28582 (`[관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)`, 기존 재사용)
- 큐: `--only report` 15건 (`needs_analysis` 15, shell 9 / sql 6, 모두 flaky)
- 스냅샷: 2026-12-23T22:27:22Z 생성, tcc 최신 2026-12-23T21:57:50Z, 경고 없음
- 이전 실행에서 넘어온 보류 초안: 없음

| TC | 판정 | JIRA | 중복 후보 |
|---|---|---|---|
| `_enhance_b2.sh` | tc_defect | 새 CUBRIDQA Task (flaky-tc) | 없음 |
| `bug_bts_5933.sh` | tc_defect | 새 CUBRIDQA Task (flaky-tc) | 없음 |
| `bug_bts_10041.sh` | borderline | 새 CBRD Task (flaky-tc) | 없음 |
| `cbrd_28286.sh` | existing | CBRD-29297 (Open, `tracks`) | CBRD-29297 |
| `cbrd_24409.sh`, `cbrd_20696.sh`, `cbrd_23708.sh`, `cbrd_26796_cubrid.sh`, `cbrd_23843_3.sh` | pr_caused | 없음 | - |
| `11087_1.sql`, `11087_3.sql`, `cbrd_27819.sql`, `cbrd_28289.sql`, `cbrd_28247_derived_table.sql`, `cbrd_27993.sql` | pr_caused | 없음 | - |

## 자동 승인됨

1. CUBRIDQA Task 2건(`_enhance_b2`, `bug_bts_5933`)과 CBRD Task 1건(`bug_bts_10041`, `QA Scenario: Not Required`) 생성(`--priority Minor --label flaky-tc`). 세 건 모두 실패 실행 2개 이상, 중복 없음, 링크·본문 검사 0건, dry-run 성공.
2. 새 이슈 3건과 CBRD-29297을 각각 CBRD-28582와 `Relates`로 연결. `_enhance_b2` 이슈는 CBRD-27951과도 연결.
3. EPIC 본문에 새 이슈 3건, 기존 이슈 1건, 뺀 TC 11개를 기록해 갱신.
4. `cubrid-tcr link --relation tracks` 4건, `cubrid-tcr note --reason collateral` 11건.

## 보류

- 없음

## 실행 결과

- 생성: CUBRIDQA-1827 (`_enhance_b2`), CUBRIDQA-1828 (`bug_bts_5933`), CBRD-29366 (`bug_bts_10041`)
- `Relates`: 위 3건과 CBRD-29297 -> CBRD-28582, CUBRIDQA-1827 -> CBRD-27951
- EPIC CBRD-28582 본문 갱신
- TC 레지스트리: link 4건, note 11건

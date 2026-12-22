# 자동 triage 2026-12-23 승인 요약

- 대상 EPIC: CBRD-28582 (`[관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)`, 기존 재사용)
- 큐: `--only report` 17건 (`needs_analysis` 17, shell 15 / sql 2, 모두 flaky)
- 스냅샷: 2026-12-22T22:25:25Z 생성, tcc 최신 2026-12-22T21:52:49Z, 경고 없음
- 이전 실행에서 넘어온 보류 초안: 없음

| TC | 판정 | JIRA | 중복 후보 |
|---|---|---|---|
| `bug_bts_825.sh` | tc_defect | 새 CUBRIDQA Task (flaky-tc) | 없음 |
| `_06_partition_extend.sh` | tc_defect | 새 CUBRIDQA Task (flaky-tc) | 없음 |
| `cbrd_27509.sql` | tc_defect | 새 CUBRIDQA Task (flaky-tc) | 없음 (CBRD-28872는 다른 TC의 같은 유형) |
| `cbrd_27019.sh` | tc_defect | 새 CUBRIDQA Task (flaky-tc) | 없음 |
| `cbrd_29180.sh` | tc_defect | 새 CUBRIDQA Task (flaky-tc) | 없음 (CBRD-29180은 원래 결함, Resolved) |
| `bug_bts_6809.sh` | existing | CBRD-29180 (Resolved, `fixed_by`) | CBRD-29180 |
| `cbrd_20149_xasl.sh`, `cbrd_20149_ddl.sh`, `cbrd_20149_cache_clones.sh`, `cbrd_20149_cache_work.sh`, `cbrd_20149_filter.sh`, `cbrd_20149_recompile.sh`, `cbrd_20510.sh` | pr_caused | 없음 | - |
| `cbrd_23708.sh`, `cbrd_24180.sh` | pr_caused | 없음 | - |
| `bug_bts_15529.sh`, `bug_bts_13697.sql` | pr_caused | 없음 | - |

## 자동 승인됨

1. CUBRIDQA Task 5건 생성(`--priority Minor --label flaky-tc`): `issues/CUBRIDQA-1820`~`1824` (bug_bts_825, _06_partition_extend, cbrd_27509, cbrd_27019, cbrd_29180). 다섯 건 모두 실패 실행 2개 이상, 중복 없음, 링크·본문 검사 0건, dry-run 성공.
2. 새 이슈 5건을 각각 CBRD-28582와 `Relates`로 연결.
3. EPIC 본문에 새 이슈 5건, 기존 이슈 1건, 뺀 TC 11개를 기록해 갱신.
4. `cubrid-tcr link` 6건(`tracks` 5, `fixed_by` 1), `cubrid-tcr note --reason collateral` 11건.

## 보류

- 없음

## 실행 결과

- 생성: CUBRIDQA-1820 (`bug_bts_825`), CUBRIDQA-1821 (`_06_partition_extend`), CUBRIDQA-1822 (`cbrd_27509`), CUBRIDQA-1823 (`cbrd_27019`), CUBRIDQA-1824 (`cbrd_29180`)
- 추가 `Relates`: 1822 -> CBRD-27509, 1823 -> CBRD-27019, 1824 -> CBRD-29180
- EPIC CBRD-28582 본문 갱신

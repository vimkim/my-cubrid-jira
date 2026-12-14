# 2026-12-15 analyze 대기열: PR 고유 재실패 cluster (sql TC 99개)

대기열 스냅샷 2026-12-14T22:27:47Z (tcc 최신 2026-12-14T19:06:52Z). 99개 모두 sql strict flaky이고, 모두 이전 `--reason collateral`(일부 `other-branch`) 노트가 있었다. 노트 뒤에 다시 실패해 사유가 풀리면서 대기열에 다시 올랐다.

노트 이후 실패는 아래 run 5개에서만 났다. develop TC 브랜치 실행은 99개 모두 노트 이후 실패 0회다.

| run | PR | 엔진 | TC 커밋 | 구분 | 근거 |
|---|---|---|---|---|---|
| 49206629703 | #8926 (merged) | 21b49d9962 | 86c07eedb8 | stale TC 브랜치 | `git merge-base --is-ancestor bfe6a0dcd 86c07eedb8` 실패 (CTP 답지 통합 이전) |
| 49237950110 | #9017 (open) | d543391692 | fd0bfc9533 | stale TC 브랜치 | bfe6a0dcd 없음 |
| 49225823403 | #9161 (open) | ccf589f081 | 4e19a8e4fc | PR 엔진 | TC는 bfe6a0dcd 포함. 같은 run에서 sql TC 수백 개 실패(shard 00·05만 280건) |
| 49216505535 | #9179 (open) | bf875ce2e3 | d9ebe4ae89 | PR 엔진 | sql/03에서 `_26_2h`의 cbrd_28247_derived_table.sql~cbrd_28393.sql 15개가 연속 nok. 같은 TC 커밋으로 이전 PR 엔진 cfabb4b68d를 돌린 run 48734396557은 통과 |
| 49241771025 | #9134 (open) | a52828ae8f | d0119c93f2 | PR 엔진 | TC는 bfe6a0dcd 포함. sql/03에서 11개 nok(`_14_mysql_compatibility_2` 문자열 함수 6개 연속, `_001_year.sql`, `_26_2h` 4개) |

세 PR 엔진 커밋(bf875ce2e3, a52828ae8f, ccf589f081)은 develop에 없다.

판정: 99개 모두 `pr_caused`, `cubrid-tcr note --reason collateral`. TC별 수치는 `cluster-table.tsv`, 노트 본문은 `../../results/<id>.json`의 `tcr.body`에 있다. 생성 스크립트: `build_results.py`.

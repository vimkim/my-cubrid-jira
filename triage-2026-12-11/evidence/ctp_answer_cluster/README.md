# CTP 답지 통합 이후 stale tc/pr-N 브랜치 실패 (2026-12-11 triage)

- 대기열 137건 중 sql flaky 130건이 2026-12-10에 한꺼번에 strict flaky로 잡혔다.
- 원인: CUBRID/cubrid-testtools#820 (CTP, CCI 출력 형식을 JDBC와 같게)과 CUBRID/cubrid-testcases#4938 (`bfe6a0dcd`, [CUBRIDQA-1704], sql `.answer_cci` 2,170개 삭제와 답지 153개 수정)이 2026-12-10 07:56Z에 함께 머지됐다.
  PR CI는 PR마다 `tc/pr-N` TC 브랜치를 쓴다. 이 브랜치가 `bfe6a0dcd` 이전 develop 기반이면, 새 CTP로 실행될 때 옛 답지와 비교해 실패한다.
  CI runner마다 새 CTP를 받는 시점이 달랐다(첫 실패: shard 03 계열 08:58Z, shard 01 계열 13:38Z). 그래서 같은 엔진·TC 커밋에서 PASS와 FAIL이 섞여 strict flaky로 보였다.
- 판별 (`classify.py`, cubrid-tcc history 14일):
  - CTP 머지 이후 실패 1,762회는 모두 `bfe6a0dcd`가 없는 TC 브랜치에서 났다.
  - `bfe6a0dcd`를 포함한 TC 브랜치에서는 실패 0회, 통과 3,609회다.
  - 엔진 커밋 ancestry로는 PASS와 FAIL이 갈리지 않는다(`/tmp` 분석 1002.sql 표, develop 최근 7개 커밋 기준).
- 조치: 실패한 PR의 `tc/pr-N` 브랜치를 최신 cubrid-testcases develop 위로 rebase하거나 develop을 merge한다. 엔진이나 TC 결함은 없다.
- 판정: 130건 모두 `pr_caused`. `cubrid-tcr note --reason collateral`을 남기고 JIRA 이슈는 만들지 않는다.
- 별건: medium `_02_xtests` 3건은 `bfe6a0dcd`가 medium을 건드리지 않아 원인이 다르다(별도 결과 파일).

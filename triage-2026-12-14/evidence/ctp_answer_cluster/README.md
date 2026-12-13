# CTP 답지 통합 cluster 재확인 (2026-12-14 triage)

- 대기열 155건 중 sql flaky 143건은 2026-12-11 triage에서 `--reason collateral` 노트를 받은 CTP 답지 통합 cluster(130건)와, 같은 원인으로 뒤늦게 strict flaky가 된 13건(`_14_mysql_compatibility_2` float/int 변환, var_pop/var_samp, `queryPlan_r30`)이다.
- 노트 사유는 노트 이후 TC가 다시 실패하면 풀린다. 12-11 이후에도 stale `tc/pr-N` 브랜치에서 실패가 계속되어 대기열로 돌아왔다.
- 판별 (`classify.py`, `build_results.py`, cubrid-tcc history 2026-11-30 이후, 기준 시각 2026-12-10T23:00Z):
  - 실패 3,422회 중 3,265회는 cubrid-testcases `bfe6a0dcd`가 없는 TC 브랜치에서 났다. develop dispatch run 48580370930도 TC `765a89ca6`(bfe6a0dcd 이전)으로 실행됐다.
  - 나머지 157회는 PR 고유 대량 실패 run 3개에서만 났다.
    - PR #7566 (feature/package, 엔진 `c9fc452e18`이 develop에 없음) run 48583768219: run 전체 165건 실패
    - PR #9206 (열린 PR) run 49121607663: run 전체 312건 실패
    - PR #9122 run 48717082915 shard 00: 10건, `tc/pr-9122` 브랜치가 삭제되어 TC 커밋을 확인할 수 없음
  - `bfe6a0dcd`를 포함한 TC 브랜치에서는 이 PR 고유 run을 빼면 실패 0회, 통과 28,178회(TC별 합)다.
- 판정: 143건 모두 `pr_caused`, `cubrid-tcr note --reason collateral`. JIRA 이슈는 만들지 않는다.
- 조치(사람): 실패한 PR의 `tc/pr-N` 브랜치를 최신 cubrid-testcases develop 위로 rebase한다. 이 cluster는 stale TC 브랜치를 쓰는 열린 PR이 남아 있는 동안 매일 대기열로 돌아온다. blocker로 등록하면 반복을 줄일 수 있다(2026-12-11 approval.md의 `blocker add` 제안 참조, 무인 범위 밖).
- 파일: `cluster-table.tsv`(TC별 수치), `classify.json`, `list.tsv`, 원본 history JSON은 92MB라 repo 밖 `~/.local/state/cubrid-tc-health/auto-triage/2026-12-14/ctp-cluster-hist.tar.gz`에 두었다.

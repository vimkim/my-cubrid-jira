# 2026-12-11 자동 triage 결과 (analyze 대기열)

- 실행: ai3 무인 일일 triage (`--unattended --only analyze`), 대기열 스냅샷 2026-12-10T22:26:00Z (tcc 최신 2026-12-10T22:02:53Z), develop HEAD `76748341be`
- 대상 EPIC: **CBRD-28582** `[관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)` (기존 EPIC 재사용, 이름 변경 불필요)
- 작업 브랜치: `/home/vimkim/gh/my-cubrid-jira-triage-2026-12` (`triage/2026-12`)
- 이전 실행에서 넘어온 보류 초안: 없음
- 대기열 137건: 신규 Sub-task 4건(TC 6개), JIRA 없는 판정 131건

## 핵심: CTP 답지 통합으로 sql TC 130개가 한꺼번에 flaky로 잡혔다

CUBRID/cubrid-testtools#820(CTP, CCI 출력 형식을 JDBC와 같게)과 cubrid-testcases#4938(`bfe6a0dcd`, [CUBRIDQA-1704], sql `.answer_cci` 2,170개 삭제·답지 153개 수정)이 2026-12-10 07:56Z에 함께 머지됐다. PR CI는 PR별 `tc/pr-N` TC 브랜치를 쓰는데, 이 브랜치가 `bfe6a0dcd` 이전 develop 기반이면 새 CTP에서 옛 답지와 비교되어 실패한다. 러너마다 새 CTP를 받은 시점이 달라 같은 엔진·TC 커밋에서 PASS와 FAIL이 섞였고, 그래서 strict flaky로 분류됐다.

- CTP 머지 이후 130개 TC의 실패 1,762회는 모두 `bfe6a0dcd`가 없는 TC 브랜치에서 났다. `bfe6a0dcd`를 포함한 TC 브랜치에서는 실패 0회, 통과 3,609회다.
- 엔진 커밋 ancestry로는 갈리지 않는다. 엔진·TC 결함이 아니므로 JIRA 이슈를 만들지 않고 `cubrid-tcr note --reason collateral`만 남긴다.
- 조치(사람): 실패하는 PR 작성자에게 `tc/pr-N` 브랜치를 최신 cubrid-testcases develop 위로 rebase하도록 안내한다. 증거: `triage-2026-12-11/evidence/ctp_answer_cluster/` (`README.md`, `cluster-table.tsv`)
- medium은 `bfe6a0dcd`가 건드리지 않아 답지가 갱신되지 않았다. 그래서 medium `_02_xtests` 3개는 TC 브랜치와 관계없이 새 CTP에서 매번 실패한다(아래 Sub-task).

## TC별 판정

| TC | 버킷 | 단계 | 판정 | JIRA | TCR 쓰기 |
|---|---|---|---|---|---|
| `shell/_06_issues/_26_2h/cbrd_28399/cases/cbrd_28399.sh` | untriaged_repeated | analyze | real_defect | 신규 `[TC][seems-broken]` Sub-task, Relates CBRD-28399, CBRD-28312 | link tracks(+signature), link origin CBRD-28399, note |
| `sql/_13_issues/_26_2h/cases/cbrd_28680.sql` | untriaged_repeated | analyze | real_defect | 신규 `[TC][seems-broken]` Sub-task, Relates CBRD-28680, CBRD-27980 | link tracks, note |
| `medium/_02_xtests/cases/6670.sql` 외 2개(`num_minmax.sql`, `test_to_number_QA.sql`) | flaky | analyze | draft_subtask (원인은 CTP 출력 형식 변경 뒤 medium 답지 미갱신) | 신규 `[TC][flaky]` Sub-task 1건에 3개 TC, Relates CUBRIDQA-1704 | link tracks x3 |
| `sql/_13_issues/_19_1h/cases/cbrd_22721.sql` | flaky | analyze | draft_subtask | 신규 `[TC][flaky]` Sub-task | link tracks |
| `sql/_13_issues/_26_2h/cases/cbrd_28325.sql` | flaky | analyze | pr_caused | - | note `--reason other-branch` |
| sql TC 130개 (`evidence/ctp_answer_cluster/cluster-table.tsv`) | flaky | analyze | pr_caused | - | note `--reason collateral` x130 |

### 판정 근거 요약

- **cbrd_28399.sh**: 간헐 실패가 아니다. CBRD-28312(PR #9033, develop `a8903508d3`)가 서버 DML 레코드 버퍼를 스레드별 16KB 버퍼로 바꾼 뒤 12400바이트 행이 그 버퍼에 들어가, failsize 주입으로 기대한 12400/12404바이트 malloc이 일어나지 않는다. `a8903508d3` 포함 엔진 107 FAIL / 0 PASS(develop 8회 포함), CBRD-28399 수정만 포함한 엔진 211 PASS / 0 FAIL. 2026-12-10 노트의 reason `unstable`은 잘못 적용되었으므로 새 노트로 바로잡는다. CBRD-28312 담당자는 vimkim이다.
- **cbrd_28680.sql**: CBRD-27980(NATURAL JOIN 공통 컬럼 병합, 엔진 `8f9d0b64d7` #8992)이 `SELECT *` 결과를 3열로 바꿨다. Case 10의 `select * ... order by 1, 4`가 -494로 실패한다. 이 TC는 CBRD-27980 TC 수정(#4817)보다 하루 먼저 들어와 갱신 대상에서 빠졌다. `8f9d0b64d7` 포함 엔진 73 run 전부 실패, develop 기반 실행도 실패하므로 rebase로 해결되지 않는다.
- **medium `_02_xtests` 3개**: CTP #820 jar 배포(08:01Z) 이후 medium을 실행한 66 run이 TC·엔진 커밋과 관계없이 모두 실패했고, 옛 CTP로 실행한 3 run만 통과했다. 답지에 남은 `1.11111111E12`, `0E-10` 등 지수 표기가 새 CTP 출력과 다르다. 원인과 수정이 같으므로 Sub-task 1건에 3개 TC를 묶었다.
- **cbrd_22721.sql**: 14일 2회 실패 / 2,035회 통과. BENCHMARK 실행 시간을 0이나 다른 BENCHMARK 결과와 비교하는 TC라 시간 측정 해상도·부하에 따라 뒤집힐 수 있다. 실패 소요 시간이 정상 범위이고 한 run에서는 shard 유일 실패라 연쇄 실패가 아니다.
- **cbrd_28325.sql**: 2026-12-08 노트 이후 유일한 실패는 develop이나 PR head에 없는 실험용 엔진 `749cf28b9d`를 수동 `dispatch all`한 run 48513700992(같은 shard 87개 실패)다.

## 자동 승인됨 (Step 7에서 실행)

- 신규 JIRA Sub-task 4건 (생성 완료: CBRD-28826 cbrd_28399, CBRD-28827 cbrd_28680, CBRD-28828 medium _02_xtests 3개, CBRD-28829 cbrd_22721):
  - `issues/seems-broken-2026-12-cbrd_28399.md`
  - `issues/seems-broken-2026-12-cbrd_28680.md`
  - `issues/flaky-2026-12-6670.md`
  - `issues/flaky-2026-12-cbrd_22721.md`
- Relates 링크 5건: cbrd_28399 Sub-task - CBRD-28399, CBRD-28312 / cbrd_28680 Sub-task - CBRD-28680, CBRD-27980 / 6670 Sub-task - CUBRIDQA-1704
- CBRD-28582 본문 갱신: Sub-task 표 27건 -> 31건, 추적 제외 TC에 CTP 답지 통합 130건 문단과 cbrd_28325 재확인 추가
- TCR 쓰기 140건 (적용 완료, `triage-2026-12-11/tcr-apply.log`): link tracks 6건 + origin 1건, note 133건(collateral 130, other-branch 1, 사유 없음 2)
- `triage/2026-12`를 `git-tier1-land`로 main에 반영

정확한 명령과 노트 본문은 `triage-2026-12-11/results/<id>.json`의 `proposed_commands`에 있다.

## 보류

- JIRA 초안 보류: 없음
- 사람 판단 필요 (선택):
  - CTP 답지 통합 건은 stale `tc/pr-N`을 쓰는 열린 PR 전부의 `test_sql`을 실패시킨다. PR 작성자가 readiness에서 바로 알 수 있게 blocker로 등록할지 정한다. 무인 규칙은 blocker add를 stale_base/tc_ahead_of_engine에만 허용하므로 실행하지 않았다.

    cubrid-tcr blocker add CUBRIDQA-1704 --title 'PR tc/pr-N branches predating cubrid-testcases bfe6a0dcd (CTP answer consolidation, cubrid-testtools#820) fail test_sql; rebase the TC branch' --fix-issue CUBRIDQA-1704 --pr tc#4938

  - medium `_02_xtests` 답지는 QA(CTP 담당)가 갱신하는 편이 자연스럽다. 새 Sub-task 대신 CUBRIDQA-1704에 댓글로 알리는 방안도 있다(다른 이슈 댓글은 무인 승인 범위 밖).
  - `tc/pr-9133`에 cbrd_28399, cbrd_28680, medium 3개 TC를 임시 삭제하는 `[TEMP, revert before merge]` 커밋이 있다. 각 Sub-task가 해결되면 되돌려야 한다.
  - CBRD-28680 본문이 인용한 `cbrd_27378_oracle`의 같은 형태 질의(`select * ... natural join ... order by 1, 4`)도 CBRD-27980 뒤 실패할 수 있다. 확인하지 않았다.

# 2026-12-14 자동 triage 결과 (analyze 대기열)

- 실행: ai3 무인 일일 triage (`--unattended --only analyze`), 대기열 스냅샷 2026-12-13T22:29:03Z (tcc 최신 2026-12-13T21:57:18Z)
- 대상 EPIC: **CBRD-28582** `[관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)` (기존 EPIC 재사용, 이름 변경 불필요)
- 작업 브랜치: `/home/vimkim/gh/my-cubrid-jira-triage-2026-12` (`triage/2026-12`)
- 이전 실행에서 넘어온 보류 초안: 없음
- 대기열 155건: 신규 Sub-task 4건(TC 5개), 기존 이슈 연결 3건, JIRA 없는 판정 147건

## 핵심: CTP 답지 통합 cluster가 다시 대기열에 올랐다 (sql 143건)

2026-12-11에 `--reason collateral` 노트를 남긴 sql TC 130개가, 노트 이후에도 오래된 `tc/pr-N` 브랜치에서 계속 실패해 다시 대기열에 올랐다. 같은 원인으로 뒤늦게 strict flaky가 된 13개(`_14_mysql_compatibility_2` float/int 변환, var_pop/var_samp, `queryPlan_r30.sql`)도 더해졌다.

- 2026-12-11 이후 실패 3,422회 중 3,265회는 cubrid-testcases `bfe6a0dcd`(CUBRIDQA-1704)가 없는 TC 브랜치에서 났다. develop dispatch run 48580370930도 TC `765a89ca6`(bfe6a0dcd 이전)으로 실행됐다.
- 나머지 157회는 develop과 무관한 PR 고유 대량 실패 run 3개에서만 났다: PR #7566 (feature/package, run 48583768219, 165건), PR #9206 (run 49121607663, 312건), PR #9122 (run 48717082915 shard 00, TC 브랜치 삭제로 커밋 확인 불가).
- `bfe6a0dcd`를 포함한 TC 브랜치에서는 이 run들을 빼면 실패가 없다.
- 판정: 143건 모두 `pr_caused`, `cubrid-tcr note --reason collateral`. 증거: `evidence/ctp_answer_cluster/` (`README.md`, `cluster-table.tsv`)

## TC별 판정

| TC | 버킷 | 단계 | 판정 | JIRA | TCR 쓰기 |
|---|---|---|---|---|---|
| sql TC 143개 (`evidence/ctp_answer_cluster/cluster-table.tsv`) | flaky | analyze | pr_caused | - | note `--reason collateral` x143 |
| `shell/_40_guava/cbrd_28482/cases/cbrd_28482.sh` | untriaged_repeated | analyze | stale_base (TC 쪽 stale) | 기존 CBRD-28604 (Resolved) | blocker add CBRD-28604, link fixed_by CBRD-28604, link origin CBRD-28482, note `--reason resolved` |
| `shell/_06_issues/_26_2h/cbrd_27287/cases/cbrd_27287.sh` | flaky | analyze | existing | CBRD-28782 (Develop), EPIC Relates 추가 | link tracks, link origin CBRD-27287, note |
| `shell/_40_guava/cbrd_26896/cbrd_26896_d/cases/cbrd_26896_d.sh` | flaky | analyze | existing | CBRD-28592 (EPIC Sub-task) | link tracks, note |
| `shell/_01_utility/_38_csql/_enhance_csql03/cases/_enhance_csql03.sh` | flaky | analyze | draft_subtask | 신규 CBRD-28869 | link tracks |
| `shell/_06_issues/_11_2h/bug_bts_6279/cases/bug_bts_6279.sh` | flaky | analyze | draft_subtask | 신규 CBRD-28870, Relates CBRD-28589 | link tracks |
| `shell/_39_fig_cake/cbrd_25282/check_option/cases/check_option.sh` | flaky | analyze | draft_subtask | 신규 CBRD-28871, Relates CBRD-28240 | link tracks |
| `medium/_02_xtests/cases/joins10.sql`, `joins12.sql` | flaky | analyze | draft_subtask (1건으로 묶음) | 신규 CBRD-28872 | link tracks x2 |
| `sql/_13_issues/_26_2h/cases/cbrd_28255.sql` | flaky | analyze | pr_caused | - | note `--reason collateral` |
| `sql/_36_guava/cbrd_28130/cases/cbrd_28130.sql` | flaky | analyze | pr_caused | - | note `--reason other-branch` |
| `sql/_36_guava/cbrd_27299/cases/cbrd_27299_plcsql.sql` | flaky | analyze | pr_caused | - | note `--reason collateral` |
| `sql/_36_guava/cbrd_27428/cases/cbrd_27428.sql` | flaky | analyze | pr_caused | - | note `--reason other-branch` |

### 판정 근거 요약

- **cbrd_28482.sh**: CBRD-28604(#9018, `6d83da97f7`, 2026-12-10)가 보관 컴파일을 약 35KB에서 20KB로 줄여 검증 71의 RSS 증가량이 하한 24576KB 아래(20.7~21.7MB)로 내려갔다. TC 수정 `38d87a740`(cubrid-testcases-private-ex #5760, 2026-12-11)이 하한을 14336KB로 낮춘 뒤, 이 수정을 포함한 TC로 돈 실행은 101 PASS / 0 FAIL이다. 이후 실패는 develop `6d83da97f7`..`48c8085da8` 기반 PR의 `tc/pr-N` 브랜치와 같은 구간 develop 재실행(2026-12-12 dispatch 17건)뿐이다. 2026-12-10 노트의 `unstable` 사유는 잘못 적용되어 새 노트로 바로잡았다.
- **cbrd_27287.sh**: strict flaky(14일 74 FAIL / 432 PASS, develop dispatch에서도 실패). 표본 16건 모두 fix 확인 라운드 하나가 "only the callback channel may wait"로 NOK. CBRD-28782(수정 PR #9175 진행 중)가 같은 엔진 경로를 다룬다.
- **cbrd_26896_d.sh**: `port 47402 (qr_dml) is already in use`로 DB 생성 전에 실패. CBRD-28592(cbrd_26896_b)와 같은 고정 포트 대역 충돌. 다른 1회는 1,178건이 함께 실패한 run의 collateral.
- **_enhance_csql03.sh**: develop 기반 PR 4회, 매번 shard 유일 실패이고 검사 4만 NOK(`2(...)` 행 3개 > 기준 2개). 백그라운드 csql 종료를 기다리지 않는 TC 경쟁 상태로 추정.
- **bug_bts_6279.sh**: `ps | grep 6279 | ... | grep -v *.sh` 뒤 `kill -9`가 이름에 6279가 들어간 CI 러너 임시 스크립트까지 종료해 `NOK blank result`. 기대 발생률 약 0.15%, 관측 0.1%.
- **check_option.sh**: CBRD-28240 이후 케이스 62만 8회 NOK(같은 변경 포함 실행 421회 통과). unload·행 수·DDL 대기 확인은 모두 정상이고 rc 파일 수정 시각 비교(`-nt`)만 실패. 나머지 10회는 CBRD-28240 절반만 가진 PR(rebase 필요)과 그 이전 실패 1회.
- **joins10.sql, joins12.sql**: CTP 변경과 무관(답지 2022년 이후 변경 없음). `_02_xtests` 케이스 단위 재실행 10회 모두 실패, 디렉터리 단위 493회 모두 통과. ORDER BY 없는 두 행의 순서만 반대. PR #9133에서 같은 엔진·TC 커밋으로 두 방식 결과가 갈렸다.
- **cbrd_28255.sql**: PR #9178 run 48736608393 sql/03에서 바로 앞 `cbrd_28247_derived_table.sql`이 실패한 동반 실패, PR head에 CBRD-28247 수정 없음.
- **cbrd_28130.sql, cbrd_27428.sql**: feature/package 엔진(PR #7566, 기반 PR #8767, #8648)에서만 실패.
- **cbrd_27299_plcsql.sql**: 실패 2회 모두 같은 shard 대량 실패 run(PR #8528 397건, PR #7566 sql/09 33건, 같은 엔진 재실행은 통과).

## 자동 승인됨 (Step 7에서 실행)

- 신규 JIRA Sub-task 4건 (생성 완료, 모두 QA Scenario = Not Required):
  - CBRD-28869 `issues/CBRD-28869-flaky-enhance_csql03.md`
  - CBRD-28870 `issues/CBRD-28870-flaky-bug_bts_6279.md`
  - CBRD-28871 `issues/CBRD-28871-flaky-check_option.md`
  - CBRD-28872 `issues/CBRD-28872-flaky-joins10-joins12.md`
- Relates 링크 3건: CBRD-28871 - CBRD-28240, CBRD-28870 - CBRD-28589, CBRD-28582 - CBRD-28782
- CBRD-28582 본문 갱신: Sub-task 31건 -> 35건, 기존 이슈 30건 -> 33건, 추적 제외 158건 -> 174건(CTP cluster 재확인 문단, feature/package·동반 실패 TC 추가)
- TCR 쓰기 161건 (적용 완료, `triage-2026-12-14/tcr-apply.log`): note 150건(collateral 145, other-branch 2, resolved 1, 사유 없음 2), link 10건(tracks 7, fixed_by 1, origin 2), blocker add 1건(CBRD-28604)
- `triage/2026-12`를 `git-tier1-land`로 main에 반영

정확한 명령과 노트 본문은 `triage-2026-12-14/results/<id>.json`의 `proposed_commands`에 있다.

## 보류

- JIRA 초안 보류: 없음
- 사람 판단 필요 (선택):
  - CTP 답지 통합 cluster는 오래된 `tc/pr-N`을 쓰는 열린 PR이 남아 있는 한 매일 대기열로 돌아온다(12-11 130건, 12-14 143건). PR 작성자에게 TC 브랜치 rebase를 안내하거나 blocker로 등록할지 정한다. 무인 규칙은 blocker add를 stale_base/tc_ahead_of_engine에만 허용하므로 실행하지 않았다.

    cubrid-tcr blocker add CUBRIDQA-1704 --title 'PR tc/pr-N branches predating cubrid-testcases bfe6a0dcd (CTP answer consolidation, cubrid-testtools#820) fail test_sql; rebase the TC branch' --fix-issue CUBRIDQA-1704 --pr tc#4938

  - CBRD-28592에 `cbrd_26896_d.sh`도 같은 포트 대역 충돌로 실패했다는 댓글을 남길지 정한다(다른 이슈 댓글은 무인 승인 범위 밖). 근거: run 48726150583 (PR #9100, shell/34).
  - CBRD-28782 담당자에게 `cbrd_27287.sh`가 develop 전체 실행에서도 약 14% 실패한다는 사실을 알릴지 정한다.


---

# 2026-12-14 오후 재스윕 결과 (`triage-snapshot-afternoon.json`)

- 실행: `2026-12-14 12:56 KST` 기준 (`cubrid-tc-health triage --no-fallback --json`, tcc 최신 `2026-12-14T02:58:52Z`)
- 대상 EPIC: **CBRD-28582** `[관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)`
- 대기열 174건(`needs_analysis` 149 + `noted_unlinked` 25):
  - `flaky/sql` 143건: 07:49 KST 스윕과 완전히 동일한 CTP 답지 통합 cluster 143건이 PR #9112 (`run 49189045078`, `tc_branch=tc/pr-9112`, `tc_sha=a5760d8978a6`, `bfe6a0dcd` 미포함)에서 재실패해 다시 대기열에 올랐다.
  - `untriaged_repeated/sql` 4건(`cbrd_26006_float_numeric`): `CUBRID/cubrid-testcases#3208`(`7d3d3fea23`, `2026-12-14T01:10:56Z` 머지) 이후 PR #9153, #9198, #9111 3건 모두에서 `test_sql` 및 `test_sql_by_cci`가 동일한 DOUBLE·NUMERIC 출력 차이로 3/3 실패. 1건의 `[TC][seems-broken]` Sub-task로 묶어 등록.
  - `flaky/shell` 2건: `cbrd_23990_qcache_overflow.sh` (14일 7 FAIL / 1,646 PASS, 6 PR), `bug_bts_14288.sh` (14일 7 FAIL / 1,650 PASS, 5 PR + develop 2회, 2026-12-10 이후 집중 발생). 각각 `[TC][flaky]` Sub-task 등록.
  - `noted_unlinked` 25건 중 24건은 유효한 사유(`collateral`/`other-branch`) 유지. `shell/_06_issues/_12_2h/bug_bts_6428/cases/bug_bts_6428.sh` 1건만 `--reason`이 비어 있어 `--reason no-issue` 노트 보완.

## 자동 승인됨 (오후 Step 5~8 실행 예정)

- 신규 JIRA Sub-task 3건 (4대 검증 전부 통과, `QA Scenario = Not Required`):
  - `issues/seems-broken-2026-12-cbrd_26006_float_numeric.md` (연계 `Relates` -> `CBRD-26006`)
  - `issues/flaky-2026-12-cbrd_23990_qcache_overflow.md`
  - `issues/flaky-2026-12-bug_bts_14288.md`
- `CBRD-28582` 본문 갱신 (Sub-task 35건 -> 38건, 추적 제외 174건 -> 175건)
- `cubrid-tcr` 쓰기: `cbrd_26006_float_numeric` 4개 `tracks` + `origin CBRD-26006` (8건), `cbrd_23990_qcache_overflow` `tracks` (1건), `bug_bts_14288` `tracks` (1건), `ctp_answer_cluster` 143건 `--reason collateral` 노트 (143건), `bug_bts_6428` `--reason no-issue` 노트 (1건)
- `cubrid-tc-health refresh --wait` 및 `cubrid-tc-health comment-update --issue CBRD-28582 --yes --json`

## 보류

- JIRA 초안 보류: 없음

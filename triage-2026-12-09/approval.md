# 2026-12-09 자동 triage 승인 요청 (analyze 대기열)

- 실행: ai3 무인 일일 triage (`--unattended --only analyze`), 대기열 스냅샷 2026-12-09T05:03:32Z (tcc 최신 2026-12-09T04:51:44Z), develop HEAD `45d07efdc8`
- 대상 EPIC: **CBRD-28582** `[관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)` (Confirmed, 기존 EPIC 재사용, 이름 변경 불필요)
- 작업 브랜치: `/home/vimkim/gh/my-cubrid-jira-triage-2026-12` (`triage/2026-12`, 로컬 커밋만, push 안 함)
- 대기열 5건: JIRA 초안 2건 승인 대기, collateral 3건은 TCR 노트로 종결

## TC별 판정

| TC | 버킷 | 단계 | 판정 | 제안 JIRA / 기존 이슈 | 중복 후보 | 적용한 TCR 쓰기 |
|---|---|---|---|---|---|---|
| `shell/_40_guava/cbrd_27239_binary_format/cbrd_27239_roundtrip/cases/cbrd_27239_roundtrip.sh` | untriaged_repeated | analyze -> noted | real_defect | 신규 Sub-task `[TC][seems-broken] cbrd_27239_roundtrip.sh: unloaddb 경고 로그의 기대 순서가 엔진이 내는 순서와 달라 판정 20~24가 매번 NOK가 된다` | 없음 (CBRD-27239 origin, CBRD-28179 관련만) | note (reason 없음) |
| `shell/_06_issues/_12_2h/bug_bts_7456_1/cases/bug_bts_7456_1.sh` | flaky | analyze -> noted | draft_subtask | 신규 Sub-task `[TC][flaky] bug_bts_7456_1.sh: 고정 sleep 뒤 csql 잔존 판정이 간헐적으로 Failed가 되어 Locks Check Test 하나가 NOK가 된다` | CBRD-28597(형제 TC, Test, 이 TC는 별도 이슈로 처리한다고 명시), CBRD-28589, CBRD-28733 (같은 결함 유형, 다른 TC) | note (reason 없음) |
| `sql/_14_mysql_compatibility_2/_01_string_functions/cases/_014_repeat.sql` | flaky | analyze | pr_caused | 없음 | - | note `--reason collateral` (run 48041281860) |
| `sql/_13_issues/_26_2h/cases/cbrd_28452.sql` | flaky | analyze | pr_caused | 없음 (origin CBRD-28452 링크 기존) | - | note `--reason collateral` (run 48048229527) |
| `sql/_13_issues/_26_2h/cases/cbrd_28455.sql` | flaky | analyze | pr_caused | 없음 (origin CBRD-28455 링크 기존) | - | note `--reason collateral` (run 48048229527) |

### 판정 근거 요약

- **cbrd_27239_roundtrip (우선 처리 권장)**: 2026-12-08 05:53Z에 머지된 TC 커밋 `7171ae45f6`(testcases-private-ex PR #5389)이 추가한 판정 20~24(unloaddb 경고 로그 비교)가 경고를 t_par, t_ref, t_any 순으로 기대하지만 엔진은 t_any, t_par, t_ref 순으로 낸다. 이 TC 리비전으로 돈 69회가 모두 실패(통과 0회, PR 50개 + develop 커밋 직접 실행 15회)했고, 실패 엔진 67개 모두 CBRD-27239 수정 `e7f87ee8e9`를 포함한다. develop 자체에서도 실패하므로 모든 PR의 `test_shell`을 계속 실패시킨다. TC 기대값(또는 순서 무관 비교)을 고칠 담당자: PR #5389 작성자 또는 CBRD-27239 담당자. blocker 제안 없음. 증거: `triage-2026-12-09/evidence/cbrd_27239_roundtrip/findings.txt`
- **bug_bts_7456_1**: 2,338회 중 4회 실패(PR 4개, 엔진 4개, 파드 4개), 실패 shard에서 다른 실패 TC 없음, 같은 엔진·TC 커밋에서 실패/통과 혼재. `locks_check.sh`의 `get_process_status`가 CBRD-28597 수정 전 code_coverage/2와 같은 `ps | grep $PID` 방식이라 같은 거짓 양성으로 추정(호출당 실패율도 거의 같음). CBRD-28597 코멘트가 이 TC를 별도 이슈로 처리한다고 했으나 아직 이슈 없음. 사람 결정 필요: 새 Sub-task로 등록할지, CBRD-28597 담당자에게 확장을 요청할지(형제 TC `bug_bts_7456_3`, isolation_rules `Non_RR_Reads`도 같은 함수 사용).
- **sql/03 collateral 3건**: 최근 노트 이후 실패 4 run(47991853496, 47992994601, 48041281860, 48048229527) 모두 앞선 TC(cbrd_28447, cbrd_28451, cbrd_28566, cbrd_28569)가 cub_server를 core로 죽인 뒤 -581/-493/-494/-995 연결 오류만 난 연쇄 실패이고, 각 PR 엔진에 해당 crasher의 develop 수정(e10902423e, d4b9862fef, 54baa5928d, ce34603339)이 없다. PR #8935는 rebase 후 통과. 증거: `triage-2026-12-09/evidence/sql03_cluster/crasher-table.md`. 참고: develop에 새 crasher TC가 들어올 때마다 stale PR 재실행으로 이 collateral이 반복된다(규칙화 여부는 사람 판단).

## 사람이 실행할 명령 (승인 후)

먼저 각 초안을 `cubrid-jira-dup candidate-find`로 다시 확인한다. 작업 디렉터리: `/home/vimkim/gh/my-cubrid-jira-triage-2026-12`

### 1. cbrd_27239_roundtrip Sub-task

```bash
cubrid-jira create --project CBRD --type Sub-task --parent CBRD-28582 \
  --priority Minor --field 'QA Scenario={"value":"Not Required"}' \
  --summary "[TC][seems-broken] cbrd_27239_roundtrip.sh: unloaddb 경고 로그의 기대 순서가 엔진이 내는 순서와 달라 판정 20~24가 매번 NOK가 된다" \
  --description-file issues/seems-broken-2026-12-cbrd_27239_roundtrip.md --yes --output json
# NEW1 = 생성된 키
cubrid-jira link "$NEW1" --type Relates --to CBRD-27239 --yes
cubrid-tcr link shell/_40_guava/cbrd_27239_binary_format/cbrd_27239_roundtrip/cases/cbrd_27239_roundtrip.sh --suite shell --issue "$NEW1" --relation tracks
```

### 2. bug_bts_7456_1 Sub-task

```bash
cubrid-jira create --project CBRD --type Sub-task --parent CBRD-28582 \
  --priority Minor --field 'QA Scenario={"value":"Not Required"}' \
  --summary "[TC][flaky] bug_bts_7456_1.sh: 고정 sleep 뒤 csql 잔존 판정이 간헐적으로 Failed가 되어 Locks Check Test 하나가 NOK가 된다" \
  --description-file issues/flaky-2026-12-bug_bts_7456_1.md --yes --output json
# NEW2 = 생성된 키
cubrid-jira link "$NEW2" --type Relates --to CBRD-28597 --yes
cubrid-jira link "$NEW2" --type Relates --to CBRD-28589 --yes
cubrid-tcr link shell/_06_issues/_12_2h/bug_bts_7456_1/cases/bug_bts_7456_1.sh --suite shell --issue "$NEW2" --relation tracks
```

### 3. 생성 후 정리 (SKILL Step 7)

- `issues/` 초안을 `CBRD-<N>-<slug>.md`로 이름을 바꾸고 `triage-2026-12-09/created.tsv`에 `<id>\t<CBRD-N>` 추가
- `issues/CBRD-28582-ci-health-2026-12.md`의 하위 이슈 표에 두 Sub-task 추가(roundtrip: seems-broken / TC 수정, bug_bts_7456_1: flaky / TC 수정), 추적 대상에서 뺀 TC에 sql/03 collateral 3건 반영 후 `cubrid-jira update CBRD-28582 --description-file issues/CBRD-28582-ci-health-2026-12.md --from markdown --yes --output json`
- `triage/2026-12` 브랜치를 `git-tier1-land`로 main에 반영

## 이미 적용한 TCR 쓰기 (5건, actor `ai3-auto-triage`)

로그: `triage-2026-12-09/tcr-apply.log`

- `_014_repeat`, `cbrd_28452`, `cbrd_28455`: `cubrid-tcr note ... --reason collateral` (분석 큐에서 빠짐, 다음 실패 전까지 유지)
- `cbrd_27239_roundtrip`, `bug_bts_7456_1`: `cubrid-tcr note ...` (reason 없음, JIRA 초안 승인 대기 표시). JIRA 보고서에는 이슈 생성 전까지 "분석 필요"로 남는다.

## 제안 blocker / rule

- 없음

---

# 2026-12-09 2차 무인 실행 (자동 승인 정책)

- 실행: ai3 무인 일일 triage (`--unattended --only analyze`). analyze 대기열은 0건(2026-12-09T05:22:54Z, tcc 최신 05:04:13Z)이라 1차 실행이 남긴 JIRA 초안 2건만 처리했다.
- 대상 EPIC: CBRD-28582 (기존 EPIC 재사용)

## 자동 승인됨

두 초안 모두 승인 조건을 다시 확인했다: 중복 후보 재검색(covering 이슈 없음, CBRD-28597은 이 TC를 별도 이슈로 처리한다고 명시), 공유 링크·portable-body 검사 0건, `cubrid-jira create` dry-run 성공, 실패 run 2회 이상(roundtrip 69회, bug_bts_7456_1 4회).

| TC | 판정 | 생성 이슈 | Relates | TCR |
|---|---|---|---|---|
| `shell/_40_guava/cbrd_27239_binary_format/cbrd_27239_roundtrip/cases/cbrd_27239_roundtrip.sh` | real_defect (seems-broken, TC 수정) | CBRD-28777 | CBRD-27239 | `link --relation tracks` |
| `shell/_06_issues/_12_2h/bug_bts_7456_1/cases/bug_bts_7456_1.sh` | draft_subtask (flaky, TC 수정) | CBRD-28778 | CBRD-28597, CBRD-28589 | `link --relation tracks` |

- CBRD-28582 본문: 하위 이슈 표에 두 Sub-task 추가(25건 -> 27건), 추적 대상에서 뺀 TC에 sql/03 collateral 2026-12-09 재확인과 crasher(`cbrd_28447`, `cbrd_28566`, `cbrd_28569`) 반영.
- `triage/2026-12` 브랜치를 `git-tier1-land`로 main에 반영.

## 보류

- 없음.
- 참고(사람 판단): 1차 실행에서 제안한 형제 TC(`bug_bts_7456_3`의 `lock_validation.sh`, isolation_rules `Non_RR_Reads.sh`)를 CBRD-28778 범위에 넣을지는 담당자가 ANALYSIS에서 정한다.

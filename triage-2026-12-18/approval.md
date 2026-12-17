# 2026-12-18 자동 triage 결과 (report 대기열)

- 실행: ai3 무인 일일 triage (`--unattended --only report`), 대기열 스냅샷 2026-12-17T22:21:00Z (tcc 최신 2026-12-17T21:53:03Z, 경고 없음)
- 대상 EPIC: **CBRD-28582** `[관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)` (기존 EPIC 재사용, 이름 변경 불필요)
- 작업 브랜치: `/home/vimkim/gh/my-cubrid-jira-triage-2026-12` (`triage/2026-12`)
- 이전 실행에서 넘어온 보류 초안: 없음
- 대기열 51건(shell 50, sql 1, 모두 strict flaky, analyze 단계): 신규 CUBRIDQA 2건, 기존 이슈 연결 1건, JIRA 없는 판정 47건, 보류 1건

## 핵심: 45개가 PR #9246의 오래된 빌드 재실행 하나로 flaky가 됐다

대기열이 전날 4건에서 51건으로 늘어난 원인은 PR #9246(CBRD-28903) run 49984865643(2026-12-17 06:37Z) 하나다.

- 이 run은 2026-12-15 run 49595255380의 빌드(엔진 `a5aa0cf4ac`, PR을 2026-12-15 develop `6c2db3e6a3`에 합친 커밋)를 재사용해 바뀐 TC 535개만 다시 돌렸다(`build.read`의 run_id, `split.meta`의 rerun_changed=535).
- 그 사이 TC 저장소에 c815324d9(cubrid-testcases-private-ex #5349, CBRD-26929, BLOB/CLOB을 BFILE/CFILE로 바꾼 답지)가, 엔진에 `c1d6e687bf`(#8884, BFILE/CFILE 키워드 추가)가 머지됐다.
- 결과: shell 137개가 10개 shard 모두에서 `dba.bfile is not defined`, `dba.cfile is not defined`, `lob`과 `lobfile` 디렉터리 차이로 실패했다.
- 두 run 모두 TC 커밋(testcase_sha)이 기록되지 않아, 같은 엔진·TC·빌드 조합의 통과와 실패로 집계되어 strict flaky가 됐다.
- 이 45개 중 44개는 다른 strict 쌍이 없다. 나머지 14일 실패도 모두 PR 실행이었다. 대부분 PR 전용 `tc/pr-N` 브랜치였고, 대량 실패 run이 많았다(`evidence/pr9246_stale_rerun/`).

판정: 44개 `pr_caused`, `cubrid-tcr note --reason collateral --ref run:49984865643`.

도구 메모: strict flaky 판정이 testcase_sha 미기록(None)을 같은 값으로 본다. 오래된 빌드로 `rerun changed`를 돌리면 가짜 strict 쌍이 생긴다. cubrid-tc-health 쪽 개선 후보다.

## TC별 판정

| TC | 판정 | JIRA | TCR 쓰기 |
|---|---|---|---|
| shell TC 44개 (`evidence/pr9246_stale_rerun/collateral-table.tsv`) | pr_caused | - | note `--reason collateral` x44 |
| `cbrd_28922.sh` | tc_defect | 신규 CUBRIDQA Task (`flaky-tc`) | link `tracks` |
| `cbrd_28171.sh` | tc_defect | 신규 CUBRIDQA Task (`flaky-tc`) | link `tracks` |
| `with_dml_1.sh` | existing | CBRD-29081 (with_dml_2.sh와 같은 원인, 이미 CBRD-28582 Sub-task) | link `tracks` |
| `cbrd_28243.sh` | pr_caused (PR #9279 고유 계획 변경, tc/pr-9279에서 TC 수정) | - | note `--reason collateral` |
| `cbrd_28247_derived_table.sql` | pr_caused (PR #9279 고유, 나머지는 CBRD-28247 수정 없는 PR) | - | note `--reason collateral` |
| `cbrd_29018.sh` | resolved (개발 중인 TC 수정본 1회 실패, 병합본은 약 80회 통과) | - | note `--reason resolved` |
| `bug_bts_7666.sh` | hold | - | note (사유 없음) |

## 자동 승인됨 (Step 7에서 실행)

- 신규 JIRA 생성 2건. 두 건 모두 중복 없음, 링크·본문 검사 0건, dry-run 성공. 근거는 아래와 같다.
  - `cbrd_28922.sh`: 실패 run 10개.
  - `cbrd_28171.sh`: 실패 run 1개, 원인이 분명한 TC 결함(경합 미재현 시 NOK).
  - `cubrid-jira create --project CUBRIDQA --type Task --priority Minor --label flaky-tc --summary "<H1>" --description-file issues/flaky-qa-2026-12-cbrd_28922.md --yes --output json`
  - `cubrid-jira create --project CUBRIDQA --type Task --priority Minor --label flaky-tc --summary "<H1>" --description-file issues/flaky-qa-2026-12-cbrd_28171.md --yes --output json`
- Relates 링크: 신규 2건 -> CBRD-28582
- CBRD-28582 본문 갱신: `검증팀 요청 이슈 (CUBRIDQA 2건)` 절 추가, `기존 이슈로 대응 중인 TC`에 `with_dml_1.sh` 행 추가, `추적 대상에서 뺀 TC`에 2026-12-18 문단 추가
- TCR 쓰기 51건:
  - note x48: collateral 46, resolved 1, 사유 없음 1
  - link x3: 신규 2건, CBRD-29081 1건
- `triage/2026-12`를 `git-tier1-land`로 main에 반영

## 보류

- `bug_bts_7666.sh` (hold, 초안 없음):
  - 2026-12-04 TC 수정 이후 실패는 PR #9327 run 50075205235의 1회뿐이다. case 3의 CAS 메모리 초과 로그가 0건이었다.
  - result4.log와 broker sql_log가 남지 않아 CAS가 50MB를 넘지 않았는지, 로그를 놓쳤는지 가릴 수 없다.
  - 재발하면 다시 분석한다. 관련 배경 이슈는 CBRD-28581, CBRD-28835다.
- CBRD-29081 댓글(`with_dml_1.sh`도 같은 원인): 다른 이슈의 댓글은 사전 승인 범위 밖이라 사람이 실행한다.
  - `cubrid-jira comment CBRD-29081 --body-file comments/CBRD-29081-with_dml_1-sibling.md --yes`

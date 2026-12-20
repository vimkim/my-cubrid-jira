# 2026-12-21 자동 triage 결과 (report 대기열)

- 실행: ai3 무인 일일 triage (`--unattended --only report`), 대기열 스냅샷 2026-12-20T22:27:04Z (tcc 최신 2026-12-20T21:53:42Z, 경고 없음)
- 대상 EPIC: **CBRD-28582** `[관리용] [EPIC] 2026년 12월 develop CI TC health 추적 (flaky·seems-broken)` (기존 EPIC 재사용, 이름 변경 불필요)
- 작업 브랜치: `/home/vimkim/gh/my-cubrid-jira-triage-2026-12` (`triage/2026-12`)
- 이전 실행(2026-12-18)에서 넘어온 보류 초안: 없음
- 대기열 17건(모두 shell strict flaky, analyze 단계): 신규 JIRA 4건(CUBRIDQA 2, CBRD 2), 기존 이슈 연결 2건, JIRA 없는 판정(`pr_caused`) 11건, 보류 0건

## 핵심: 11건은 PR 쪽 원인이다

- **draft PoC PR #7837**(CBRD-27430, CAS·SQL 컴파일러 서버 통합): 2026-12-18 ~ 12-20 run이 shell TC를 한 번에 대량으로 실패시켰다(run 50366898171 336개, 50416850499 201개, 50432279881 136개, 50441452006 109개, 50468642537 48개). 2026-12-18 triage에서 PR #9246 오래된 빌드 재실행으로 collateral 처리한 TC 5개(`cbrd_25619`, `cbrd_23843_3`, `cbrd_26796_cubrid`, `cbrd_27389`, `cbrd_28140`)가 이 run들의 실패나 ERROR로 다시 대기열에 올라왔다. strict 쌍은 여전히 PR #9246 쌍뿐이다. 같은 PR #9246 쌍만 가진 TC 4개(`bigdata_alltype_test`, `bug_bts_10505`, `bug_xdbms3678`, `cubrid_typesupport`)도 같은 이유로 새로 올라왔다.
- `cbrd_28286.sh`: strict 쌍은 PR #7837 안에서만 나왔다. 2026-12-11 ~ 12-14 실패는 CBRD-28286 수정(d3a6f5d8d1)이 없는 엔진에서 나왔다.
- `cbrd_26218.sh`: 두 실패 모두 엔진과 TC 버전이 맞지 않았다. PR #8992 head에는 #7922가 없었고, PR #9114 rerun은 #9169가 없는 이전 빌드를 재사용했다.
- 도구 메모: tc-health의 "노트 이후 실패" 판정은 ERROR(러너 오류)도 실패로 센다. 그래서 PR #7837의 대량 ERROR run 하나가 collateral 노트를 무효로 만들었다(`cbrd_23843_3`, `cbrd_26796_cubrid`).

## TC별 판정

| TC | 판정 | JIRA | TCR 쓰기 |
|---|---|---|---|
| `bug_xdbms913.sh` | tc_defect | 신규 CUBRIDQA Task (`flaky-tc`) | link `tracks` |
| `cbrd_22220.sh` | tc_defect | 신규 CUBRIDQA Task (`flaky-tc`) | link `tracks` |
| `cbrd_24436.sh` | borderline | 신규 CBRD Task (`flaky-tc`, QA Scenario: Not Required) | link `tracks` |
| `cbrd_25817.sh` | borderline | 신규 CBRD Task (`flaky-tc`, QA Scenario: Not Required) | link `tracks` |
| `with_ddl_2.sh` | existing | CBRD-29081 (with_dml_2와 같은 구조, 이미 CBRD-28582 Sub-task) | link `tracks` |
| `cbrd_25660.sh` | existing | CBRD-29180 (CBRD-29147 이후 강제 종료 직후 재시작 계열, 이미 CBRD-28582와 Relates) | link `tracks` |
| PR #7837 / PR #9246 TC 9개 | pr_caused | - | note `--reason collateral` x9 |
| `cbrd_28286.sh` | pr_caused | - | note `--reason collateral` |
| `cbrd_26218.sh` | pr_caused | - | note `--reason collateral` |

## 자동 승인됨 (Step 7에서 실행)

- 신규 JIRA 생성 4건. 4건 모두 다음 검사를 통과했다.
  - 중복 후보 없음(`cubrid-jira-dup` 후보는 모두 다른 TC, CUBRIDQA JQL 0건)
  - 링크 검사와 본문 검사 0건, dry-run 성공
  - 실패 run 근거는 아래와 같다.
    - `bug_xdbms913.sh`: 실패 run 16개, 같은 단계·같은 값. 원인은 TC의 기준 시각과 같은 초에 끝난 커밋이다.
    - `cbrd_22220.sh`: 실패 run 3개, 모두 `fetch=2`. 원인은 TC의 정렬 비교 판정이다.
    - `cbrd_24436.sh`: 실패 run 3개(develop 1개 포함), 같은 모양(DML 한 문장 오류).
    - `cbrd_25817.sh`: 실패 run 2개, 같은 로그(Result 대기 시간 초과).
  - 생성 명령:
    - `cubrid-jira create --project CUBRIDQA --type Task --priority Minor --label flaky-tc --summary "<H1>" --description-file issues/flaky-qa-2026-12-bug_xdbms913.md --yes --output json`
    - `cubrid-jira create --project CUBRIDQA --type Task --priority Minor --label flaky-tc --summary "<H1>" --description-file issues/flaky-qa-2026-12-cbrd_22220.md --yes --output json`
    - `cubrid-jira create --project CBRD --type Task --priority Minor --field 'QA Scenario={"value":"Not Required"}' --label flaky-tc --summary "<H1>" --description-file issues/flaky-2026-12-cbrd_24436.md --yes --output json`
    - `cubrid-jira create --project CBRD --type Task --priority Minor --field 'QA Scenario={"value":"Not Required"}' --label flaky-tc --summary "<H1>" --description-file issues/flaky-2026-12-cbrd_25817.md --yes --output json`
- Relates 링크: 신규 4건 -> CBRD-28582
- CBRD-28582 본문 갱신 내용:
  - `개발팀 분석·수정 이슈`에 CBRD 2건 추가
  - `검증팀 요청 이슈`에 CUBRIDQA 2건 추가
  - `기존 이슈로 대응 중인 TC`에 `with_ddl_2.sh`, `cbrd_25660.sh` 추가
  - `추적 대상에서 뺀 TC`에 2026-12-21 문단 추가
- TCR 쓰기 17건: note x11(모두 collateral), link x6(신규 4건, CBRD-29081, CBRD-29180)
- `triage/2026-12`를 `git-tier1-land`로 main에 반영

## 보류

- 보류된 JIRA 초안: 없음
- 다른 이슈 댓글은 사전 승인 범위 밖이므로 사람이 실행한다.
  - CBRD-29081에 `with_ddl_2.sh`도 같은 구조라는 댓글:
    `cubrid-jira comment CBRD-29081 --body-file comments/CBRD-29081-with_ddl_2-sibling.md --yes`
  - CBRD-29180에 `cbrd_25660.sh`도 같은 계열이라는 댓글:
    `cubrid-jira comment CBRD-29180 --body-file comments/CBRD-29180-cbrd_25660-sibling.md --yes`

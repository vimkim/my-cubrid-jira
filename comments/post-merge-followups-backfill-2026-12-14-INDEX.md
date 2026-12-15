# 강제 머지 후속 요청 소급 기록 초안 목록 (2026-12-14)

- 근거: 감사 보고서 `/home/vimkim/temp/herdr-commander/mhoh-followup-audit-2026-12-14.md` Part 1(F1~F23)과 Part 2.3~2.4(권장안 B)
- 상태: **2026-12-15 사용자 승인으로 게시함(QA 답변 제외).** 결과는 0절. QA 답변(F23)은 `(확인 필요)` 두 곳을 정한 뒤 게시합니다.
- 기준 소스: CUBRID develop `0e61c6cdb8`(2026-12-14 11:36Z), CMS develop `6dbc069afd`, cubrid-manual develop `fe09d042`
- 정책: 후속 항목마다 마커 댓글로 기록합니다. Resolved 이슈를 되돌리지 않습니다. 검증(verify) 항목은 work-tracker `후속:` 항목으로, 결함·다른 팀·문서 항목은 별도 이슈로 나눕니다. 원래 범위가 미완료인 항목이 없어 `보류(hold)` 처리는 없습니다.

## 0. 게시 결과 (2026-12-15)

- 결정: F1은 4~7번만 신규 이슈로, 1~3번은 CBRD-27213에서 처리. F1·F5 부모는 CBRD-26978.
- 신규 이슈: F5 [CBRD-28910](https://jira.cubrid.org/browse/CBRD-28910), F1 [CBRD-28911](https://jira.cubrid.org/browse/CBRD-28911)(Relates CBRD-28378, CBRD-27213), F13 [TOOLS-5123](https://jira.cubrid.org/browse/TOOLS-5123), F14 [CUBRIDMAN-368](https://jira.cubrid.org/browse/CUBRIDMAN-368). 초안 파일 이름도 실제 키로 바꿨습니다.
- 댓글: 마커 댓글 13건, CBRD-28818 범위 추가 1건 게시. **QA 답변 `CBRD-28312-qa-answer-cbrd-28399.md` 는 미게시.**
- work-tracker 후속 항목: A #1261, B #1262, C #1263, D #1264, E #1265.
- cleanup: 11개 PR 모두 `--followups record --apply`. CBRD-28017, CBRD-28187은 Resolved(Fixed, guava). CBRD-28022 worktree는 미추적 `.agent-logs/` 때문에 삭제되지 않았습니다.
- 근거 로그: `/home/vimkim/temp/herdr-commander/mhoh-followup-stage2/publish-2026-12-15.log`, `cleanup-apply-2026-12-15.log`

## 1. 초안 목록

경로는 `/home/vimkim/gh/my-cubrid-jira` 기준입니다.

| # | 초안 | 대상 | 종류 | 다루는 항목 | 중복 검사 |
|---|---|---|---|---|---|
| 1 | `comments/CBRD-28378-post-merge-followups.md` | CBRD-28378 (#8754) | 마커 댓글 | F1 | - |
| 2 | `comments/CBRD-28017-post-merge-followups.md` | CBRD-28017 (#8837) | 마커 댓글 | F2 F3 F4 | - |
| 3 | `comments/CBRD-27874-post-merge-followups.md` | CBRD-27874 (#8838) | 마커 댓글 + triage 필요 메모 | F5 | - |
| 4 | `comments/CBRD-28550-post-merge-followups.md` | CBRD-28550 (#8889) | 마커 댓글 | F6 | - |
| 5 | `comments/CBRD-28605-post-merge-followups.md` | CBRD-28605 (#8895) | 마커 댓글 | F7 F8 | - |
| 6 | `comments/CBRD-28578-post-merge-followups.md` | CBRD-28578 (#8903) | 마커 댓글 | F9 | - |
| 7 | `comments/CBRD-28273-post-merge-followups.md` | CBRD-28273 (#8953) | 마커 댓글 | F10 | - |
| 8 | `comments/CBRD-28614-post-merge-followups.md` | CBRD-28614 (#8956) | 마커 댓글 | F11 | - |
| 9 | `comments/CBRD-28036-post-merge-followups.md` | CBRD-28036 (#8958) | 마커 댓글 | F12 | - |
| 10 | `comments/CBRD-27350-post-merge-followups.md` | CBRD-27350 (#8963) | 마커 댓글 | F13 F14 | - |
| 11 | `comments/CBRD-28022-post-merge-followups.md` | CBRD-28022 (#8964) | 마커 댓글 | F15 F16 | - |
| 12 | `comments/CBRD-28187-post-merge-followups.md` | CBRD-28187 (#9030) | 마커 댓글 | F17 F18 F19 | - |
| 13 | `comments/CBRD-28312-post-merge-followups.md` | CBRD-28312 (#9033) | 마커 댓글 | F20 F21 F22 | - |
| 14 | `comments/CBRD-28312-qa-answer-cbrd-28399.md` | CBRD-28312 | QA 답변 댓글 | F23 | - |
| 15 | `comments/CBRD-28818-add-test-oos-sql-ownership-format.md` | CBRD-28818 | 범위 추가 댓글(신규 이슈에서 전환) | F7 | CBRD-28818이 1순위 후보. 같은 종류라 전환 |
| 16 | `issues/CBRD-XXXXX-oos-midxkey-size-int-overflow.md` | 신규 CBRD Sub-task (부모 CBRD-26978) | 신규 이슈 | F5 | 중복 없음. 관련: CBRD-27874, CBRD-27873, CBRD-26565, CBRD-28254, CBRD-28255 |
| 17 | `issues/CBRD-XXXXX-oos-bestspace-review-followups-pr8754.md` | 신규 CBRD Sub-task (부모 CBRD-26978) | 신규 이슈 | F1 | 중복 없음. 관련: CBRD-28378, CBRD-27213, CBRD-28277 |
| 18 | `issues/TOOLS-XXXXX-cms-dbspaceinfo-oos-row.md` | 신규 TOOLS (CM Server) | 신규 이슈(다른 팀) | F13 | 중복 없음. TOOLS 수동 검색, CBRD 관련: CBRD-27350 |
| 19 | `issues/CUBRIDMAN-XXXXX-spacedb-oos-category.md` | 신규 CUBRIDMAN Task | 신규 이슈(매뉴얼, 릴리스 노트) | F14 | 중복 없음. CUBRIDMAN 수동 검색, CBRD 관련: CBRD-27350, CBRD-28279 |

13개 마커 댓글의 첫 줄은 모두 `[post-merge-followups] CUBRID/cubrid#<PR>` 입니다. 2026-12-14 기준 13개 이슈 모두 이 마커가 있는 댓글은 없습니다(`cubrid-jira comment-list KEY --limit 0` 으로 확인).

### 판단 기록

- **F7은 신규 이슈 대신 CBRD-28818 댓글로 전환했습니다.** CBRD-28818(Open, Refactoring)이 "OOS 단위 테스트 경고 때문에 Release(`-Werror`) 빌드가 실패한다"는 같은 종류의 문제를 다루고, 수정도 두 줄입니다. 중복 검사에서도 CBRD-28818이 1순위로 나왔습니다. 로컬 GCC 11.5와 14.2로는 이 경고가 재현되지 않아, 리뷰어 환경의 컴파일러에서만 나는 것으로 보입니다(댓글에 명시).
- **F1은 CBRD-27213에 흡수하지 않고 신규 이슈로 두었습니다.** 7개 세부 항목 가운데 4~7번(낡은 주석, 0 공간 공개, 소멸자의 `er_set` 덮어쓰기)은 PR #8754가 새로 넣은 publisher에 대한 작은 수정이라 bestspace 재설계와 무관합니다. CBRD-27213은 CBRD-28508(다음 릴리스) 하위이고 본문에 "이 이슈가 끝나기 전까지 legacy 경로는 고치지 않는다"고 정해 두었습니다. 1~3번(best[] 중복, Phase B 바쁜 후보, best[] 재공개)은 이 방침과 부딪치므로 초안에 결정 사항으로 남겼습니다.
- **F13은 TOOLS, F14는 CUBRIDMAN 초안입니다.** `cubrid-jira-issue-write` 의 게시 절차는 `CBRD-XXXXX` 를 대상으로 하지만, 이 저장소에는 이미 `CUBRIDQA-*`, `RND-*` 초안이 있고 업로더는 `XXXXX` 파일명을 거부합니다. 다른 프로젝트 이슈는 `cubrid-jira create` 로 새로 만들어야 하므로 파일명에 프로젝트 키를 붙여 구분했습니다. 매뉴얼 이슈는 최근 예(CUBRIDMAN-365)처럼 CUBRIDMAN에 두었습니다.
- **F9는 develop 재발이 없어 기록만 합니다.** develop dispatch run 48513700992(engine `749cf28b9d`, sql shard 09 job 149041189772)의 작업 로그에 `LOG FATAL`, `log_archive_active_log` 가 0건입니다. `cbrd_27929` 는 596/664번째 케이스 하나만 NOK였고 뒤 케이스는 통과했습니다(NOK diff 미보존). 다른 develop dispatch 120회와 12/14 실행은 모두 PASS, debug 기준 PASS 841 / FAIL 6입니다. 근거: `/home/vimkim/temp/herdr-commander/mhoh-followup-stage2/cbrd27929-run48513700992.log`. work-tracker 검증 항목은 필요 없습니다.
- **F8은 해소된 것으로 보고 기록만 합니다.** 같은 assert를 CBRD-28578(PR #8903)이 고쳤고, gha-ci 기록상 마지막 FAIL은 PR #8903 머지 전인 12/07입니다(cubrid-tcc, 12/14 14:02Z 동기화).
- **F10, F11은 간접 증거만 있습니다.** PR #9040 브랜치(develop `dd84074ab8` 위)에서 OOS ctest 22/22 통과(work-tracker #1236 12/10 노트). 순수 develop 확인은 아래 work-tracker 항목 A로 묶었습니다.

### 마커 탐지 주의

`cubrid-jira comment` 의 Markdown 변환은 첫 줄의 대괄호를 이스케이프합니다. JIRA에 저장되는 원문은 `\[post-merge-followups\] CUBRID/cubrid#8754` 이고, 화면에는 `[post-merge-followups] ...` 로 보입니다. `pr-final-merge-handoff followups` 처럼 `comment-list` 원문으로 마커를 찾는 도구는 앞의 역슬래시를 허용해야 합니다(예: 정규식 `^\\?\[post-merge-followups\\?\] CUBRID/cubrid#(\d+)`).

## 2. 게시할 때 쓸 명령 (dry-run)

모든 명령은 `/home/vimkim/gh/my-cubrid-jira` 에서 실행합니다. 출력을 확인한 뒤 `--yes` 를 붙이면 실제로 씁니다. **`--yes` 는 사용자 승인 뒤에만 붙입니다.**

### 2.1 마커 댓글, QA 답변, CBRD-28818 범위 추가

```bash
for f in comments/CBRD-*-post-merge-followups.md; do
  k=$(basename "$f" | grep -oE '^CBRD-[0-9]+')
  cubrid-jira comment "$k" --body-file "$f" --from markdown
done
cubrid-jira comment CBRD-28312 --body-file comments/CBRD-28312-qa-answer-cbrd-28399.md --from markdown
cubrid-jira comment CBRD-28818 --body-file comments/CBRD-28818-add-test-oos-sql-ownership-format.md --from markdown
```

QA 답변의 `(확인 필요: ...)` 두 줄은 vimkim이 결정한 뒤 지우거나 고치고 게시합니다.

순서 제안: 신규 이슈를 먼저 만들고 키를 받은 뒤, 마커 댓글의 `CBRD-XXXXX-...`, `TOOLS-XXXXX-...`, `CUBRIDMAN-XXXXX-...` 초안 파일명을 실제 키로 바꿔 게시합니다(대상 댓글: CBRD-28378, CBRD-27874, CBRD-27350). 신규 이슈 초안 파일도 키를 받은 뒤 `git mv` 로 이름을 바꿉니다.

### 2.2 신규 이슈

```bash
# F5: 복합 인덱스 키 크기 int overflow (Sub-task, 근본 성격 Correct Error)
cubrid-jira create --project CBRD --type Sub-task --parent CBRD-26978 \
  --summary "[OOS] 복합 인덱스 키 버퍼 크기를 int로 합산해, OOS 값의 합이 2GB를 넘으면 크기가 음수로 넘쳐 버퍼를 작게 잡을 수 있다" \
  --description-file issues/CBRD-XXXXX-oos-midxkey-size-int-overflow.md \
  --affects-version guava --link-relates CBRD-27874 \
  --field 'QA Scenario={"value":"Required"}'

# F1: PR #8754 리뷰 비차단 의견 (Sub-task, 근본 성격 Improve Function/Performance + 오류 보존 결함)
cubrid-jira create --project CBRD --type Sub-task --parent CBRD-26978 \
  --summary "[OOS] PR #8754 리뷰의 비차단 의견 처리: best[] 중복 기록, Phase B 바쁜 후보 미기록, publisher의 0 공간 공개와 오류 덮어쓰기, 낡은 주석" \
  --description-file issues/CBRD-XXXXX-oos-bestspace-review-followups-pr8754.md \
  --affects-version guava --link-relates CBRD-28378 \
  --field 'QA Scenario={"value":"Not Required"}'
# 생성 뒤 추가 링크: cubrid-jira link <NEW-KEY> --type Relates --to CBRD-27213

# F13: CMS dbspaceinfo OOS 행 (TOOLS, Affects Version 면제)
cubrid-jira create --project TOOLS --type "Correct Error" --component "CM Server" \
  --summary "[CMS] cubrid spacedb에 OOS 행이 추가된 뒤 dbspaceinfo가 OOS 행을 건너뛰어, HEAP 사용량이 OOS만큼 줄어 보이고 OOS 공간은 표시되지 않는다" \
  --description-file issues/TOOLS-XXXXX-cms-dbspaceinfo-oos-row.md \
  --link-relates CBRD-27350 --field 'QA Scenario={"value":"Required"}'

# F14: 매뉴얼 spacedb -p 예제와 릴리스 노트 (CUBRIDMAN Task)
cubrid-jira create --project CUBRIDMAN --type Task --priority Minor \
  --summary "[매뉴얼] cubrid spacedb -p 출력에 추가된 OOS 행 반영과 spacedb client/server 호환성 안내" \
  --description-file issues/CUBRIDMAN-XXXXX-spacedb-oos-category.md \
  --link-relates CBRD-27350
```

네 명령 모두 2026-12-14에 dry-run으로 필수 필드 검사를 통과했습니다. Planned Version은 넣지 않았습니다(triage 전용).

분류 권고:

| 초안 | JIRA 형식 | 부모 | Affects Version | 근본 성격 | 대안 |
|---|---|---|---|---|---|
| F5 | Sub-task | CBRD-26978 | guava | Correct Error(메모리 안전성 위험, 재현 안 함) | 도달 불가로 판명되면 CBRD-28508 |
| F1 | Sub-task | CBRD-26978 | guava | Improve Function/Performance(공간 효율) + 오류 보존 결함 | CBRD-28508(공간 효율만 남기는 경우) |
| F13 | Correct Error | - | 면제 | 다른 팀(CMS) 표시 오류 | - |
| F14 | Task | - | - | 문서, 릴리스 노트 | - |

## 3. 제안하는 work-tracker `후속:` 항목 (만들지 않음)

검증 항목 F4 F12 F15 F17 F18 F20 F21을 다음 5개로 묶습니다. F9는 develop 재발이 없음을 확인해 항목에서 뺐습니다(1절 판단 기록). 제목에 `후속` 이 있어 `pr-final-merge-handoff cleanup` 이 닫지 않습니다. 결과는 해당 JIRA에 댓글로 남깁니다.

| ID | 제목(안) | 설명(안) | 항목 | 우선순위 |
|---|---|---|---|---|
| A | 후속: develop OOS ctest 전체 실행 (CBRD-28017 외 3건) | develop 최신에서 `-DUNIT_TEST_OOS=ON` debug 빌드로 OOS ctest 전체를 실행. `test_oos_growth_sweep` 헤더 fix 실패 주입 5건 포함 확인. 결과를 CBRD-28017, CBRD-28273, CBRD-28614, CBRD-28022에 댓글로 기록 | F4 (F10 F11 F16 순수 develop 확인 겸) | 중간 |
| B | 후속: CBRD-28036 growth lock timedwait 경합 부하 확인 | 경합이 심한 OOS INSERT 부하에서 100ms 주기 timedwait의 처리량과 질의 취소, 서버 종료 응답 시간을 확인 | F12 | 낮음 |
| C | 후속: CBRD-28022 vacuum/OOS TC와 debug assert 확인 | 머지 뒤 develop 정기 실행에서 vacuum/OOS 관련 TC 결과와 `vacuum.c:1916`, `:1933` debug assert 발생 여부 확인 | F15 | 중간 |
| D | 후속: CBRD-28187 debug 정기 테스트 수치와 재시작·복구·checkdb 결과 확인 | trace fetch 수를 담은 `*.answer_debug` TC(cbrd_25619 등)의 debug 정기 결과, restart/restoredb/checkdb 관련 정기 테스트 결과 확인 | F17 F18 | 중간 |
| E | 후속: CBRD-28312 스크래치 상주 메모리와 스택 여유 확인 | 워커 스레드가 많은 설정에서 서버 RSS 추이(스레드당 16KB + 최대 64KB), FK cascade·트리거 중첩 경로에서 `oos_insert_record_in_fixed_page()` 의 16KB 스택 사용 여유 확인 | F20 F21 | 낮음 |

## 4. 남은 결정 사항

1. QA 답변(F23)의 `(확인 필요)` 두 곳: fallback 경로를 CBRD-28399 회귀 검증 대상으로 유지할지(권장: 유지), loaddb에 버퍼 재사용 계획이 없는지(권장: 없음)
2. F1의 1~3번을 guava에서 고칠지, CBRD-27213으로 넘길지
3. F1과 F5의 부모: CBRD-26978(권장, 보수적 기본값) 또는 CBRD-28508
4. CBRD-28818 담당자(Joon Min)가 범위 추가를 받지 않으면 F7을 별도 BUILD 이슈로 등록
5. CBRD-27874는 머지 뒤에도 Open입니다. 댓글에 triage 필요 메모만 남겼고, 상태 전이는 제안하지 않았습니다.

## 5. 범위 밖

- H1(#8952 재승인)은 미머지 PR의 머지 전 사항이라 이 초안 묶음에 넣지 않았습니다.
- G1(#8369, CBRD-27884)은 후속 항목이 아닙니다. 12/14 10:43Z에 머지되었고 head `321b877b44` 가 이미 `es_make_lob_dir_name()` 을 씁니다(develop `heap_file.c:15743`). 머지 전 필수 사항으로 남은 것이 없습니다. 근거: `/home/vimkim/temp/herdr-commander/mhoh-followup-stage2/pr8369-check.log`.
- CBRD-28017, CBRD-28187은 오늘 머지되어 아직 Develop 상태입니다. 새 gate로 cleanup할 때 이 마커 댓글을 함께 게시하면 됩니다.

# TC 작성 규칙 누락 재발 방지안 (cubrid-testcases#4582, CBRD-28051)

## 사건

`tc/pr-8844`의 새 SQL TC 세 개(`sql/_36_guava/cbrd_28051/cases/*.sql`)와 기존 `1003.sql`이 `sql/rules/writing-rules.md`의 "New TC" 절을 지키지 않았다. 케이스마다 `evaluate 'Case N: …';` 라벨이 없고, `Coverage:`가 번호 목록이 아니며(앞의 두 파일), 아예 없다(`cbrd_28051_self_ref_drop_super.sql`). 리뷰는 hornetmj의 review 6152112705(2026-12-02 13:52Z)이다. 같은 파일에는 다른 위반도 있다.
- `writing-rules.md:52` 위반: 기대 결과를 적은 주석. `-- fails: row 1 would need 16356 bytes`(force_inline), `-- one byte more is rejected`(fixed_part).
- `sql/AGENTS.md:41` 위반: 커밋 메시지가 `Add sql testcase for …` / `Revise testcase for …` 형식이 아니다(`dacaf34cd [CBRD-28051] Add TCs for the DDL-time …`).
- `15912a2cb7`은 1003.sql을 고치면서도 라벨이나 머리 블록을 넣지 않았다. `writing-rules.md:125`는 고치는 기존 TC를 New TC 절에 맞추라고 한다.

## 근본 원인 (증거)

1. **룰북은 작업 디렉터리를 기준으로만 로드된다.** TC 저장소 `AGENTS.md:5`의 내용: "An agent finds `sql/AGENTS.md` … only when they lie under the working directory." 작성 세션은 `~/.claude/projects/-home-vimkim-gh-cb-CBRD-28051/e4d64b79-….jsonl`이다.
   - cwd는 엔진 worktree `/home/vimkim/gh/cb/CBRD-28051`였다.
   - TC는 scratchpad에서 Bash heredoc과 `python3 -`로 썼다(2026-11-30 09:58–10:08Z). 그 뒤 `cp`로 `tc-pr-8844`에 복사하고, Bash로 `git commit`과 push를 했다(10:38Z).
   - 이 세션의 `Read` 호출은 0회다. 그래서 하위 디렉터리의 CLAUDE.md(`sql/CLAUDE.md` → `@AGENTS.md`)를 불러오는 조건이 한 번도 생기지 않았다.
   - 세션에 `writing-rules`가 처음 나오는 시점은 리뷰를 받은 뒤인 2026-12-02 14:06Z다(그 전에는 0회).
2. **룰북을 읽으라고 지시하는 스킬이 없다.** `grep -rnE 'writing-rules|test-perspectives|sql/AGENTS\.md|evaluate .Case|Coverage:' ~/.agents/skills/cubrid-* ~/.agents/skills/create-testcases`의 결과는 0건이다.
   - 세션이 부른 스킬은 `cubrid-build`, `cubrid-test-sql-run`, `cubrid-pr-create`, `cubrid-ci-trigger`, `cubrid-ci-analyze`다. 이 가운데 TC 작성 규칙을 다루는 스킬은 없다.
   - `create-testcases/SKILL.md:5`에 `disable-model-invocation: true`가 있어서, 사용자가 부르지 않으면 이 스킬은 로드되지 않는다. 로드되더라도 `:32-37` "Conventions"가 룰북과 다른 규칙을 준다. 머리 블록과 라벨 요구가 없고, "Use `autocommit on;` at the top", "Follow neighboring answer-file formatting"이라고 쓴다.
   - "이웃 TC를 따르라"는 지시는 구식 TC 쪽으로 기운다. `origin/develop`의 `sql/**/cases/*.sql` 18009개 가운데 `evaluate 'Case N` 라벨을 쓰는 파일은 440개(2.4%), `Coverage:`가 있는 파일은 393개다.
   - `create-testcases/SKILL.md:10` "Read … applicable AGENTS.md"는 엔진 쪽 AGENTS.md로 읽히기 쉽다. `/home/vimkim/my-cubrid/CUBRID.md:182-191`과 엔진 `docs/pull-requests.md:31-35`도 브랜치와 PR 수명만 다루고, TC 작성 규칙은 다루지 않는다.
3. **기계적인 게이트가 없다.**
   - `cubrid-pr-flow`의 self-review 프롬프트는 엔진 PR만 대상으로 한다(`executors.py:592` "review CUBRID PR #N"). TC 파일을 읽은 self-review subagent(`…/72e41b63…/subagents/agent-ab6e08bb….jsonl`, 12:37Z)에도 `writing-rules`는 0회 나온다.
   - `tc_review_preflight`(`executors.py:232`)는 TC PR에 리뷰어가 요청되었는지만 확인한다.
   - 두 TC 저장소에는 `.github/` 아래에 `CODEOWNERS`만 있다. workflow, lefthook, pre-commit은 없다.
   - `failure-tracker list`에도 관련 항목이 없다.

요약: 규칙이 TC 저장소 안에만 있다. 에이전트는 엔진 worktree에서 Bash로 TC를 쓰기 때문에 그 규칙이 로드되지 않는다. 이를 대신할 스킬 지시도 검사도 없었다.

## 규칙 분류: 기계 검사 vs 판단

| 기계 검사 가능 (SQL, `writing-rules.md` 줄) | 판단 필요 |
|---|---|
| 머리 블록: 첫 문장이 `/** … */`이고 `CBRD-\d+`와 `Coverage:`가 있으며, 그 아래 `Case 1..K:`가 연속 번호다 (31) | 라벨과 Coverage가 실제 쿼리와 답 파일 내용과 맞는가 (50) |
| `evaluate 'Case N: …';`가 1..K 연속이고, Coverage 번호 집합과 같다 (44) | 무엇을 검사할지, bug path, 수정 전후 빌드 결과 (test-perspectives, `sql/AGENTS.md` Before the PR) |
| 라벨이 ASCII다 (46). 블록 주석 안에 `--`, 줄 끝 `;`, `'`, `?`가 없다 (31, 60) | 전제를 설명하는 주석이 충분한가 (54) |
| `;` 뒤 같은 줄에 주석이 없다. 마지막 문장이 `;`로 끝난다 (58) | 위치: Jira 유형, Fix/Planned Version으로 디렉터리 결정 (9–19). 경로 형식만 경고 |
| 제어 줄 형식(64), `--@queryplan` 형식(88), `$` 바인드 줄 형식(73) | 파일 분리 기준 (21), 알려진 오답 처리 (119–121) |
| `cases/X.sql`과 `answers/X.answer`가 짝으로 있고 답 파일이 비어 있지 않다 (23). `cases/`·`answers/`에 잡파일이 없다 (25) | 답 파일 변경 이유를 PR에 쓰기 (`sql/AGENTS.md` The PR) |
| UTF-8, BOM 없음, CR 없음 (27) | 기대값 주석 판별 (52): `-- expect|fails|returns|rows` 휴리스틱으로 경고만 |
| **라벨 문자열이 답 파일에 `Case N: …` 줄로 있다.** CTP가 라벨을 답 파일에 찍는다. 예: `sql/_01_object/_08_primary_foreign_key/_001_create/answers/1060.answer`. 라벨만 고치고 답 파일을 다시 만들지 않은 경우(113)를 잡는다 | `.answer_cci`가 필요한가 (115): `run_cci` 실행 결과로만 알 수 있다 |
| 커밋 메시지 접두어 `Add sql testcase for` / `Revise testcase for` (`sql/AGENTS.md:41`) | |

medium(`medium/rules/`)과 shell(`cubrid-testcases-private-ex/shell/rules/`, 2행부터 시작하는 description block 등)은 형식이 다르다. 그래서 v1 검사기 대상에서 뺀다.

## 선택지

**(a) 지시만 추가.** 스킬에 "TC를 쓰기 전에 `<repo>/<suite>/AGENTS.md`와 `rules/*.md`를 Read로 읽어라"를 넣는다.
- 장점: 비용이 거의 없고, 판단이 필요한 규칙까지 전달된다.
- 단점: 이번 사건 자체가 지시가 로드되지 않아서 생겼다. 긴 세션이나 compaction 뒤에는 지시가 빠지기 쉽고, 확인할 방법도 없다. 단독으로는 부족하다.

**(b) 결정적 검사기 `cubrid-tc-rules-check`.**
- 범위: `git diff --name-status <merge-base(origin/develop, tc/pr-N)>..tc/pr-N`의 `sql/**/cases/*.sql` 가운데 `A`(새 TC)와 `M`(바뀐 기존 TC)이다. 답 파일만 바뀐 경우(엔진 오류 코드 변경 등)는 `.sql`을 고치지 않았으므로 제외한다. 이유는 `writing-rules.md:125` "leave a TC that you have no other reason to change"다.
- 종료 코드: `0` 위반 없음(경고는 출력), `1` 위반 있음, `2` 사용법·git·저장소 오류. `--strict`를 주면 경고도 `1`이 된다. `--json`으로 pr-flow와 연동한다.
- 실행 지점:
  - ① TC를 커밋하거나 push하기 전(스킬 단계).
  - ② `cubrid-pr-flow` `start`와 CI dispatch에서 `tc_review_preflight` 바로 뒤. 위반이 있으면 `tc_rules_violation`으로 막는다.
  - ③ self-review가 결과를 첨부한다.
- 장점: 에이전트가 지시를 놓쳐도 잡힌다. 리뷰어보다 먼저 잡고, 답 파일을 다시 만들었는지도 확인한다.
- 단점: 유지 비용이 든다. canonical 룰북(`tw-kang/cubrid-agent`)이 바뀌면 검사기가 뒤처질 수 있다. 그래서 검사 항목마다 규칙 줄 앵커를 출력한다.

**(c) self-review 체크리스트.** `cubrid-pr-flow`의 `cubrid-code-review` 프롬프트에 "변경된 `tc/pr-N` TC PR도 검토 범위에 넣는다. 검사기 출력을 첨부하고, 판단 항목(위 표 오른쪽)을 확인한다"를 넣는다.
- 장점: 판단이 필요한 규칙을 다루는 유일한 자동 경로다.
- 단점: LLM 판단이라 놓칠 수 있다. 실제로 이번 self-review도 TC 파일을 읽고도 규칙을 보지 않았다. 리뷰 비용도 는다.

**(d) TC 저장소 hook과 CI.** 업스트림 저장소에 GitHub workflow나 lefthook을 둔다.
- 장점: 모든 개발자와 에이전트에 적용된다.
- 단점: QA 합의가 필요하다(`AGENTS.md`의 CUBRIDQA-1505 / `cubrid-agent` PR 절차). 구식 TC가 97%라서 diff 범위로 한정하지 않으면 바로 깨진다.
- 변형 (d′): 로컬 `pre-push` hook. `/home/vimkim/gh/cubrid-testcases/.git/hooks/pre-push`는 모든 worktree가 공유하고 추적되지 않는다. `tc/pr-*` 브랜치를 push할 때만 검사기를 부른다. 업스트림 합의가 필요 없고, Bash로 `git push`해도 걸린다. `--no-verify`로 우회할 수 있다는 한계는 있다.

## 권고

(b)를 중심에 두고 (a)·(c)를 최소한으로 붙인다. (d)는 검사기가 안정된 뒤 QA에 제안한다. 변경 목록:

1. **검사기 추가**: `my-cubrid-skills/cubrid-common/scripts/cubrid-tc-rules-check`(Python, stdlib).
   - 인자: `--repo <tc clone> --branch tc/pr-N [--base origin/develop] [--strict] [--json]`.
   - 위 표 왼쪽 항목을 검사한다. 위반마다 `path:line rule=writing-rules#header-and-labels msg`를 출력한다.
   - fixture 테스트를 `cubrid-common/tests/`에 둔다. 통과 예: 현재 develop의 `1060.sql`, 실패 예: `15912a2cb7`의 cbrd_28051 세 파일.
2. **`cubrid-common/references/testcase-lifecycle.md`에 새 절 "Write a TC by the testcase repo rulebook"을 `## Push TC branches` 앞에 둔다.**
   - (i) TC를 쓰거나 고치기 전에 `<tc repo>/AGENTS.md`, `<suite>/AGENTS.md`, `<suite>/rules/test-perspectives.md`, `<suite>/rules/writing-rules.md`를 Read로 읽는다. cwd가 엔진 worktree이면 TC 저장소 CLAUDE.md는 자동으로 로드되지 않는다.
   - (ii) 커밋하기 전에 `cubrid-tc-rules-check`가 0으로 끝나야 하고, 그 출력을 PR 근거에 남긴다.
   - (iii) 이웃 TC의 형식보다 룰북이 우선한다.
   - `cubrid-common/SKILL.md:18`의 "Before … testcase integration actions, read Testcase lifecycle" 문장에 "or writing a testcase"를 덧붙인다.
3. **`create-testcases/SKILL.md`**: `:32-37` SQL Conventions를 위 절로 가는 링크 한 줄로 바꾼다. `autocommit on`과 "neighboring formatting" 줄은 지운다. shell 절(`:48`)도 `private-ex/shell/rules/`를 가리키게 한다.
4. **`cubrid-ci-trigger/SKILL.md` `## 1a. Check the testcase baseline`**: baseline check 다음에 "변경된 `tc/pr-N`가 있으면 `cubrid-tc-rules-check`가 1로 끝날 때 trigger를 막고 보고한다"를 넣는다.
5. **`cubrid-pr-flow`(`/home/vimkim/gh/cubrid-pr-flow`)**:
   - `executors.py`의 `tc_review_preflight` 바로 뒤에 `tc_rules_preflight`를 추가한다. 로컬 clone에서 `git fetch origin tc/pr-N`을 한 뒤 검사기를 `--json`으로 실행하고, 1이 나오면 `ci_blocked_reason="tc_rules_violation"`으로 막는다.
   - self-review 프롬프트(`executors.py:592` 근처)에 한 줄을 넣는다: "Also review each changed `tc/pr-<N>` TC PR against `<suite>/rules/*.md`: attach `cubrid-tc-rules-check` output and judge labels-vs-answers truth, bug path, premises."
6. **failure-tracker 기록**(`record-failure` 스킬, 별도 승인 후): `my-cubrid-skills :: cubrid-common/references/testcase-lifecycle.md [skill_gap] TC repo rulebook never loaded when TCs are authored from the engine worktree`. 증거는 이 문서다.
7. **판단 영역은 검사기에 넣지 않는다.** 위 표의 오른쪽 열이 그렇다. 라벨 내용이 사실인지, bug path, 위치 결정, 분리 기준, 알려진 오답, `.answer_cci` 필요 여부는 (c) self-review와 사람 리뷰가 맡는다. 검사기는 "형식이 맞다"만 보장하고, "TC가 옳다"고 말하지 않는다.

## 검사기 오탐 위험과 대응

- **구식 기존 TC**: 고칠 때(`M`) 룰북상 위반이지만, 한 줄 버그 수정에도 라벨을 전부 붙이라고 강제하게 된다. 대응: `M`은 기본 오류로 둔다(`writing-rules.md:125`, 이번 리뷰도 1003을 요구했다). 대신 `--waive <path>:<reason>`으로 면제하고, 면제 사유는 출력과 PR 본문에 남긴다. 답 파일만 바뀐 경우는 대상에서 뺀다.
- **답 파일 재생성 일괄 변경**: develop을 병합해서 생긴 `M`은 merge-base 기준 diff라 잡히지 않는다. 범위는 반드시 merge-base로 잡는다.
- **shell, medium, PL/CSQL, `.queryPlan`, `_25_unstable`**: shell과 medium은 v1 대상이 아니다. 파일 목록에 들어 있으면 "skipped: rules not implemented"로 출력하고 0으로 끝낸다(조용히 통과시키지 않는다). PL/CSQL 본문 안의 `;`(58 예외)와 `$` 줄 판단은 경고에 그친다.
- **라벨이 필요 없는 TC**: 케이스가 하나뿐인 아주 작은 TC나 HA `.master.slave1.diff_1`은 예외다. 예외 목록은 룰북 문구에서만 가져온다.
- **기대값 주석 휴리스틱(52)과 경로 규칙(9–19)**: 오탐이 많으므로 경고로만 둔다.
- **룰북 변경 추적**: 검사기 상단에 대응하는 룰북 커밋(`git log -1 origin/develop -- sql/rules/writing-rules.md`)을 기록한다. 실행할 때 그 커밋보다 새 룰북이면 "rulebook changed since checker sync"를 경고한다.

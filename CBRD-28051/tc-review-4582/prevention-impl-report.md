# TC rulebook prevention: implementation report (CBRD-28051, cubrid-testcases#4582)

This report covers the plan in [prevention-proposal.md](prevention-proposal.md). Work ran on 2026-12-03 KST (Herdr Space w2XB, tc-rules-gate). Evidence files are in [prevention-impl/](prevention-impl/).

## 요약 (Korean, 3 lines)

1. TC 작성 규칙 검사기 `cubrid-tc-rules-check`를 추가했다. `tc/pr-8844` 현재 상태(5399dc71e)는 통과하고(오류 0), 리뷰 전 상태(4fbb39bb6)는 오류 8건으로 실패한다.
2. 규칙 위반을 세 곳에서 막는다.
   - `cubrid-pr-flow`는 `/run` 전에 `tc_rules_preflight`로 CI를 막는다.
   - `cubrid-ci-trigger`도 CI 실행 전에 같은 검사로 막는다.
   - self-review 프롬프트는 검사기 출력을 첨부하고, 검사기가 못 보는 판단 항목을 확인하게 한다.
   - `testcase-lifecycle.md`와 `create-testcases`는 TC를 쓰기 전에 규칙집을 Read로 읽으라고 지시한다.
3. 세 저장소(my-cubrid-skills, cubrid-pr-flow, my-cubrid)를 main에 병합하고 push했다. `just sync`를 마쳤고, 진행 중인 리뷰가 없음을 확인한 뒤 서비스를 재시작했다. failure-tracker #52는 `fixed_unverified`로 기록했다.

## Commits (all on `main`, pushed to `origin`)

| Repo | Commit | Change |
|---|---|---|
| vimkim/my-cubrid-skills | `84b028d` | Adds `cubrid-common/scripts/cubrid-tc-rules-check` with 45 tests and fixtures. Adds the section "Write a TC by the testcase repo rulebook" to `testcase-lifecycle.md`, before "Push TC branches". Extends the `cubrid-common` SKILL.md trigger to cover writing a TC. Replaces the SQL Conventions of `create-testcases` with a rulebook link and drops the `autocommit on` and "follow neighbors" lines; its shell section now points to `shell/rules/`. Adds a blocking checker exit to step 1a of `cubrid-ci-trigger`. |
| vimkim/cubrid-pr-flow | `95e7425` | Adds `tc_rules_preflight` and `tc_ci_preflight` (review preflight, then the rules check). They are wired into `start`, the blocked-CI retry, the rerun executor, and the external-runner dispatch. `start` warns early during review-first. The self-review prompt gets a TC rulebook step. Also: a per-TC-head verdict cache, config `tc_rules_waivers`, and the checker on the service PATH. |
| vimkim/my-cubrid | `701581a` | Adds `bin/cubrid-tc-rules-check`, a wrapper that runs the installed `~/.agents/skills/cubrid-common` copy. It is linked into `~/.local/bin`, which is on the service PATH. |

All three were rebased onto the latest `main`, which already held the w2XA `pr-flow-review-label` work (`bee38d2`, `7637625`, `cf7a444`, `7c4d395`). Each was merged with `git merge --ff-only`. The task worktrees and branches have been removed.

Proposal coverage:

| Item | Status |
|---|---|
| 1. Checker | Done. |
| 2. `testcase-lifecycle.md` section | Done. |
| 3. `create-testcases` | Done. |
| 4. `cubrid-ci-trigger` gate | Done. |
| 5. pr-flow `tc_rules_preflight` and self-review line | Done. |
| 6. failure-tracker | Done: #52. |
| 7. Judgment items stay out of the checker | Kept. |
| (d) Upstream hook or CI, or (d′) local pre-push hook | Not done. The proposal defers it until the checker is stable. |

## The checker

`cubrid-tc-rules-check --repo <tc checkout> (--branch <ref> | --pr <N>) [--base origin/develop] [--fetch] [--strict] [--waive path:reason] [--json]`

- **What it reads.** It reads git objects only. It covers `sql/**/cases/*.sql` files with status A or M in `git diff -z --no-renames <merge-base>..<head>`. Answer-only changes are out of scope.
- **Other suites.** Shell and medium files print as `skipped: rules not implemented`.
- **`--pr`.** It checks `origin/tc/pr-<N>`, the branch that CI reads, never a stale local branch.
- **Errors:**
  - header block
  - `Coverage:` (`Case N:` lines in order; ranges and `1 -` lists are reported)
  - `evaluate 'Case N: …';` labels (format, ASCII, order, equal to the Coverage set)
  - labels printed in the `.answer`, and stale labels left in it
  - block comments with `;`, `'`, `?`, or `--`
  - comments after `;`, and two statements on one line
  - last statement without `;`
  - control words in statements, comments, or literals (also across a line end)
  - control and plan directive forms, and controls left on
  - `$` bind lines
  - answer file present and not empty
  - stray files in `cases/` and `answers/`
  - BOM, CR, UTF-8
- **Warnings:** commit subjects (`sql/AGENTS.md`), comments that may state expected values, placement, numbered split names, non-ASCII comments, a `.sql` changed without its `.answer`, and the rulebook changed since checker sync (synced to writing-rules blob `176a848a`).
- **Exit codes and output.** 0 means no error; 1 means an error, or a warning under `--strict`; 2 means a usage, git, or repo error. `--json` follows schema v1.

## Test logs

- [check-tc-pr-8844.txt](prevention-impl/check-tc-pr-8844.txt) (and `.json`): `tc/pr-8844` at `5399dc71e` → **PASS, exit 0**, with 0 errors and 6 warnings.
  - Five warnings are commit subjects such as `[CBRD-28051] …`. They apply only to the next commit; rewriting pushed history would need a force-push, which the rulebook forbids.
  - One warning is a possible expected-value comment in `cbrd_26659_oos_bigone.sql:29`.
- [check-4fbb39bb6.txt](prevention-impl/check-4fbb39bb6.txt) (and `.json`): pre-fix `4fbb39bb6` → **FAIL, exit 1**, 8 errors:
  - `1003.sql`: `header-missing`, `label-missing`.
  - `fixed_part_ddl` and `force_inline_add_column`: `coverage-empty` and `label-missing` each.
  - `self_ref_drop_super`: `coverage-missing`, `label-missing`.
  - Warnings flag `-- fails: row 1 would need 16356 bytes` and `-- one byte more is rejected`.
- [test-my-cubrid-skills.txt](prevention-impl/test-my-cubrid-skills.txt): cubrid-common suites at `84b028d`: 20 + 12 + 45 + 57 tests, all OK.
- [test-cubrid-pr-flow.txt](prevention-impl/test-cubrid-pr-flow.txt): `just check` at `95e7425`, 87 tests OK, exit 0.
- [calibration-develop-labeled-tcs.txt](prevention-impl/calibration-develop-labeled-tcs.txt): file checks over the 408 develop TCs that already use `evaluate 'Case N:` labels.
  - I read samples of every remaining error class. They break the current rulebook as written; several are the rulebook's own counterexamples, such as `--+ holdcas on / off` in a header and `masks … to '?'`.
  - These files fail only when a branch changes them. `--waive` (CLI) and `tc_rules_waivers` (pr-flow config) record approved exceptions.
- **Independent review.** A code-reviewer subagent found no critical defect. I fixed every finding before merge, each with a regression test:
  - collation answer suffixes `.answer_D_*_C_*` were reported as stray files
  - the checker not being on PATH
  - backslash-escape mode now runs only from its `set system parameters` line
  - a repeated `Case N` label is allowed
  - PL/CSQL and trigger regions are found by BEGIN/END depth
  - control words split across a line end
  - two statements on one line
  - non-ASCII paths (`-z`)
  - a plain comment that names control words is no longer flagged
  - a label with a trailing space now matches its answer line
  - a waiver of a `.sql` file covers its answer file
  - the prompt and the hint pass `--base`, and minor-verification rounds skip the TC step
  - JSON guards
  - a separate early-warning dedupe key
  - a verdict cache per TC head for the blocked-CI poll

## Deploy status

- **Skills.** `just sync` in `/home/vimkim/gh/my-cubrid-skills` installed `cubrid-common` (with the executable checker), `create-testcases`, and `cubrid-ci-trigger`; `just list` shows them. `cubrid-tc-rules-check` resolves to `~/.local/bin`.
- **Hold check.** Just before the restart, the pr-flow DB showed no review in `running` state and no action in a running state; the service cgroup held only the main process. Two runs looked active but were not:
  - PR 8844 `ci_state=running` is GitHub CI, which a restart does not affect.
  - PR 8632 `analyze_state=running` has been stale since 2026-11-30, with no child process.
  - The five `pending` actions wait for human dispatch.
- **pr-flow.** `just sync` installed `cubrid-pr-flow` 0.5.0, then `just restart`. The service has been active since 2026-12-03 03:40:58 KST, and `doctor` is all ok.
- **Smoke test** ([deploy-smoke.txt](prevention-impl/deploy-smoke.txt)). The installed `tc_ci_preflight(8844)` returned `None`. The gate's own view, `--pr 8844 --base origin/develop`, gave PASS on `origin/tc/pr-8844` `5399dc71e`, with 6 TC files checked. PR 8844's next `/run` therefore will not be blocked.

## Limits and follow-ups

- The checker proves format only. Label truth against queries and answers, the bug path, placement by Jira fields, file splitting, premises, known wrong results, and the need for `.answer_cci` stay with the self-review and the human reviewer.
- Shell (`cubrid-testcases-private-ex/shell/rules/`) and medium have no checks yet. The checker lists them as skipped and still exits 0.
- **Base branches without the rulebook.** 13 of 16 `origin/feature/*` branches and every `release/*` branch lack `sql/rules/writing-rules.md`. The checker then prints `rulebook-missing` as a warning but still applies the develop rules. pr-flow handles only develop and `feature/**` engine PRs, whose TCs end up on develop.
- Not done: (d) an upstream workflow (needs QA agreement), and (d′) a local `pre-push` hook. Revisit both after the checker has run on a few PRs.
- When `sql/rules/writing-rules.md` changes on develop, every run prints `rulebook-changed`. Then update the checks and `RULEBOOK_SYNC_*` in the script.
- Nothing in any CUBRID/* repository, `tc/pr-8844`, any PR, or JIRA was changed. The only change on the testcase side is `git fetch`, which updated the remote-tracking refs of the local clone `~/gh/cubrid-testcases`.

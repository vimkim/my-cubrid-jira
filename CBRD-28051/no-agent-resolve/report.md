# Report: agents never resolve PR review threads

Brief: `brief.md` in this folder, including the Addendum. Under the Addendum, Greptile resolves its own threads after an `@greptileai review this` re-review.

No GitHub thread was resolved, unresolved, or posted to during this work. No CUBRID/* or JIRA change was made.

## Rule as implemented

- Agents reply to review threads (human and Greptile) and never resolve them. No code path calls `resolveReviewThread` or `unresolveReviewThread`.
- After a reply or fix push, a Greptile re-review is requested with `@greptileai review this`. Greptile then resolves its own threads.
- Threads still unresolved after a bounded wait go to the user, who resolves them personally.
- The one exception is a thread that the user explicitly approves resolving in the current session, thread by thread, in `/cubrid-pr-merge`. The original brief kept this exception. It is written in the shared policy and in `cubrid-pr-merge`.

## Changes (all Tier 1: rebased onto the latest `origin/main`, fast-forward merged into `main`, pushed)

| Repository | Path | Commit | Change |
|---|---|---|---|
| `vimkim/cubrid-pr-flow` | `src/cubrid_pr_flow/executors.py` | `7637625` | The GraphQL query also reads `viewer`, the PR `author`, `latest: comments(last: 20)` and `updatedAt`. `fetch_greptile_feedback` tags each unresolved Greptile thread as `handled` and returns `pending_threads` / `awaiting_user_resolve_threads`. New `strict_since` mode for same-head re-reviews. New helpers `pending_greptile_threads()` and `_greptile_thread_replied()`. The Option A and blocking fix prompts now forbid resolving and explain the re-review. |
| | `src/cubrid_pr_flow/orchestrator.py` | `7637625` | Option A dispatch, `minor-resolved` and the fixing auto-detect use pending threads. The Option A verification head now gets a Greptile re-review (it was `skipped` before). New `_request_greptile_recheck` handles reply-only cleanup on the same head. `_poll_greptile_runs` and `process_review_verdict` honour `greptile_recheck`. New `_report_greptile_threads_for_user` sends the leftover notification. |
| | `src/cubrid_pr_flow/db.py` | `7637625` | `pr_runs.greptile_recheck` column, with a migration and an `upsert_pr_run` parameter. |
| | `src/cubrid_pr_flow/cli.py` | `7637625` | `minor-resolved` help text now means "replied, no code change; requests a bounded Greptile re-review before CI". The command name is unchanged. |
| | `src/cubrid_pr_flow/resources/cubrid-pr-actions-SKILL.md` | `7637625` | Gate summary item 2 rewritten; new safety rule 4, "Never resolve PR review threads". |
| | `README.md` | `7637625` | Option A and `minor-resolved` wording; new bullets "Agents never resolve review threads" and "Greptile resolves its own threads; the user resolves the rest". |
| | `tests/test_pr_flow.py` | `7637625` | test_47 now expects a Greptile re-review and a leftover notice. New tests 56a–56d (see Tests). |
| `vimkim/my-skills` | `skills/resolve-greptile-comments/SKILL.md` | `6022398` | Rewritten. It classifies replied and unreplied threads, posts one `@greptileai review this`, waits at most 10 minutes, and reports three buckets (resolved by Greptile / for the user / needs a reply). The mutation is removed. |
| | `skills/gh-pr-comments-all/SKILL.md`, `README.md` | `6022398` | Pointer wording now says "close out via re-review". |
| `vimkim/my-cubrid-skills` | `cubrid-common/references/cubrid-vimkim.md` | `7c4d395` | New section `## Review thread ownership` (no-agent-resolve, the Greptile re-review rule, and the narrow in-session exception). Option A item 2 rewritten and linked to it. |
| | `cubrid-pr-merge/SKILL.md` | `7c4d395` | Links the rule. Offers `resolve-greptile-comments` for Greptile threads and asks the user to resolve the others. The mutation is kept only for a thread the user explicitly asks to resolve in this session. |
| `vimkim/my-cubrid-workflow` | `automations/pr-final-merge-handoff/src/pr_final_merge_handoff/github.py` | `acc057b` | The blocker message now reads "...; the user resolves them personally before the handoff (agents reply and never resolve threads; for Greptile threads, request `@greptileai review this` so Greptile resolves its own)". |

Skill choice for `resolve-greptile-comments`: the Addendum ("request a re-review instead of resolving") replaces the brief's original choice between refusing and listing only. The skill keeps its name for compatibility, makes one PR comment as its only GitHub write, and lists the threads for the user.

The other skills named in the brief (`cubrid-pr-create`, `cubrid-ci-trigger`, `cubrid-code-review`, `cubrid-review-intake`) do not mention review threads. They inherit the rule through `cubrid-common`, and no reference was added to them. `cubrid-pr-patrol` mentions `unresolved_threads` only to ignore them, so it is unchanged.

## New gate semantics (cubrid-pr-flow)

1. **Pending vs handled.** A Greptile thread is *pending* while it is unresolved and no comment follows the last Greptile comment in it from the PR author or the authenticated `gh` user (`viewer`). Once such a reply exists, the thread is *handled*: it stays unresolved on GitHub and appears in `awaiting_user_resolve_threads`. A later Greptile comment makes it pending again. Summaries stored before this change fall back to the `handled` tag, which is absent there, so they count as pending (the old behaviour).
2. **Option A** dispatches only for minors or pending threads, once (`max_minor_fix_rounds=1`). `minor-resolved` refuses with `greptile_threads_remaining` (`pending_count`, `pending_threads`) while a thread has no reply.
3. **Re-review after Option A.**
   - Code changed: the verification review of the new head also posts `@greptileai review this`. Greptile completion is detected as before (review of the head, or activity after the request).
   - Reply only: `minor-resolved` or the auto-detect in `_poll_fixing_runs` moves the run from `fixing` to `awaiting_greptile` with `greptile_recheck=1` and posts `@greptileai review this` (status `awaiting_greptile_recheck`). In this strict mode only Greptile activity after the request counts, so the old review of the same head does not. The wait also ends early once no unresolved Greptile thread remains.
4. **Bounded wait.** `greptile_timeout` (default 600 s) caps the wait. If posting the request fails, the same timeout still ends the wait.
5. **Hand-off, no loop.** After the re-review or its timeout, `evaluate_review_gate` continues to `/run all`; the Option A round is already spent. If any Greptile thread is still unresolved, it sends one `greptile_threads_for_user` notification per head. The notification lists path, line, id and replied/unreplied state, says that the user resolves them, and says that CI is not blocked. The result also carries `greptile_threads_for_user`. Later ticks neither re-dispatch Option A nor re-request Greptile (covered by test 56c).

## Tests (logs in this folder)

| Repository | Command | Exit | Log |
|---|---|---|---|
| cubrid-pr-flow (`7637625`, on `main`) | `just check` (79 unittest tests plus CLI smoke) | 0 | `test-cubrid-pr-flow.log` |
| cubrid-pr-flow | `uvx ruff check src tests --statistics` (the repo has no ruff config) | 1: 91 findings vs 88 on baseline `bee38d2`. The +3 follow existing file conventions: 1 BLE001 and 1 S110 from the ROLLBACK idiom, 1 RUF100 from `# noqa: E402` on a test import. | `lint-cubrid-pr-flow.log` |
| my-skills | `just test` (46 tests) | 0 | `test-my-skills.log` |
| my-cubrid-skills | anchor check, `resolveReviewThread` grep, `just sync-dry-run` (the repo has no test suite) | 0 | `test-my-cubrid-skills.log` |
| my-cubrid-workflow / pr-final-merge-handoff | `just check` (89 tests plus `ruff check`) | 0 | `test-pr-final-merge-handoff.log` |
| install | `just sync` in my-skills, my-cubrid-skills, pr-final-merge-handoff | 0, 0, 0 | `sync.log` |

New pr-flow tests:

- `test_56a_fetch_greptile_feedback_treats_author_reply_as_handled`: a viewer reply makes a thread handled; another user's reply does not; a later Greptile comment makes it pending again; strict mode ignores the old same-head review and completes once the thread is resolved; the legacy-summary fallback works.
- `test_56b_replied_greptile_thread_requests_rereview_then_ci_without_resolving`: an unreplied thread blocks `minor-resolved`; a reply makes pr-flow post one re-review and wait; Greptile resolving the thread then starts CI with no leftover notice; the prompt forbids resolving.
- `test_56c_greptile_rereview_timeout_hands_threads_to_user_without_loop`: on timeout, CI starts and one `greptile_threads_for_user` notice is sent; further ticks send no new dispatch and no new re-review request.
- `test_56d_no_code_path_calls_resolve_review_thread_mutation`: greps the package for `resolveReviewThread(`, `unresolveReviewThread(` and `mutation {`/`mutation(`.

## Deploy status: deployed

- Checked before the deploy: `cubrid-pr-flow status --json` showed no run in a `running`, `evaluating`, `awaiting_greptile` or `fixing` review state. The two active runs were 8632 (analyze state `running` since 2026-11-30, with no worker process alive) and 8844 (review `failed`, CI `running`; CI runs on GitHub, not in the service). The service cgroup held only the main process and a transient read-only `pr-final-merge-handoff plan` poll. The restart waited until the cgroup held one process. Herdr fix agents run outside this cgroup.
- `just sync` (reinstall) and `just restart` in `~/gh/cubrid-pr-flow`, at 2026-12-03 03:29 KST: exit 0, service `active`, MainPID 3403495. The live DB now has the `pr_runs.greptile_recheck` column. `cubrid-pr-flow install-hermes-skill` refreshed `~/.hermes/skills/cubrid-pr-actions/SKILL.md`. Log: `deploy-cubrid-pr-flow.log`.
- `pr-final-merge-handoff` was reinstalled through its `just sync` (the repo's documented local install).

## Remaining places that still resolve threads

- `~/.agents/skills/poteto-mode/references/bugbot-triage.md` L9–10 tells the agent to "reply ... and resolve the thread" for Cursor Bugbot comments. This is a third-party skill (`backnotprop/pstack`, installed through `npx skills`), not a Tier 1 source, so it was not edited. Its `watch-pr` scripts only read threads; `resolveReviewThreads` there is a fetch helper, not the mutation. Suggestion: override it through a personal rule, or stop using poteto-mode's Bugbot triage on CUBRID PRs.
- `my-cubrid-skills/cubrid-pr-merge/SKILL.md` keeps the mutation for one case: a thread that the user explicitly asks the agent to resolve in the same session. The brief allowed this, and it is the only remaining caller.
- `~/gh/cubrid-pr-flow-tc-rules` (branch `feat/tc-rules-gate`, another Space) still carries the old prompt text ("`resolve-greptile-comments` 등으로 스레드를 resolve하세요") in `executors.py`. Rebasing it onto the new `main` will conflict in `_build_herdr_fix_prompt`. That Space should keep the new text.
- All other hits for `resolveReviewThread` in the pr-flow source and installs, the shared policy and the skills are prohibition text, which test 56d checks for pr-flow.

## 요약

- 에이전트는 리뷰 스레드(사람·Greptile)에 답글만 달고 resolve하지 않습니다. Greptile 스레드는 `@greptileai review this` 재리뷰를 요청해 Greptile이 스스로 resolve하게 하고, 남은 스레드는 사용자가 직접 resolve합니다.
- cubrid-pr-flow는 작성자 답글이 달린 스레드를 처리 완료로 봅니다. Option A 후 재리뷰를 최대 `greptile_timeout`까지 기다린 뒤 CI를 진행하고, 남은 스레드는 `greptile_threads_for_user` 알림으로 넘기며 반복하지 않습니다. 4개 저장소에 커밋·푸시와 테스트를 마쳤습니다.
- pr-flow는 진행 중인 리뷰·수정 작업이 없는 것을 확인한 뒤 재설치·재시작해 배포했습니다. 남은 resolve 경로는 외부 skill poteto-mode의 Bugbot 지침과, 사용자가 같은 세션에서 명시적으로 승인할 때의 `cubrid-pr-merge` 예외뿐입니다.

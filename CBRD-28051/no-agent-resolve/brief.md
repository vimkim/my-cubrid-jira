# Brief: agents never resolve PR review threads; the user resolves them

The user has decided: an agent must not resolve any GitHub PR review thread. This covers human reviewer threads and Greptile bot threads. An agent replies to the thread. The user resolves it personally. Implement this rule in every place that currently tells an agent to resolve a thread, or does it for the agent.

Work only in personal Tier 1 repositories. Read `~/.claude/CLAUDE.md`, `~/.agents/references/git-workflow.md` and each repository's `AGENTS.md` before you edit.

## Places found so far (verify each one, and search for more)

- `/home/vimkim/gh/cubrid-pr-flow`
  - `src/cubrid_pr_flow/executors.py` around L2040-2060: the Option A prompts.
    - "오탐인 Greptile 스레드는 이유를 답글로 남긴 뒤 `resolve-greptile-comments` 등으로 스레드를 resolve하세요"
    - "코드 수정 없이 Greptile 오탐 답글/resolve만 완료한 경우 … minor-resolved"
    - "해결한 Greptile 스레드는 답글 후 resolve하세요"
  - `src/cubrid_pr_flow/resources/cubrid-pr-actions-SKILL.md`, item 2: "Greptile false-positives were resolved".
  - The gate logic counts unresolved threads:
    - `executors.py` around L969-1021, which builds `unresolved_threads`
    - `orchestrator.py` L1081 `unresolved_greptile`, L3084, and L3461 `not unresolved_threads`
    - **Change this logic.** Once agents stop resolving, a Greptile thread stays unresolved after it has been handled. Without a change, pr-flow would dispatch cleanup forever or block. Treat a Greptile thread as handled when the PR author (the authenticated `gh` user) has replied after the last bot comment, or another clear signal shows it. Keep that thread out of the cleanup dispatch, and still never resolve it.
  - Update the `minor-resolved` command help and the README wording. You can keep the command name for compatibility; its meaning becomes "replied, no code change".
- `/home/vimkim/.claude/skills/resolve-greptile-comments/SKILL.md`. Find the real source of this skill, which may be in a skills repository. Make the skill refuse to run, or limit it to listing threads that are ready for the user to resolve, unless the user explicitly asks for that resolve in the current session. Choose and justify one.
- `/home/vimkim/gh/my-cubrid-skills/cubrid-common/references/cubrid-vimkim.md` L25 (Option A cleanup). Add an explicit rule: "Agents reply to review threads and never resolve them; the user resolves threads personally." Put this rule in the shared personal policy, so that `cubrid-pr-create`, `cubrid-ci-trigger`, `cubrid-pr-merge` and the review skills inherit it. Reference the rule from those skills only where they mention threads.
- `/home/vimkim/gh/my-cubrid-skills/cubrid-pr-merge/SKILL.md` L35-38 already resolves only the threads that the user approves. Make sure it stays consistent with the new rule. The user may still explicitly approve a resolve in-session.
- `pr-final-merge-handoff` (in `~/my-cubrid/bin` or wherever `readlink -f $(command -v pr-final-merge-handoff)` points) prints "resolve them before the handoff". Make clear that the user resolves them; it must not suggest that an agent does.
- Search more broadly for `resolveReviewThread`, `resolve` near `thread`, `minor-resolved`, and `resolve-greptile` in:
  - `~/gh/my-cubrid-skills`
  - `~/gh/cubrid-pr-flow`
  - `~/.claude/skills`
  - `~/.agents`
  - `~/my-cubrid`
  - the hcmd / herdr-commander source

## Fact for context

On CUBRID/cubrid#8844:

- Two Greptile threads were resolved by `vimkim`. An agent did this with the user's token during an earlier pr-flow Option A pass.
- hornetmj resolved the thread `r4770581375` personally. That is fine.

## Constraints

- Other Spaces are editing `cubrid-pr-flow` right now (`pr-flow-review-label` w2XA, and possibly `tc-rules-gate` w2XB). Use your own sibling worktree and topic branch, and rebase onto the latest `origin/main` before the fast-forward merge.
- Do not resolve, unresolve, or post on any GitHub thread. Make no CUBRID/* changes and no JIRA changes.
- Add or update tests: the gate treats a replied Greptile thread as handled, and no code path calls `resolveReviewThread`. One way is a test that greps the package for the mutation.
- Run each repository's tests and lint. Commit, then fast-forward merge and push (Tier 1).
- Deploy `cubrid-pr-flow` (reinstall and restart the service) only if no active review or fix dispatch would be interrupted. Check its status first. Otherwise, report the exact deploy command and leave the deploy to the user.

## Report

Write `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/no-agent-resolve/report.md`. Include:

- every place you changed, with its repository, path and commit
- the new gate semantics
- the test commands with exit codes; save the logs next to the report
- the deploy status
- any remaining place that still resolves threads

End with a 3-line Korean summary.

## Addendum (user decision, added after kickoff)

The user decided how Greptile threads get resolved. After an agent replies to a Greptile thread, or pushes a fix for it, the agent requests a Greptile re-review by posting `@greptileai review this` on the PR. Greptile then resolves its own threads. Agents still never call `resolveReviewThread`.
- In pr-flow, after Option A cleanup (whether or not code changed), request the Greptile re-review. pr-flow already posts `@greptileai review this`, so reuse that path. Then count a Greptile thread as handled when Greptile resolves it.
- If Greptile does not resolve a thread after the re-review, the user resolves it. The gate then needs a bounded wait or a timeout with a clear report. It must not loop.
- Change the `resolve-greptile-comments` skill to follow this rule: request a re-review instead of resolving.
- Write this rule in the shared policy (`cubrid-common/references/cubrid-vimkim.md`) next to the no-agent-resolve rule.

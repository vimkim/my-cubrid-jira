# Task: why did new CUBRID SQL TCs break the TC writing rules, and how do we prevent it?

You are a Herdr Tab Lead worker. This is investigation and design only: read files, write one proposal file.
Do not edit any skill, repo, or testcase. Do not post anything.

## Incident

PR CUBRID/cubrid-testcases#4582 (branch `tc/pr-8844`, engine PR CUBRID/cubrid#8844, CBRD-28051). An agent wrote three
new SQL TCs in `sql/_36_guava/cbrd_28051/cases/` and changed the existing `sql/_01_object/_01_type/_002_bit_varbit/cases/1003.sql`.
The reviewer (review 6152112705: `gh api repos/CUBRID/cubrid-testcases/pulls/4582/reviews/6152112705 -q .body`) found that
they ignore the "New TC" section of `sql/rules/writing-rules.md`: no `evaluate 'Case N: ...; result = ...';` labels,
no numbered `Coverage:` list in the header. The agent never read the rules file. Inspect the files at
`git -C /home/vimkim/gh/cubrid-testcases/tc-pr-8844 show 15912a2cb7:<path>` (read only; another worker edits that worktree).

## Investigate

1. The rules: `sql/rules/writing-rules.md`, `sql/rules/test-perspectives.md` in `/home/vimkim/gh/cubrid-testcases/develop`
   (read with `git show origin/develop:<path>`), and any equivalent for shell/medium in
   `/home/vimkim/gh/cubrid-testcases-private-ex/develop` and the public repo (search `rules`, `AGENTS.md`, `CLAUDE.md`,
   `README`). Note which rules are mechanically checkable (labels, Coverage numbering, header block, answer regeneration,
   naming, placement) and which need judgment.
2. The agent workflow that should have loaded them. Skills live in `/home/vimkim/gh/my-cubrid-skills` (also
   `~/.claude/skills`). Read at least: `cubrid-common` (SKILL.md and `references/testcase-lifecycle.md`,
   `references/testkit-focused.md`), `cubrid-pr-create`, `cubrid-ci-trigger` (TC push steps), `cubrid-test-sql-run`,
   `cubrid-test-shell-run`, `cubrid-issue-intake` (Stage 2 implementation), and any skill or tool that writes or pushes
   TCs. Also check `/home/vimkim/my-cubrid/CUBRID.md` and the CUBRID worktree `AGENTS.md`
   (`/home/vimkim/gh/cb/CBRD-28051/AGENTS.md`). Find where a TC is authored or pushed and whether any step says
   "read the TC repo rules". Check whether `failure-tracker` (CLI) already has a related entry (`failure-tracker --help`).
3. Existing automation that could host a check: `cubrid-pr-tc-base-check`, `pr-final-merge-handoff`, `cubrid-pr-flow`
   (self-review), lefthook/pre-commit in the TC repos, GitHub workflows in the TC repos
   (`.github/workflows`), the CTP answer format (does CTP print `evaluate` labels into answers?).

## Deliver

Write `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/tc-review-4582/prevention-proposal.md` in Korean with English
identifiers:
- Root cause (evidence with file:line or command output).
- Options with trade-offs, at least: (a) instruction-only (skills say "read sql/rules/*.md before writing a TC");
  (b) a deterministic checker script (what it checks, scope = new or modified `cases/*.sql` in `tc/pr-<N>` vs its
  develop base, exit codes, where it runs: before TC commit/push, in `cubrid-ci-trigger`/`cubrid-pr-flow` start,
  in the self-review); (c) a reviewer checklist in the self-review (`cubrid-code-review`) for TC PRs; (d) a hook in
  the TC repo itself (would need upstream agreement).
- A recommendation with a concrete, minimal change list (which file, which section, what text or script), and what
  must stay judgment-only. Name the checker's false-positive risks (old-style existing TCs, shell/medium cases).
- Keep it under ~150 lines.

Final message: the proposal path and a 5-line summary.

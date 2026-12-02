# Brief: CBRD-28051 F-E1 fix, verify and add the TC

You are a worker tab. Do NOT push, post to GitHub, or change any PR or JIRA. Do not touch `~/gh/cb/CBRD-28051-pr-8844`, the review worktree, or any other worktree except the two below. Do not use bare `git stash` or any force operation. Build `rm` targets only from literal paths or `${NAME:?}`.

## Context

- Review attempt 6, F-E1 (P2). Read `git -C /home/vimkim/gh/my-cubrid-docs show origin/main:cbrd-28051/code-review-pr8844-171a499-a6/report.md` and `replay/fe1_recheck.sql` in the same directory.
- F-E1: `ALTER TABLE c ADD ATTRIBUTE z INT INHERIT x OF <wider superclass>` is accepted. After it, the next UPDATE of a large FORCE_INLINE row fails with -1397. Cause: the ADD COLUMN row check runs before the attached INHERIT resolution is installed, at the shared `dbt_finish_class`, and `do_alter_may_widen_instance_attributes` returned false for `PT_ADD_ATTR_MTHD`.
- The fix is already edited, but NOT committed, in the engine worktree `/home/vimkim/gh/cb/CBRD-28051`, file `src/query/execute_schema.c` (`git diff`). `do_alter_may_widen_instance_attributes` now returns true for `PT_ADD_ATTR_MTHD` when `alter->info.alter.super.resolution_list != NULL`. For that clause, the widened-class check rolls back to `UNIQUE_SAVEPOINT_ADD_ATTR_MTHD`, which the ADD branch already took, so a rejected ALTER also leaves no new column. Review it; if you find a real defect, fix it minimally and explain why.
- Out of scope: do not change the -1428 "Cannot define class" wording or the R-1 locking note.

## Steps

1. Build: `direnv exec . just build-and-install` in the engine worktree. Log to `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/evidence/build-fe1.log`.
2. Full ctest:
   - Apply `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/evidence/local-only-develop-unit-test-fix.patch` for the local build only.
   - Run `direnv exec . just ctest`. Expect 82/82. Log to `evidence/ctest-fe1.log`.
   - Revert the patch with `git checkout -- unit_tests/oos/test_oos_real_vacuum_server.cpp unit_tests/oos/test_oos_vacuum_server.cpp`. Never commit it.
3. Replays on a fresh scratch DB with `csql -S`:
   - `fe1_recheck.sql`: the `ADD … INHERIT` must now give -1397. `z` must not be added, `x` must stay `bit(8)` from `a6_a`, and the UPDATE must succeed. The control INHERIT alone must still be rejected.
   - The earlier D-1 replays (the scripts used for `evidence/replay-d1-*.out`; see `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/d1/report.md` and `d1/replay/`): results unchanged.
   - Add a positive replay: `ADD … INHERIT` that widens while every row fits is accepted, and `z` and the wider `x` are both present.
   - Add a plain `ADD COLUMN` with no INHERIT: behavior unchanged.
   - Run `cubrid checkdb` and require exit 0.
   - Save everything to `evidence/replay-fe1-*.out`.
4. Run `cubrid-static-check fc874e82ad HEAD`. Do this after the commit, or against the working tree if the tool supports it. Record the result in `evidence/static-check-fe1.txt`.
5. Commit on `CBRD-28051`:
   - Message: `[CBRD-28051] Check FORCE_INLINE rows after ADD with an INHERIT resolution`, with a short body.
   - End the message with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
   - Make sure `git status` is clean afterwards.
6. TC, in the public TC worktree `/home/vimkim/gh/cubrid-testcases/tc-pr-8844`, branch `tc/pr-8844` at `5399dc71e`:
   - Read `sql/AGENTS.md` and `sql/rules/writing-rules.md` (New TC section) completely first.
   - Add the F-E1 cases to `sql/_36_guava/cbrd_28051/cases/cbrd_28051_force_inline_inheritance.sql`:
     - a rejected `ADD … INHERIT`, showing that the schema is unchanged and the row stays updatable
     - an accepted `ADD … INHERIT` when the rows fit
   - Number them as the next Cases, update `Coverage:`, and use `evaluate 'Case N: …; result = …';` labels. Write no expected-result comments.
   - Regenerate the answer against the new build. Review every changed line: the only answer changes are the new cases, and the new cases contain exactly one new `Error:-1397`.
   - Commit as `Revise testcase for cbrd_28051: <what>`.
   - Verify with `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/scripts/sql-attempt.sh`. Use NEW attempt directories `/home/vimkim/tk/28051-fe1-*` and never reuse an existing directory. Run:
     - the whole `sql/_36_guava/cbrd_28051` directory
     - `_01_object/_07_alteration`
     - `1003.sql`
     - `cbrd_26659_oos_bigone.sql`
   - Also run the shell probe `shell/_06_issues/_17_1h/cbrd_20145_1` with `scripts/shell-attempt.sh` against the private TC worktree `/home/vimkim/gh/cubrid-testcases-private-ex/tc-pr-8844`, read-only. All must pass.
   - Save the testkit summaries to `evidence/testkit-28051-fe1-*.txt`.

## Report

Write `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/fe1/report.md`. Include:

- the engine commit SHA and the TC commit SHA
- the diff summary
- each check with its command, exit code and evidence path
- anything not done, and why

End with a 3-line Korean summary.

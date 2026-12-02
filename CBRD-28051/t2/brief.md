# Brief: CBRD-28051 review attempt 7, TC fixes T-2 and draft TC PR bodies T-1

You are a worker tab. Do NOT push, post to GitHub, edit any PR, or touch JIRA. Do NOT change the engine worktree `~/gh/cb/CBRD-28051` (head `492c574637`; you may read it and use its installed build) or the review worktree `~/gh/cb/CBRD-28051-pr-8844`. Do not use bare `git stash` or any force operation. Build `rm` targets only from literal paths or `${NAME:?}`.

## Read first

- The review report: `git -C /home/vimkim/gh/my-cubrid-docs show origin/main:cbrd-28051/code-review-pr8844-492c574/report.md`, its T-1, T-2 and minor findings, and the replay `cbrd-28051/code-review-pr8844-492c574/replay/a7_addinherit.sql` (use `git show origin/main:<path>`; run `git fetch` first).
- The rulebook at origin/develop of the public TC repository, read in full. Get it with `git -C /home/vimkim/gh/cubrid-testcases/tc-pr-8844 show origin/develop:sql/AGENTS.md`, plus every `sql/rules/*.md`; list them with `git ls-tree origin/develop sql/rules/`. Pay particular attention to:
  - New TC (header, numbered `Coverage:`, `evaluate 'Case N: …; result = …';` labels, no expected-result comments)
  - Changing an existing TC
  - The PR section (commit subjects `Add sql testcase for …` / `Revise testcase for …`; new TCs and changes to existing TCs in separate commits; what a PR body must contain)
- For the PR-body requirements of the private shell repository, also read the shell rulebook of the private repository: `git -C /home/vimkim/gh/cubrid-testcases-private-ex/tc-pr-8844 show origin/develop:shell/AGENTS.md`, and any `shell/rules/*.md` if they exist.

## T-2: TC fixes (public worktree `/home/vimkim/gh/cubrid-testcases/tc-pr-8844`, branch `tc/pr-8844`, head `b35ae02a2`)

1. `sql/_36_guava/cbrd_28051/cases/cbrd_28051_force_inline_inheritance.sql`, about L39: the comment "Each table has … a row with a 100-byte value" is wrong. Only `fi_r_c`, `fi_s_sub` and `fi_w_c` have a 100-byte row. Make the comment match the code. Check every other comment in the file against the answer too.
2. Add `ADD CLASS ATTRIBUTE … INHERIT` cases to `cbrd_28051_force_inline_inheritance.sql`: one rejected (-1397; the class attribute is not added; the inherited column keeps its narrow type; the row stays updatable) and one accepted when the rows fit. See the review replay `a7_addinherit.sql` and hornetmj's example: `alter table t add class attribute ca int inherit pad of s2`. To check that the class attribute is absent or present, use the catalog (`db_attribute` has `attr_type` `CLASS` for a class attribute). Number the new Cases next, update `Coverage:`, and add the labels.
3. `sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_bigone.sql` + answer. This is an existing TC from develop, so follow "Changing an existing TC". Its BIT(140000) CREATE is now rejected with -1428, so Cases 1 and 2 only check -493 (no table).
   - Turn the rejected CREATE into a labelled case: -1428, and `db_class` shows that no table was made.
   - Remove the old Cases 1 and 2, or rewrite them so that they test something real. Their write-rejection path is covered by `cbrd_28051_fixed_part_ddl` Case 3; you may say so in the header.
   - Renumber the remaining Cases consistently and make the header Description and `Coverage:` match the real behavior.
   - Keep the other cases unchanged.
4. Generate every answer by running CTP against the installed CBRD-28051 build (`/home/vimkim/.cub/install/CBRD-28051/debug_gcc`, built from `492c574637`; verify with `cubrid_rel` or the build log). Never edit an answer by hand. Then review every changed answer line yourself.
5. `run_cci`: check whether any of the touched cases has an `.answer_cci` file. If a CCI runner is available locally (look at `scripts/sql-attempt.sh` and the native testkit's SQL options, or the `cubrid-test-sql-run` skill), run the touched files through CCI too. If not, state that, and say why the outputs cannot differ, or that they might.
6. Commits:
   - one commit for the new TC (the cbrd_28051 inheritance changes): `Revise testcase for cbrd_28051: …`
   - a separate commit for the existing TC: `Revise testcase for cbrd_26659_oos_bigone: …`
7. Check:
   - `cubrid-tc-rules-check --repo /home/vimkim/gh/cubrid-testcases/tc-pr-8844 --branch tc/pr-8844 --base origin/develop`, with 0 errors. Save the output to `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/t2/rules-check.txt`.
   - Directory-level CTP runs with `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/scripts/sql-attempt.sh` into NEW attempt directories `/home/vimkim/tk/28051-t2-*` (never reuse an existing directory): the whole `sql/_36_guava/cbrd_28051` directory and the whole `sql/_36_guava/cbrd_26659` directory. Both must pass. Save the summaries to `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/evidence/testkit-28051-t2-*.txt`.

## T-1: draft the TC PR titles and bodies (files only; do not apply them)

Write the two drafts under `/home/vimkim/gh/my-cubrid-docs/cbrd-28051/`. Edit those files only, and do not commit; the lead commits them.

- `tc-pr-4582-body.md` and `tc-pr-4582-title.txt`, for CUBRID/cubrid-testcases#4582. The title must look like `[CBRD-28051] Add sql testcase for …`.
- `tc-pr-5283-body.md` and `tc-pr-5283-title.txt`, for CUBRID/cubrid-testcases-private-ex#5283. Follow the shell rules. That PR changes only `shell/_06_issues/_17_1h/cbrd_20145_1/cases/histogram.answer`, adding the `HEAP_GET_MAXSLOTTED_RECLENGTH` line; confirm with `git -C /home/vimkim/gh/cubrid-testcases-private-ex/tc-pr-8844 diff origin/develop...origin/tc/pr-8844 --stat`.

Each body must contain:

- the Jira link `http://jira.cubrid.org/browse/CBRD-28051`
- `Engine PR: CUBRID/cubrid#8844`
- the list of new or changed TC files with their cases; for the public PR, the final tc/pr-8844 content
- before and after build results. Before: develop `fc874e82ad`, without the engine change. You do not need to build develop. Cite the published review replays (`cbrd-28051/code-review-pr8844-0b5698b/replay/*.out`, `code-review-pr8844-171a499-a6/replay/fe1_recheck.out`, and the attempt-7 replays): the DDL is accepted and the next UPDATE fails with -1397, or the oversized CREATE succeeds and the writes fail. Use public `https://github.com/vimkim/my-cubrid-docs/blob/main/...` links. After: `492c574637`, with the CTP pass counts from your runs.
- every changed existing answer line and the reason for it:
  - `cbrd_26659_oos_bigone.answer`
  - `_01_object/_01_type/_002_bit_varbit/answers/1003.answer`
  - for 5283, the `histogram.answer` line `HEAP_GET_MAXSLOTTED_RECLENGTH`: on CREATE, `check_min_record_size` calls `heap_get_maxslotted_reclength`, which sends one new client-server request

Write the bodies in Korean prose, with English identifiers. Use no local paths; use repo-relative paths and public URLs only. Keep each body readable, about one screen if possible.

## Report

Write `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/t2/report.md` with:

- the TC commit SHAs
- the answer diff summary per file
- the rules-check result
- the CTP result directories and counts
- the `run_cci` result or why it was not run
- the paths of the draft PR titles and bodies
- anything not done

End with a 3-line Korean summary.

# Task: apply TC writing rules to PR CUBRID/cubrid-testcases#4582 (review 6152112705)

You are a Herdr Tab Lead worker for CBRD-28051. Work only in the public TC worktree
`/home/vimkim/gh/cubrid-testcases/tc-pr-8844` (branch `tc/pr-8844`). You are its only writer.

## Review to address (hornetmj, COMMENTED, on commit 15912a2cb7)

Read it: `gh api repos/CUBRID/cubrid-testcases/pulls/4582/reviews/6152112705 -q .body`.
Summary: follow the "New TC" section of `sql/rules/writing-rules.md` (read the whole file and
`sql/rules/test-perspectives.md` first):
- Every case starts with `evaluate 'Case N: <expected behavior>; result = <...>';`.
- The header block lists the same numbered cases under `Coverage:`.
- Move expected-result comments (e.g. "fails: row 1 would need 16356 bytes") into the label's `result = ...`;
  keep premise comments such as byte arithmetic.
- Files: `sql/_36_guava/cbrd_28051/cases/cbrd_28051_fixed_part_ddl.sql`,
  `cbrd_28051_force_inline_add_column.sql`, `cbrd_28051_self_ref_drop_super.sql` (no Coverage today),
  and the modified existing TC `sql/_01_object/_01_type/_002_bit_varbit/cases/1003.sql`.
- Note: the error code is now -1428 (`ER_SM_FIXED_PART_EXCEEDS_MAX_RECORD_SIZE`), not -1426 as in the review text.
- Also check `sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_bigone.sql`, which this branch adapted
  (CREATE of t_oos_big_over now fails with -1428; Cases 1 and 2 find no table). Make its labels/Coverage say so if the
  rules require it; keep its other cases unchanged.
- Do not change what any statement tests. Only labels, header, and comment placement change.

## Regenerate and verify answers

Use the native testkit helper (it copies the case group into an attempt dir and runs it against the installed
engine `/home/vimkim/.cub/install/CBRD-28051/debug_gcc`, head 0b5698b5d8):

    bash /home/vimkim/gh/my-cubrid-jira/CBRD-28051/scripts/sql-attempt.sh /home/vimkim/tk/<new-unique-dir> <group-dir> <selection>

- `<group-dir>` is the absolute `.../sql/<...>/<group>` that contains `cases/` and `answers/`; `<selection>` is `cases`
  or `cases/<file>.sql`. Use a new attempt dir each time (for example /home/vimkim/tk/28051h1, h2, ...). Run attempts one
  at a time (they share ports).
- First run with the old answer: it fails; take the produced `<attempt>/group/<group>/cases/<name>.result` and compare it
  with the old `.answer`. The only allowed differences are the added evaluate label lines (and their separators).
  Every query result and error code must stay identical. If anything else differs, stop and report.
- Copy the `.result` to the `.answer`, run again with a fresh attempt dir, and require `success=N fail=0`.
- Save each final `verify.txt` path in your report.

## Commit, do not push

- Commit in `tc/pr-8844` with an English message `[CBRD-28051] Label TC cases and list them in Coverage per the TC writing rules`
  ending with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Do not push.** A gha-ci run on PR #8844 is using `tc/pr-8844` now; the lead pushes later.
- Do not post on GitHub. Write a short Korean reply draft for the reviewer to
  `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/tc-review-4582/reply-draft.md` (what changed, per file).

## Report (final message, and also to `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/tc-review-4582/fix-report.md`)

Commit SHA, files changed, per-file diff summary of old vs new answers (label lines only?), attempt dirs and
verify results (success/fail counts), anything you could not satisfy in the rules and why.

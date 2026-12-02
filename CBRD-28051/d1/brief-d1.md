# Brief: CBRD-28051 D-1 option A (FORCE_INLINE row check on inheritance DDL)

You are a worker tab. Execute this brief, then write a report. Do NOT push, post to GitHub, change PR state, touch JIRA, or touch any worktree other than the two listed below. No bare `git stash`. No force operations. Build `rm` targets only from literal paths or `${NAME:?}`. Never launch GUI programs.

## Context

- Engine worktree (you are its only writer): `/home/vimkim/gh/cb/CBRD-28051`, branch `CBRD-28051`, head `0b5698b5d8` (pushed; PR CUBRID/cubrid#8844, base develop). Do not merge develop.
- Public TC worktree (only writer): `/home/vimkim/gh/cubrid-testcases/tc-pr-8844`, branch `tc/pr-8844`. It has 3 local unpushed commits (`0501ebe9e`, `503bebb03`, `696431a1a`); keep them and build on top.
- Read first: the review report D-1 section: `git -C /home/vimkim/gh/my-cubrid-docs show origin/main:cbrd-28051/code-review-pr8844-0b5698b/report.md` and the replay scripts `cbrd-28051/code-review-pr8844-0b5698b/replay/{addsuper,inherit_resolution,dropsuper_resolution}.sql` (+ `.out`) in the same repo (use `git show origin/main:<path>`).
- The human reviewer's request: https://github.com/CUBRID/cubrid/pull/8844#discussion_r4770581375 (read-only: `gh api repos/CUBRID/cubrid/pulls/comments/4770581375`).
- Existing code: `do_check_force_inline_rows_fit_in_hierarchy` and the `PT_ADD_ATTR_MTHD` branch in `src/query/execute_schema.c` (~L600-650, ~L15269), `sm_min_record_size` / `check_min_record_size` / `check_min_record_size_of_subclasses` / `sm_delete_class_mop` in `src/object/schema_manager.c`, `do_drop` savepoint `UNIQUE_SAVEPOINT_DROP_ENTITY` (~L2898).
- Read the engine root `AGENTS.md` and `/home/vimkim/my-cubrid/CUBRID.md`. For TCs read `/home/vimkim/gh/cubrid-testcases/tc-pr-8844/sql/AGENTS.md` and `sql/rules/writing-rules.md` (New TC section) completely BEFORE writing any TC. These rules are mandatory (a reviewer already rejected this PR's TCs once for not following them): `/** */` header with numbered `Coverage:`, an `evaluate 'Case N: <expected behavior>; result = <...>';` label before each case, no expected-result comments (move expectations into the label), separate commits titled `Add sql testcase for …` / `Revise testcase for …`.

## Task 1: engine (decision D-1, option A, user-approved)

Run the STORAGE FORCE_INLINE row check after every DDL that can widen the resolved instance attributes of an existing class without rewriting rows:

1. `ALTER TABLE … ADD SUPERCLASS` (`PT_ADD_SUPCLASS`)
2. `ALTER TABLE … INHERIT x OF y` (`PT_RENAME_RESOLUTION`)
3. `ALTER TABLE … DROP SUPERCLASS` (`PT_DROP_SUPCLASS`)
4. `DROP TABLE <superclass>` (subclasses re-resolve attributes)

Requirements:
- Run the row scan only for a class whose `sm_min_record_size` grows (record the size of the class and every class under it before the DDL; compare after the new representation is installed). Classes whose minimum does not grow are not scanned.
- On a rejection, roll back to a savepoint so the DDL leaves no change (the class, its subclasses, and rows unchanged). ADD/DROP SUPERCLASS and INHERIT currently end at the shared `dbt_finish_class` near the end of `do_alter_one_clause_with_template`, which takes no savepoint: add one for these clauses. Keep `ER_LK_UNILATERALLY_ABORTED` handling as in the ADD COLUMN branch. Mind the partition-savepoint paths.
- `DROP TABLE`: prefer doing it in `execute_schema.c` (e.g. in `do_drop` / around the drop of one class, under the existing `UNIQUE_SAVEPOINT_DROP_ENTITY`): snapshot the subclasses' minimum sizes before the drop, run the check on those that grew after the drop. Moving logic into the schema manager is acceptable only if clearly simpler; justify it.
- Prefer one shared helper (e.g. snapshot + compare + scan) used by all four paths. Reuse `do_check_force_inline_rows_fit_in_hierarchy` / `do_run_upgrade_instances_domain` (check-only) rather than a new server RPC. Export `sm_min_record_size` if needed.
- The error returned is the same as for ADD COLUMN (-1397 from the check-only scan). Do not add a new error code.
- Update the comments (the ADD COLUMN comment and the helper's Note) so they describe all covered DDLs. Follow the repo's C style (GNU indent style as in surrounding code). Free every allocated list on every path.
- Commit locally on `CBRD-28051` (do not push), message like `[CBRD-28051] Check FORCE_INLINE rows after inheritance DDL that widens a class` with a short body, ending with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Task 2: build and engine verification

- `cubrid-build` skill workflow: `direnv exec . just build-and-install` in the engine worktree (preset debug_gcc). Keep full output in `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/evidence/build-d1.log`.
- Full ctest: develop has a pre-existing compile break in `unit_tests/oos/test_oos_vacuum_server.cpp:1243` and `unit_tests/oos/test_oos_real_vacuum_server.cpp:1048,1096,1431` (`heap_alloc_new_pages` gained a 6th `cubstorage::bestspace *` arg). Apply `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/evidence/local-only-develop-unit-test-fix.patch` (or add `, NULL`) ONLY for the local build, run `direnv exec . just ctest` (expect 82/82; log to `evidence/ctest-d1.log`), then revert those two files with `git checkout -- <the two files>` and confirm `git status` is clean before/after your commit. Never commit that patch.
- Replays: run the three D-1 replay scripts plus `replay/fc1_fc2.sql`, `drop_unwind.sql`, `drop_unwind2.sql` (`--no-auto-commit`) on a fresh scratch DB with `csql -S`. Expected: the four inheritance DDLs are now rejected with -1397, the schema is unchanged, and the following `UPDATE … SET v = v + 1` succeeds; ADD COLUMN unchanged; the other replays unchanged vs. `.out` (ignore timing lines). Then `cubrid checkdb -S <db>` exit 0. Save outputs under `evidence/replay-d1-*.out`. Also show a positive case per clause where min size grows but rows fit (DDL accepted).
- `cubrid-static-check fc874e82ad HEAD` if on PATH; record findings and dispositions.

## Task 3: TCs (public `tc/pr-8844`)

- Add the five D-1 scenarios (the five rows of the report's D-1 table: ADD COLUMN contrast, ADD SUPERCLASS, INHERIT, DROP SUPERCLASS, DROP TABLE of a superclass) as cases, plus an acceptance case where the minimum grows but every row fits. Recommended: a new file `sql/_36_guava/cbrd_28051/cases/cbrd_28051_force_inline_inheritance.sql` (name it as you see fit) with its answer, committed as `Add sql testcase for cbrd_28051: …`. If you instead extend `cbrd_28051_force_inline_add_column.sql`, commit as `Revise testcase for cbrd_28051: …` and keep Case numbering and Coverage consistent.
- Each rejection case also shows the schema is unchanged and the row is still updatable. Make the TC self-cleaning (`drop table if exists` at start and end, subclasses first).
- Generate the answer by running against the installed build, then review every line of the answer by hand (no unexpected errors, the error codes are -1397 where expected).
- Verify with the native testkit: `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/scripts/sql-attempt.sh <attempt-dir> <group-dir> <selection>` (see the script header and the `cubrid-test-sql-run` skill). Run the whole `sql/_36_guava/cbrd_28051` directory, `sql/_01_object/_01_type/_002_bit_varbit/cases/1003.sql`, and `sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_bigone.sql`. Also run one existing inheritance-heavy SQL directory as a regression probe (find one under `sql/_01_object` that uses ADD/DROP SUPERCLASS or INHERIT; keep it to a few minutes). All must pass; save attempt dirs and cite them.
- Shell probe: `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/scripts/shell-attempt.sh` with `shell/_06_issues/_17_1h/cbrd_20145_1` from the private TC worktree `/home/vimkim/gh/cubrid-testcases-private-ex/tc-pr-8844` (read-only for you). Must pass.

## Report

Write `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/d1/report.md`: design (which functions, where the savepoints are, how growth is detected), commit SHAs (engine + TC), each verification with its command, exit code, and evidence path, static-check result, anything not done and why, and a 3-5 line Korean summary suitable for a PR body update and for a reply to the reviewer. Every decisive result must cite an evidence file.

# CBRD-28051 F-E1: report

This report covers F-E1 (P2) from review attempt 6 of CUBRID/cubrid#8844 (`cbrd-28051/code-review-pr8844-171a499-a6/report.md`). The finding: `ALTER TABLE c ADD ATTRIBUTE z INT INHERIT x OF <wider superclass>` was accepted, and the next UPDATE of a large FORCE_INLINE row then failed with -1397. Nothing was pushed or posted. No PR, JIRA issue, or other worktree was changed.

## Result

| Item | Value |
|---|---|
| Engine commit (local, `CBRD-28051`, **not pushed**) | `492c57463761a38f95fed392c5645e379675d479` `[CBRD-28051] Check FORCE_INLINE rows after ADD with an INHERIT resolution`, parent `171a4991d1`. 1 file, +18/-4 |
| Public TC commit (local, `tc/pr-8844`, **not pushed**, ahead of origin by 1) | `b35ae02a27fcfea078d070b2e9a1419ba461666a` `Revise testcase for cbrd_28051: add Cases 11 and 12 for ADD COLUMN with an attached INHERIT`, parent `5399dc71e` |
| Private TC | Not changed. Used read-only, and still clean after the shell run. |
| Worktrees after the work | `git status` is clean in both the engine worktree and the public TC worktree. |

## Diff summary (engine, `src/query/execute_schema.c`)

- `do_alter_may_widen_instance_attributes()`: `PT_ADD_ATTR_MTHD` no longer always returns false. It now returns `alter->info.alter.super.resolution_list != NULL`. ADD COLUMN still checks its own new columns right after its first `dbt_finish_class`, but an attached INHERIT is installed later, at the shared `dbt_finish_class`. With this change the widened-class check also runs after that INHERIT. The function header comment now says this.
- `do_alter_one_clause_with_template()`: a new local `widen_savepoint`, which defaults to `UNIQUE_SAVEPOINT_CHANGE_INHERITANCE`. For `PT_ADD_ATTR_MTHD` no new savepoint is taken. `widen_savepoint` is set to `UNIQUE_SAVEPOINT_ADD_ATTR_MTHD`, which the ADD branch already took before it installed the new columns. A rejection from `do_check_force_inline_rows_of_widened_classes` rolls back to `widen_savepoint`, so a rejected `ADD … INHERIT` also leaves no new column.
- Sizes are saved after the ADD's first `dbt_finish_class` and before the INHERIT's `dbt_finish_class`. The baseline therefore already includes `z`, and only the growth that the INHERIT causes is checked. ADD COLUMN's own check had already accepted `z`.

### Review of the uncommitted fix

I found no defect and changed nothing in the fix. Points I checked:

- **Is the savepoint always taken?** The widen path for `PT_ADD_ATTR_MTHD` is reached only when `error == NO_ERROR` after the ADD branch. That branch sets `error` from `tran_system_savepoint (UNIQUE_SAVEPOINT_ADD_ATTR_MTHD)` first, so the savepoint that `widen_savepoint` names always exists.
- **Error paths that return without that rollback:** the `do_save_min_record_sizes` failure and the `dbt_finish_class` failure. Both return an error to `do_alter`, which rolls back to its own `UNIQUE_SAVEPOINT_MULTIPLE_ALTER` (`execute_schema.c`, `error_exit` of `do_alter`). The pre-existing `do_add_resolutions` failure after the ADD branch behaves the same way, so nothing leaks.
- **Partition clauses** are still excluded by `!partition_savepoint`.
- **Plain ADD with no INHERIT:** the predicate returns false, as before, so the code path is unchanged. The replays confirm this.
- **Style nit, not changed:** the `PT_ADD_ATTR_MTHD` case now returns the same value as `default`, so it could be merged into `default`. I kept the explicit case, because its comment explains why ADD is special.

## Checks

| Check | Command | Exit / result | Evidence |
|---|---|---|---|
| Build + install (debug_gcc) | `direnv exec . just build-and-install` (with the local-only unit-test patch applied) | The build succeeded, but the install was deferred with exit 75: a stale `cub_master` (PID 3809833, about 2 h old, no server) of this install was running. I stopped it with `cubrid service stop`, then ran `cubrid-build-coordinator install 0`: **exit 0**. No compiler warning in `execute_schema.c`. | [evidence/build-fe1.log](../evidence/build-fe1.log), [evidence/master-stop-fe1.log](../evidence/master-stop-fe1.log) |
| Full ctest | `direnv exec . just ctest` | **exit 0, 82/82 passed** | [evidence/ctest-fe1.log](../evidence/ctest-fe1.log) |
| Local-only patch | `git apply evidence/local-only-develop-unit-test-fix.patch`, then `git checkout -- unit_tests/oos/test_oos_real_vacuum_server.cpp unit_tests/oos/test_oos_vacuum_server.cpp` | Reverted before the commit. `492c574637` contains only `execute_schema.c`. | `git show --stat 492c574637` |
| GNU indent 2.2.11 | `indent -l120 -lc120` on a copy of the file; lefthook `codestyle` at commit | No change; the hook passed. | - |
| Replay: F-E1 recheck | `csql -S -u dba fe1db -i fe1/replay/fe1_recheck.sql` (fresh scratch DB `fe1db`, in its own `CUBRID_DATABASES` under the session scratchpad) | `ADD ATTRIBUTE z INT INHERIT x OF a6_b` is now **rejected** (16360 > 16236 bytes, the -1397 message). Only `x` is listed, as `bit(8)` from `a6_a`, so `z` was not added. The UPDATE succeeds (`v` = 1). The control `INHERIT x OF a6_ib` alone is still rejected (16356 bytes), and `x` stays `bit(8)`. Before the fix: [fe1/replay/fe1_recheck.pre-fix.out](replay/fe1_recheck.pre-fix.out). | [evidence/replay-fe1-fe1_recheck.out](../evidence/replay-fe1-fe1_recheck.out) |
| Replay: D-1 scripts, unchanged | `d1/replay/{addsuper,inherit_resolution,dropsuper_resolution,fc1_fc2,drop_unwind,positive,extra}.sql`, and `drop_unwind2.sql` and `txn.sql` with `--no-auto-commit`, in the D-1 order on the same DB | All 9 are **identical** to `evidence/replay-d1-*.out` after the timings and the direnv banner are removed. | `evidence/replay-fe1-d1-*.out` |
| Replay: positive `ADD … INHERIT` | `… -i fe1/replay/positive_add_inherit.sql` | With an 8000-byte FORCE_INLINE row, `ADD ATTRIBUTE z INT INHERIT x OF fp_b` is **accepted**: `x` is `bit(1600)` from `fp_b`, `z` is present, and the UPDATE succeeds (`v` = 1, `z` = 7). It is also accepted when the row is in a subclass (`fq_d`), which gets both `x bit(1600)` and `z`. Negative through a subclass: when `fr_d` holds the 16100-byte row and `fr_c` is altered, the ALTER is rejected, `z` is absent in both classes, `x` stays `bit(8)`, and the UPDATE succeeds. | [evidence/replay-fe1-positive_add_inherit.out](../evidence/replay-fe1-positive_add_inherit.out) |
| Replay: plain ADD COLUMN | `… -i fe1/replay/plain_add.sql` | Unchanged behavior: `ADD COLUMN pad bit(1600)` is rejected (16356); `ADD COLUMN z int` is accepted. A plain ADD on a class whose resolution was set at CREATE is accepted, and `x` stays `bit(8)`. An ADD on a superclass of the large row is rejected through the hierarchy. Every UPDATE succeeds. | [evidence/replay-fe1-plain_add.out](../evidence/replay-fe1-plain_add.out) |
| Replay: savepoint scope | `csql -S --no-auto-commit … -i fe1/replay/txn_add_inherit.sql` | The rejected `ADD … INHERIT` rolls back only to the ADD savepoint. The INSERT earlier in the same transaction survives (2 rows), `z` is absent, `x` is `bit(8)`, and the UPDATE of both rows succeeds. | [evidence/replay-fe1-txn_add_inherit.out](../evidence/replay-fe1-txn_add_inherit.out) |
| checkdb | `cubrid checkdb -S fe1db` after all replays | **exit 0** | [evidence/replay-fe1-checkdb.out](../evidence/replay-fe1-checkdb.out) |
| Static check | `cubrid-static-check fc874e82ad HEAD`, after the commit (HEAD = `492c574637`) | **exit 1**, from lizard flags only, the same two as D-1. `do_alter_one_clause_with_template`: CCN 187→198, of which 197→198 comes from this commit; length +66. `do_drop`: 9→14, unchanged since D-1. cppcheck 0, clang-tidy 0, CPD 0 new. | [evidence/static-check-fe1.txt](../evidence/static-check-fe1.txt) |
| Testkit: answer generation | `sql-attempt.sh /home/vimkim/tk/28051-fe1-a1 …/cbrd_28051 cases/cbrd_28051_force_inline_inheritance.sql` | NOK against the old answer, as expected. Its `.result` became the new answer. | [evidence/testkit-28051-fe1-a1.txt](../evidence/testkit-28051-fe1-a1.txt) |
| Testkit: whole `sql/_36_guava/cbrd_28051` | `sql-attempt.sh /home/vimkim/tk/28051-fe1-a2 …/cbrd_28051 cases` | runner 0, **4/4** | [evidence/testkit-28051-fe1-a2.txt](../evidence/testkit-28051-fe1-a2.txt) |
| Testkit: `sql/_01_object/_07_alteration` | `…/28051-fe1-a3 …/_07_alteration .` | runner 0, **70/70** | [evidence/testkit-28051-fe1-a3.txt](../evidence/testkit-28051-fe1-a3.txt) |
| Testkit: `_01_object/_01_type/_002_bit_varbit/cases/1003.sql` | `…/28051-fe1-a4` | runner 0, **1/1** | [evidence/testkit-28051-fe1-a4.txt](../evidence/testkit-28051-fe1-a4.txt) |
| Testkit: `_36_guava/cbrd_26659/cases/cbrd_26659_oos_bigone.sql` | `…/28051-fe1-a5` | runner 0, **1/1** | [evidence/testkit-28051-fe1-a5.txt](../evidence/testkit-28051-fe1-a5.txt) |
| Shell probe: private `shell/_06_issues/_17_1h/cbrd_20145_1` | `bash shell-attempt.sh /home/vimkim/tk/28051-fe1-s1 <private>/shell <private>/shell/_06_issues/_17_1h/cbrd_20145_1` | runner 0, **1/1**. The private worktree is still clean (`git status --short` prints 0 lines). | [evidence/testkit-28051-fe1-s1-shell.txt](../evidence/testkit-28051-fe1-s1-shell.txt) |

Each attempt directory `/home/vimkim/tk/28051-fe1-*` was new; the runner checked that before each run. The csql replays print the -1397 message text without its number. The number appears as `Error:-1397` in the TC answer.

**Build identity.** The installed binaries were built from the working tree whose `execute_schema.c` is byte-identical to `492c574637`. The only other change in that tree was the local-only unit-test patch, which touches only `unit_tests/`. The CTP result directories end in `171a499` because the version string uses the HEAD at build time, before the commit.

## TC (`sql/_36_guava/cbrd_28051/cases/cbrd_28051_force_inline_inheritance.sql` + answer)

I read `sql/AGENTS.md` and `sql/rules/writing-rules.md` in full first.

- **Header:** the Scenario now names "INHERIT (alone or attached to ADD COLUMN)", and `Coverage:` gains Case 11 and Case 12. The block comment has no `;` at a line end and no `'`, `?`, `--`, or CTP control words. The file is ASCII.
- **Case 11:** `evaluate 'Case 11: ADD COLUMN z with INHERIT x of the bit(1600) superclass is rejected, z is not added, x keeps bit(8) and the row stays updatable; result = -1397'`. It creates `fi_w_a (x bit(8))`, `fi_w_b (x bit(1600))`, and `fi_w_c under fi_w_a, fi_w_b … inherit x of fi_w_a`, with a 16100-byte row and a 100-byte row. It runs `alter table fi_w_c add column z int inherit x of fi_w_b`, which gives `Error:-1397`. `db_attribute` lists only `x bit(8)` from `fi_w_a`, the UPDATE affects 1 row, and the row is still 16100 bytes. A `--` premise comment explains that `z` alone fits and that the INHERIT does the widening.
- **Case 12:** the same tables without the large row, as Cases 8 and 9 do (a `--` comment states the reuse). The same ALTER is accepted: `x` is `bit(1600)` from `fi_w_b`, `z` is an INTEGER, and the UPDATE sets `v` = 1 and `z` = 7.
- The new tables are added to the leading `drop table if exists` and to the final drop, subclass first. There are no expected-result comments.
- **Answer review:** `git diff --numstat` prints `46 0`, so no line was removed. All 46 added lines belong to Cases 11 and 12, which sit after Case 10 and before the final drops. They contain exactly one `Error:` line, `Error:-1397`, right after the Case 11 ALTER. The answer now has 8 `Error:` lines (Cases 1–7 and 11).

## Not done, and why

- **No push, CI trigger, PR or TC PR body change, reviewer reply, or JIRA change**, as the brief requires. Both commits are local only.
- **The TC was not run on a build without the fix.** The behavior without the fix is in the review's published replay ([fe1_recheck.pre-fix.out](replay/fe1_recheck.pre-fix.out): accepted, then -1397 on UPDATE). There, Case 11 would print the ALTER as accepted, list `x bit(1600)` and `z`, and print `Error:-1397` on the UPDATE instead of on the ALTER.
- **`run_cci` / `.answer_cci`:** not run, as in D-1. The new cases print no plan or server message.
- **Client/server mode for the replays, HA, other page sizes, and concurrency:** not run. The replays use SA mode; the testkit runs use CS.
- **One environment action outside the steps:** I stopped a stale `cub_master` of `/home/vimkim/.cub/install/CBRD-28051/debug_gcc` (no server attached; probably left by the review attempt-6 replay on `revdb6`), because the install refused to run while it was alive. No database or other worktree was touched.
- **Left for the human:**
  - push `492c574637` to the PR head `vimkim:CBRD-28051` and `b35ae02a2` to `tc/pr-8844`;
  - update the PR and TC PR bodies (Cases 11 and 12, and the ADD … INHERIT scope);
  - request the delta review of F-E1 and trigger CI.
- **Kept out of scope, as the brief says:** the -1428 wording and the R-1 locking note.

## 한국어 요약

- F-E1 수정(`ADD … INHERIT`도 INHERIT 설치 뒤 FORCE_INLINE 행 검사를 하고, 거부되면 ADD savepoint로 되돌림)을 검토했습니다. 결함이 없어 그대로 `492c574637`로 커밋했습니다. 빌드, ctest 82/82, checkdb exit 0을 확인했습니다.
- 재현 결과입니다. `ADD … INHERIT`는 이제 -1397로 거부됩니다. 이때 `z`가 추가되지 않고, `x`는 `bit(8)`로 남고, UPDATE도 성공합니다. 행이 들어가는 경우에는 허용됩니다. D-1 재현 9개와 일반 ADD COLUMN의 동작은 그대로입니다.
- TC에 Case 11(거부)과 Case 12(허용)를 추가해 `b35ae02a2`로 커밋했습니다. answer는 46줄 추가, 0줄 삭제이고 새 `Error:-1397`은 1개입니다. testkit 4/4, 70/70, 1/1, 1/1과 shell 1/1이 모두 통과했습니다. push와 게시는 하지 않았습니다.

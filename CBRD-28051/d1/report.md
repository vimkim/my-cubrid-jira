# CBRD-28051 D-1 option A: report

Engine PR CUBRID/cubrid#8844, decision D-1 option A (from the review report `cbrd-28051/code-review-pr8844-0b5698b/report.md`), and hornetmj's request [r4770581375](https://github.com/CUBRID/cubrid/pull/8844#discussion_r4770581375). Nothing was pushed or posted. No PR state, JIRA, or other worktree was changed, with one accident in an old attempt directory, described under [Incident](#incident).

## Result

| Item | Value |
|---|---|
| Engine commit (local, `CBRD-28051`, not pushed) | `171a4991d1` `[CBRD-28051] Check FORCE_INLINE rows after inheritance DDL that widens a class`, parent `0b5698b5d8`. 3 files, +268/-19 |
| Public TC commit (local, `tc/pr-8844`, not pushed) | `5399dc71e` `Add sql testcase for cbrd_28051: reject inheritance DDL that a FORCE_INLINE row cannot hold`, on top of the kept `0501ebe9e`, `503bebb03`, `696431a1a` |
| Private TC | No change. It was used read-only. |
| Error code | Same as ADD COLUMN: -1397 (`ER_HEAP_OOS_OVERPASS_MAXOBJ_SIZE`) from the check-only scan. No new code. |

## Design

**Shared helper (all in `src/query/execute_schema.c`)**

- `do_save_min_record_sizes (class_mop, &sizes)` records `sm_min_record_size (smclass->attributes)` for the class and for every class under it, through `users`, recursively and deduplicated. It fetches with `AU_FETCH_READ` under `AU_SAVE_AND_DISABLE`, as the existing ADD COLUMN helper does. The list is a small C linked list, `DO_MIN_RECORD_SIZE`.
- `do_check_force_inline_rows_of_widened_classes (parser, sizes)` runs after the new representation is installed. It skips classes that the DDL deleted (`WS_IS_DELETED`), refetches each other class, and when `sm_min_record_size` is now greater than the saved value, it runs `do_check_force_inline_rows_fit`. **A class whose minimum does not grow is not scanned.**
- `do_check_force_inline_rows_fit (parser, class_mop, smclass)` is the per-class body, split out of `do_check_force_inline_rows_fit_in_hierarchy`. It runs only for an `SM_CLASS_CT` with a heap and a FORCE_INLINE attribute. It calls the existing check-only `do_run_upgrade_instances_domain (…, true)`, so no new server RPC is added. ADD COLUMN still uses the hierarchy walker, so its behavior is unchanged.
- `do_free_min_record_sizes` frees the list. Every path frees it: snapshot error, `dbt_finish_class` failure, after the check, and both `do_drop` exits.
- `sm_min_record_size` in `schema_manager.c` changed from `static` to exported, declared in `schema_manager.h`. Its body is unchanged.

**ALTER clauses (`do_alter_one_clause_with_template`)**

- `do_alter_may_widen_instance_attributes (alter)` returns true for `PT_ADD_SUPCLASS`, `PT_DROP_SUPCLASS`, `PT_RENAME_RESOLUTION` (INHERIT), `PT_DROP_ATTR_MTHD`, and `PT_RENAME_ATTR_MTHD`. It also returns true for any clause that carries an `INHERIT` resolution list, such as `ADD SUPERCLASS b INHERIT x OF b`. It returns false for ADD COLUMN, which has its own check and returns early, and for `PT_DROP_RESOLUTION`, which the grammar cannot produce.
- Just before the shared `dbt_finish_class`, when that predicate is true and `partition_savepoint` is false, the function takes the new savepoint `UNIQUE_SAVEPOINT_CHANGE_INHERITANCE` (`"cHANGEiNHERITANCE"`) and saves the sizes. After a successful `dbt_finish_class` it runs the check. On an error other than `ER_LK_UNILATERALLY_ABORTED`, it rolls back to that savepoint and returns, as in the ADD COLUMN branch.
- Partition clauses keep their own `UNIQUE_PARTITION_SAVEPOINT_ALTER` path. The predicate never matches them, and the `!partition_savepoint` guard makes that explicit. `do_alter` also keeps its outer `UNIQUE_SAVEPOINT_MULTIPLE_ALTER`.

**DROP TABLE (`do_drop`, under the existing `UNIQUE_SAVEPOINT_DROP_ENTITY`)**

- Before any class is dropped, a first pass over every class in the statement saves the sizes of each class and the classes under it. After all drops succeed, the check runs once. On an error it goes to the existing `error_exit`, which rolls back to `UNIQUE_SAVEPOINT_DROP_ENTITY`.
- The check runs after all drops, not after each one, so that `DROP TABLE r_a, r_c` is not rejected because of `r_c`, which the same statement drops (TC Case 10). It stays in `execute_schema.c`, as the brief prefers. Nothing moved into the schema manager.

**Scope beyond the four clauses in the brief.** At `0b5698b5d8`, before the change, `ALTER TABLE <super> DROP COLUMN x` and `ALTER TABLE <super> RENAME COLUMN x AS y` also make a subclass that had `INHERIT x OF <super>` resolve `x` to a wider column of another superclass. The subclass's rows are not rewritten, and the next UPDATE fails with -1397 ([replay-pre-d1-probe.out](../evidence/replay-pre-d1-probe.out), transcribed from the terminal before the rebuild). Option A says "every DDL that can widen", these two clauses run through the same shared `dbt_finish_class`, and growth detection keeps them free when nothing grows, so I included them. They are listed for the reviewer to accept or narrow. `ALTER … MODIFY` of a superclass column with subclasses is refused by the engine, and CHANGE/MODIFY rewrites rows through `do_check_rows_fit_in_hierarchy`, so neither needs this check.

**Locking note.** The snapshot fetches subclasses with `DB_FETCH_READ` (SCH_S) before the DDL takes SCH_M on them, so subclasses are now locked a little earlier. `db_find_class` already takes SCH_S on the target class before its SCH_M (`locator_find_class_with_purpose`). The upgrade pattern is therefore not new, and in ALTER the root is already held under SCH_M by `dbt_edit_class` when the snapshot runs. I did not run a concurrency test.

## Verification

| Check | Command | Exit / result | Evidence |
|---|---|---|---|
| Build + install (debug_gcc) | `direnv exec . just build-and-install` (local-only unit-test patch applied) | exit 0; no warning or error in `execute_schema.c` or `schema_manager.c` | [evidence/build-d1.log](../evidence/build-d1.log) |
| Full ctest | `direnv exec . just ctest` | exit 0, **82/82 passed** | [evidence/ctest-d1.log](../evidence/ctest-d1.log) |
| Local-only patch | `git apply evidence/local-only-develop-unit-test-fix.patch`, then `git checkout -- unit_tests/oos/test_oos_real_vacuum_server.cpp unit_tests/oos/test_oos_vacuum_server.cpp` | Reverted before the commit. `git status` was clean after the commit, and the patch is not in `171a4991d1`. | `git show --stat 171a4991d1` (3 src files only) |
| GNU indent 2.2.11 | `.github/workflows/codestyle.sh` on the 3 files; lefthook codestyle at commit | No change | - |
| D-1 replay: ADD COLUMN, ADD SUPERCLASS | `csql -S -u dba d1db -i replay/addsuper.sql` (fresh scratch DB `d1db`) | ADD COLUMN rejected as before. ADD SUPERCLASS is **now rejected**, `pad` is not added, and `UPDATE` sets `v` to 1. | [evidence/replay-d1-addsuper.out](../evidence/replay-d1-addsuper.out) |
| D-1 replay: INHERIT, DROP SUPERCLASS | `… -i replay/inherit_resolution.sql` | Both **rejected**. `x` stays `bit(8)` from `i_a`/`d_a`, and the UPDATE succeeds. | [evidence/replay-d1-inherit_resolution.out](../evidence/replay-d1-inherit_resolution.out) |
| D-1 replay: DROP TABLE of a superclass | `… -i replay/dropsuper_resolution.sql` | **Rejected**. `x` stays from `r_a`, and the UPDATE succeeds (`v`=2). | [evidence/replay-d1-dropsuper_resolution.out](../evidence/replay-d1-dropsuper_resolution.out) |
| Earlier replays unchanged | `fc1_fc2.sql`, `drop_unwind.sql`, `--no-auto-commit drop_unwind2.sql` | Identical to the published `.out` after removing the timing; the only difference is my appended `EXIT=0` line. | [replay-d1-fc1_fc2.out](../evidence/replay-d1-fc1_fc2.out), [replay-d1-drop_unwind.out](../evidence/replay-d1-drop_unwind.out), [replay-d1-drop_unwind2.out](../evidence/replay-d1-drop_unwind2.out) |
| Positive cases (minimum grows, rows fit) | `… -i replay/positive.sql`, with 8000-byte FORCE_INLINE rows | ADD SUPERCLASS, INHERIT, DROP SUPERCLASS and DROP TABLE are all **accepted**; `x`/`pad` become `bit(1600)`, and every UPDATE succeeds. | [evidence/replay-d1-positive.out](../evidence/replay-d1-positive.out) |
| Extra clauses and edges | `… -i replay/extra.sql` | DROP COLUMN and RENAME COLUMN of the superclass are rejected. A grandchild widened by ADD SUPERCLASS on its parent is rejected. `ADD SUPERCLASS … INHERIT` is rejected. `DROP TABLE m_a, m_c` is accepted. A class with no FORCE_INLINE is accepted (its value moves to OOS). | [evidence/replay-d1-extra.out](../evidence/replay-d1-extra.out) |
| Savepoint scope | `csql -S --no-auto-commit … -i replay/txn.sql` | A rejected ADD SUPERCLASS rolls back only to its own savepoint. The earlier INSERT in the same transaction survives (2 rows), and t_sub keeps no superclass. | [evidence/replay-d1-txn.out](../evidence/replay-d1-txn.out) |
| checkdb | `cubrid checkdb -S d1db` after all replays | exit 0 | [evidence/replay-d1-checkdb.out](../evidence/replay-d1-checkdb.out) |
| Static check | `cubrid-static-check fc874e82ad HEAD` | exit 1 because of the lizard flags only. cppcheck 0, clang-tidy 0, CPD 0 new. | [evidence/static-check-d1.txt](../evidence/static-check-d1.txt) |
| Testkit: answer generation | `sql-attempt.sh /home/vimkim/tk/28051-d1-a1 …/cbrd_28051 cases/cbrd_28051_force_inline_inheritance.sql` | NOK against a placeholder answer, as expected. The `.result` file became the answer, which I reviewed line by line. | [evidence/testkit-28051-d1-a1.txt](../evidence/testkit-28051-d1-a1.txt) |
| Testkit: whole `sql/_36_guava/cbrd_28051` | `sql-attempt.sh /home/vimkim/tk/28051-d1-a2 …/cbrd_28051 cases` | runner 0, **4/4** | [evidence/testkit-28051-d1-a2.txt](../evidence/testkit-28051-d1-a2.txt) |
| Testkit: `_01_object/_01_type/_002_bit_varbit/cases/1003.sql` | `…/28051-d1-a3` | runner 0, **1/1** | [evidence/testkit-28051-d1-a3.txt](../evidence/testkit-28051-d1-a3.txt) |
| Testkit: `cbrd_26659_oos_bigone.sql` | `…/28051-d1-a4` | runner 0, **1/1** | [evidence/testkit-28051-d1-a4.txt](../evidence/testkit-28051-d1-a4.txt) |
| Testkit, inheritance regression probe: whole `sql/_01_object/_07_alteration` (class add/drop/change/rename and attribute rename; it includes ADD/DROP SUPERCLASS and INHERIT) | `…/28051-d1-a5 … .` | runner 0, **70/70** | [evidence/testkit-28051-d1-a5.txt](../evidence/testkit-28051-d1-a5.txt) |
| Testkit, extra probe: `sql/_01_object/_10_system_table/_002_db_direct_super_class` | `…/28051-d1-a6 … cases` | runner 0, **15/15** | [evidence/testkit-28051-d1-a6.txt](../evidence/testkit-28051-d1-a6.txt) |
| Shell probe: private `shell/_06_issues/_17_1h/cbrd_20145_1` | `bash shell-attempt.sh /home/vimkim/tk/28051-d1-s1 <private>/shell <private>/shell/_06_issues/_17_1h/cbrd_20145_1` | runner 0, **1/1**. The private worktree stayed clean. | [evidence/testkit-28051-d1-s1-shell.txt](../evidence/testkit-28051-d1-s1-shell.txt) |

The csql replays print the -1397 message text without its number ("The record cannot be stored … after moving eligible variable-length columns to out-of-row storage"). The number appears as `Error:-1397` in the TC answer.

The installed binaries were built from a tree identical to `171a4991d1`; no source changed between the build and the commit. The CTP result directory name ends in `0b5698b` because the build version string uses the HEAD at build time.

### Static-check dispositions

| Finding | Disposition |
|---|---|
| `do_alter_one_clause_with_template` CCN 187→197, length +56 (this count includes the earlier ADD COLUMN hunk of the PR) | Accepted. The snapshot, the savepoint and the post-check have to sit around the shared `dbt_finish_class` of this legacy switch; the logic itself lives in helpers. |
| `do_drop` CCN 9→14, length +32 | Accepted. The size-saving loop over the statement's classes and the post-check need the savepoint and the error exit of `do_drop`. It could be split out into a helper if a reviewer asks. |

## TC (`sql/_36_guava/cbrd_28051/cases/cbrd_28051_force_inline_inheritance.sql` + answer)

This is a new file, because these cases need superclass/subclass setups that the ADD COLUMN file does not have. It follows `sql/AGENTS.md` and `writing-rules.md` (New TC). The `/** */` header has a numbered `Coverage:`. Each case starts with `evaluate 'Case N: …; result = …'`. No comment states an expected result. The file is ASCII, has no `'`, `?`, or trailing `;` inside the block comment, and has no CTP control words. It runs `drop table if exists` at the start and drops everything at the end, subclasses first. The commit is titled `Add sql testcase for …`.

- Case 1: contrast, ADD COLUMN `bit(1600)` gives -1397.
- Cases 2–5: the four D-1 clauses (ADD SUPERCLASS, INHERIT, DROP SUPERCLASS, DROP TABLE of a superclass) each give -1397. Each case shows that the schema is unchanged (`db_attribute.from_class_name`/`prec`, `db_direct_super_class`, `db_class`) and that `UPDATE … v = v + 1` succeeds.
- Cases 6–7: DROP COLUMN and RENAME COLUMN of a superclass column each give -1397. These are the extra clauses.
- Cases 8–9: the acceptance cases. After the large row is deleted, the same ADD SUPERCLASS and DROP TABLE are accepted: the minimum grows by 200 bytes and the 100-byte row fits.
- Case 10: `DROP TABLE` of the superclass together with the widened subclass is accepted.
- Answer review: exactly 7 `Error:` lines, all `Error:-1397`, each right after the DDL of Cases 1–7. There are no other errors, and every UPDATE affects 1 row.

## Not done, and why

- **No push, CI, PR body change, or reviewer reply**, as the brief requires. The Korean summary below is a draft only.
- **TC on a build without the engine change** (sql `AGENTS.md`, "Before the PR"): I did not rebuild `0b5698b5d8` for a testkit run. The behavior without the change is shown by the review's published replays (`addsuper.out`, `inherit_resolution.out`, `dropsuper_resolution.out`: accepted, then -1397 on UPDATE) and by [replay-pre-d1-probe.out](../evidence/replay-pre-d1-probe.out) for DROP/RENAME COLUMN. Cases 2–7 would print `Execute OK`-style results instead of `Error:-1397` there.
- **`run_cci` / `.answer_cci`**: the native testkit runs used the JDBC SQL runner. I did not run a CCI pass. The answer has no plan and no server message, so I expect no difference, but this is not verified.
- **Client/server mode, HA, and non-16K page sizes**: not run. The replays are SA (`csql -S`), and the testkit runs CS.
- **Concurrency** (the earlier SCH_S on subclasses): reasoned about only, not tested.
- The PR body, which names only ADD COLUMN, needs the updated scope. The TC PR body also needs the new file and the case list.

## Incident

I first ran `sql-attempt.sh` into `/home/vimkim/tk/28051h1`. That directory already existed from an earlier session and is cited by `tc-review-4582/fix-report.md`; I misread the `ls` result. The script's `cp -a` then created nested copies (`cubrid/debug_gcc`, `CTP/CTP`, `group/cbrd_28051/cbrd_28051`) and moved `cubrid/databases` into `cubrid/databases.copied/`. I removed exactly those three nested copies, whose mtimes matched their sources, and moved `databases.copied/databases` back to `cubrid/databases`. The attempt's verdict files (`run.log`, `verify.txt`, `exit.status`, `expected-cases.txt`, `CTP/sql/result`) were never touched; they keep their Dec 2 23:12 timestamps. All later attempts use the new prefix `/home/vimkim/tk/28051-d1-*`.

## Korean summary (draft for the PR body update and the reviewer reply)

> ADD COLUMN에만 있던 STORAGE FORCE_INLINE 행 검사를, 행을 다시 쓰지 않고 클래스의 고정 길이 부분을 키우는 다른 DDL에도 적용했습니다: `ALTER … ADD SUPERCLASS`, `INHERIT x OF y`, `DROP SUPERCLASS`, 상위 클래스의 `DROP COLUMN`/`RENAME COLUMN`(하위 클래스가 더 넓은 칼럼으로 다시 해석되는 경우), 상위 클래스의 `DROP TABLE`.
> DDL 전에 대상 클래스와 그 아래 모든 클래스의 최소 레코드 크기(`sm_min_record_size`)를 저장하고, 새 표현이 설치된 뒤 크기가 커진 클래스만 check-only 스캔합니다. 커지지 않은 클래스는 스캔하지 않습니다.
> 들어가지 않는 행이 있으면 ADD COLUMN과 같은 -1397로 거부하고, ALTER는 새 savepoint로, DROP TABLE은 기존 DROP savepoint로 되돌려 스키마와 행이 그대로 남고 그 행의 UPDATE도 계속 됩니다(새 에러 코드 없음).
> 같은 DROP 문에서 넓어지는 하위 클래스도 함께 지우는 경우는 검사하지 않습니다. TC `cbrd_28051_force_inline_inheritance.sql`이 거부 7개(ADD COLUMN 대조 포함)와 허용 3개 케이스를 확인합니다.

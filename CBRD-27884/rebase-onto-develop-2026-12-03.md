# CBRD-27884 — rebase of PR #8369 onto origin/develop (2026-12-03)

Local only. Nothing was pushed, and no GitHub or TC state was changed.

## Result

- Worktree `/home/vimkim/gh/cb/CBRD-27884`, branch `CBRD-27884`
- `e7f6aab918` [CBRD-27884] Share one LOB copy helper in heap attribute writers
  (cherry-pick -x of `02d915e3d930cc842a00ace2cd693720d6316429`)
- Parent: origin/develop `860ee29c7e` (CBRD-28325, #8772)
- `git diff --stat origin/develop..HEAD`: `src/storage/heap_file.c | 139 +++---- (64+, 75-)`. Only this file changed.

## Conflict and resolution

There was one conflict, at the insertion point. Develop now has `heap_oos_find_vfid` and
`heap_oos_find_vfid_nowait` (squashed OOS) where the original commit inserted the helper.
Resolution: keep both, with the OOS functions first and then `heap_attrvalue_copy_lob`, directly before
`heap_attrinfo_dbvalue_to_recdes`. The caller hunks applied cleanly.

Equivalence proof: the +/- lines of `git show 02d915e3d9` and `git diff origin/develop HEAD` are identical
(`diff` empty). So develop's two removed LOB-copy blocks are byte-identical to the blocks the original commit
removed, and the behavior of the helper and of both callers is unchanged from the reviewed commit.

## Verification

| Check | Result |
|---|---|
| Build, debug_gcc (UNIT_TEST_OOS=ON from user_default) | heap_file.c and all server/client libs compile with no warnings. The build fails only in 2 unit-test TUs (pre-existing, see below) |
| ctest (`just ctest`, 82 tests) | 75 passed. The 7 Not Run are the ctest cases of the 2 test executables that do not compile (test_oos_vacuum_server: 1 case, test_oos_real_vacuum_server: 6 cases) |
| LOB path coverage | test_oos_sql_deferred_write_* (CLOB insert/update) passed |
| cubrid-static-check origin/develop HEAD | 0 new cppcheck, clang-tidy, CPD, or lizard findings. CCN 29→26 and 15→12; new helper CCN 5 |
| GNU indent `-l120 -lc120` (CI codestyle flags) | 0-line diff on heap_file.c at both origin/develop and HEAD |

### Pre-existing develop break (not caused by this change)

`unit_tests/oos/test_oos_vacuum_server.cpp:1243` and `test_oos_real_vacuum_server.cpp:1048,1096,1431` call
`heap_alloc_new_pages` with 5 arguments. Since CBRD-27761 (#8251, f4c1a82107), `heap_file.h:878` declares 6
(`cubstorage::bestspace *`). The test files and the header are unchanged from origin/develop, so a
UNIT_TEST_OOS build of develop fails the same way. File this as its own ticket.

### Environment steps performed (local, reversible)

- `just configure-build-and-install` stopped at the 2 TUs, so install was skipped. Ran `ninja -k 0` in
  `build_preset_debug_gcc` to build the rest, then `just install` into
  `~/.cub/install/CBRD-27884/debug_gcc`.
- `cub-workenv init --no-db` for the worktree. Then `just configure` again, because the OOS ctest commands capture
  `$ENV{CUBRID_DATABASES}` at configure time (the first ctest run failed `oos_setup_db` with an empty value).

## Remote state (read-only check)

- PR #8369: OPEN, draft, CONFLICTING, 35 commits, head `vimkim:CBRD-27881-oos-lob-copy` = `02d915e3d9`,
  no reviews, no review requests, 3 comments.
- `vk:CBRD-27884` does not exist.

Logs: `logs-2026-12-03/` (build.log, build-k0-2.log, install.log, workenv-init.log, ctest3.log, static-check.log).

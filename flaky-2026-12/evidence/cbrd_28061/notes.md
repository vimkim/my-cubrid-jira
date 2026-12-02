# cbrd_28061 evidence notes

Source of failure text: retained JUnit XML in the CI result store
(`http://192.168.1.48:30080/runs/<run>/shell/shard/<shard>/test-results/linux_shell_64bit_optdebug.xml`).
Extraction scripts ran over every non-PASS occurrence (exit 0):
`failure-noks.txt` (NOK lines per run), `core-stacks.txt` (core summary + frames per ERROR run),
`outcomes-by-tc-blob.txt` (outcome count per TC file blob, blob resolved in a cubrid-testcases-private-ex clone).

## Two signatures, split by TC version

1. `NOK setup: h1 holds 11520 rows in 237 pages, expected 11520 rows in more than 11520 pages`
   - 36 FAIL, all on TC blob 23f37e87bd (TC as added by 913bb726d, #4996, 2026-11-23).
   - Fixed in the TC by f726b044d "[CBRD-28061] Keep each row of cbrd_28061 in one heap page with
     STORAGE FORCE_INLINE (#5102)" (2026-11-24 17:34 KST). Rows moved out of row (OOS) before.
   - Failures after 11-24 come from PR runs whose TC branch had not merged #5102 (e.g. PR 8664 tc ed7e489830,
     `git merge-base --is-ancestor f726b044d ed7e489830` -> no). Not flaky.
2. cub_server core in a vacuum worker, right after the TC runs
   `csql -u dba -c "set system parameters 'fault_injection_ids=0'"`:
   - 7 ERROR on the fixed TC blob bb1da1f56c (625 PASS / 7 ERROR / 1 FAIL on that blob, 2026-11-24..12-02).
   - Runs: 45366562970 (PR 8585), 45578594759 (PR 8693), 45584197538 (PR 8702), 45644785939 (no PR),
     45962292282 (PR 8800), 46839998635 (PR 8815), 46852567204 (PR 8885).
   - Every stack: sysprm_find_fi_code_in_integer_list <- fi_test(FI_TEST_LOG_MANAGER_RANDOM_EXIT_AT_END_SYSTEMOP, code 500001)
     <- log_sysop_end_random_exit <- log_sysop_end_{final,begin} <- log_sysop_commit[_internal] <- ... <- heap_remove_page_on_vacuum
     <- vacuum_heap_page <- vacuum_heap <- vacuum_process_log_block.
   - develop 09a34bf50c `src/base/system_parameter.c:11398` is `if (integer_list[i] == fi_code)` in the loop over
     `prm_get_integer_list_value (prm_id)`. The PRM_INTEGER_LIST reset path (`system_parameter.c` ~10102-10110)
     does `free_and_init (int_list)` on the current list. Hypothesis only (not proven): the SET SYSTEM PARAMETERS
     call frees the list while a vacuum worker reads it.

The 2026-11-18 ERROR (run 44268708751, PR 8616, TC blob 75bf0a8467, assert in file_alloc) predates the TC merge
and is the original CBRD-28061 bug on the fix PR; excluded.
The single FAIL on the fixed blob (run 45384316698, PR 8128, "the insert into h2 did not reuse the first partial
table page") appears once; not counted in the core signature.

## Console excerpt (run 46852567204, shard 16, PR 8885)

```
+ write_ok 'scenario 1: the server is up after the rollback of the allocation, and h2 has no rows'
+ csql -u dba -c 'set system parameters '\''fault_injection_ids=0'\''' db28061
+ check_insert 'scenario 1: an insert into h2 after the rollback' h2
+ csql -u dba -c 'insert into h2 select '\''z'\'', '\''z'\'' from db_class a, db_class b, db_class c limit 11520' db28061
cbrd_28061-2 : NOK scenario 1: an insert into h2 after the rollback: h2 holds no rows after the insert, expected 11520: ... ERROR: Your transaction has been aborted by the system due to server failure or mode change.
cbrd_28061-3 : NOK scenario 2: the server is not running
SUMMARY     : [Core dumped in sysprm_find_fi_code_in_integer_list at src/base/system_parameter.c:11398]
```

## JIRA search (read-only, cubrid-jira jql, exit 0)

- `text ~ "log_sysop_end_random_exit"`: CBRD-22252, CBRD-21492, CBRD-21188, CBRD-20656 (all Closed 2016-2018, other stacks).
- `summary ~ "fault injection" AND created >= -365d`: CBRD-26844 (Closed, Not a bug: intended abort in fi_handler_random_exit; different frame).
- `text ~ "prm_get_integer_list_value"`: only old unrelated cores.
- CBRD-28061 itself: Resolved (the engine bug this TC covers; the core here is a different stack).

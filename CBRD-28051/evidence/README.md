# CBRD-28051 evidence (2026-11-30)

Engine: vimkim/cubrid `CBRD-28051` (4feafd56f6 engine change, 42671ec188 gtest update), debug_gcc.

| Check | Result | File |
|---|---|---|
| Debug configure/build/install | exit 0 (after fixing flat->attributes bug) | build-debug*.log |
| Manual SA run of both new TCs | all expected -1425 / -1397 | (scratch) reproduced by testkit-28051a3 |
| CS mode CREATE over limit | -1425; boundary table insert OK | cs-mode.out |
| Legacy over-limit table (made by a temporary bypass build) | ADD INDEX / RENAME / DROP COLUMN OK; growing DDL -1425 | legacy-oversized-table.out |
| ctest (74 tests) | 100% pass, exit 0 | ctest-debug-final.log |
| ctest before gtest update | 2 failed (bigone, storage: oversized BIT tables now rejected at CREATE) | ctest-debug.log (overwritten by rerun; see ctest-bigone-storage.log for fixed run) |
| Native testkit SQL: new TCs placeholder answers | a1 setup error (ip not in PATH); a2 NOK as expected (answer generation) | testkit-28051a1.txt, testkit-28051a2.txt |
| Native testkit SQL: new TCs with answers | 2/2 success | testkit-28051a3.txt |
| Native testkit SQL: 1003 old answer / new answer | 1 fail (expected) / 1 success | testkit-28051b1.txt, testkit-28051b2.txt |
| gha-ci `/run all` | run 46401960174, cubrid-ci-watch #151 | ci-trigger-time.txt, ci-watch-register.txt |

## Review minor fixes (pr-flow minor_and_greptile attempt 1, engine 37dd43c4cc, TC c90b50552)

| Check | File | Result |
|---|---|---|
| configure-build-and-install (debug_gcc) | build-minor-fix.log | exit 0 |
| ctest | ctest-minor-fix.log | 74/74, exit 0; `LoaderRejectsEveryBigoneUserRecord` now selected and OK |
| cubrid-static-check 42671ec188..37dd43c4cc | static-check-minor-fix.txt | 0 new findings, exit 0 |
| SA replay F-C1 (self ref) / F-C2 (DROP superclass) | replay-minor-fix.out | both -1425, schema unchanged |
| SA replay diamond ADD COLUMN | replay-diamond.out | -1397 for g BIT(1600), h INT OK |
| native testkit cbrd_28051 (3 cases) | testkit-28051c2.txt | 3/3 success |

## Develop sync (engine 7bcd434255, public TC ebe2fa565, private TC 02fbbe0d3)

pr-flow held `/run all`: private `tc/pr-8844` lacked develop's CBRD-28062 answers (pair with engine #8632). Engine branch: non-force merge of `origin/develop`. Develop took -1425 (`ER_VACUUM_OOS_RECLAIM_DEFERRED`), so the new code is -1426, `ER_LAST_ERROR` -1427.

| Check | File | Result |
|---|---|---|
| configure-build-and-install | build-develop-merge.log | exit 0 |
| ctest | ctest-develop-merge.log | 78/78, exit 0 |
| native testkit cbrd_28051 (3) | testkit-28051d1.txt | 3/3 |
| native testkit 1003 | testkit-28051d2.txt | 1/1 |
| cubrid-pr-tc-base-check --pr 8844 | (console) | PASS / PASS |

## pr-flow attempt 3 (engine fe04a2e1a4)

| Check | File | Result |
|---|---|---|
| build-and-install | build-attempt3.log | exit 0 |
| ctest | ctest-attempt3.log | 78/78 |
| static check 7bcd434255..fe04a2e1a4 | static-check-attempt3.txt | 0 new |
| repeated rejected DROP (SA) | replay-drop-repeat.out | -1426 x3, schema intact |

## Option A: cbrd_20145_1 histogram (private TC 638f4b550)

| Check | File | Result |
|---|---|---|
| configure-build-and-install at fe04a2e1a4 | build-fe04a2e1a4.log | exit 0 |
| shell preflight | preflight-28051f1-shell.txt | pass |
| native testkit shell cbrd_20145_1 | testkit-28051f1-shell.txt | 1/1 |

/run rerun 46458978180 not posted: engine PR CONFLICTING with develop (develop took -1426/-1427, ER_LAST_ERROR -1428), TC baseline stale in both repos, private develop changed cbrd_20145_1 lock/test1 answers.

## Second develop sync (engine 0b5698b5d8, public TC 4fbb39bb6, private TC 6167d3f4c)

Develop took -1426/-1427; new code -1428, ER_LAST_ERROR -1429.

| Check | File | Result |
|---|---|---|
| configure-build-and-install | build-develop-merge2.log | exit 1: develop unit tests test_oos_vacuum_server/test_oos_real_vacuum_server do not compile (heap_alloc_new_pages signature, CBRD-27761), same on origin/develop |
| build-and-install with local-only NULL patch | build-develop-merge2b.log, local-only-develop-unit-test-fix.patch | exit 0 (patch reverted, not pushed) |
| ctest | ctest-develop-merge2.log | 82/82 |
| SQL cbrd_28051 | testkit-28051g2.txt | 3/3 |
| SQL 1003 | testkit-28051g3.txt | 1/1 |
| SQL cbrd_26659_oos_bigone (adapted) | testkit-28051g4.txt | 1/1 |
| shell cbrd_20145_1 | testkit-28051g5.txt | 1/1 |
| TC baseline | console | PASS/PASS |

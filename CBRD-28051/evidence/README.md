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

# cbrd_27428 timeline (feature/package; all failing PRs target feature/package)

| when (KST) | repo | commit | change |
|---|---|---|---|
| 2026-11-24 12:56 | engine feature/package | c159c8f383 (#8682, CBRD-26487) | Unload/load PL/CSQL packages; saves package source as `CREATE OR REPLACE PACKAGE <name> AS` |
| 2026-11-24 18:40 | engine feature/package | 9afde021c8 (#8640, CBRD-27428) | db_package / db_package_code views. PR head b7634c5440 does NOT contain c159c8f383 |
| 2026-11-24 18:40 | TC cubrid-testcases | 44c0637e1 (#4338) | cbrd_27428 TC; answer expects source as written: `create package pkg_full as ... end comment '...'` |
| 2026-11-25..26 | CI | runs 45599229348 (#8648), 45599541635 (#8747), 45780303288 (#8767) | FAIL: actual `CREATE OR REPLACE PACKAGE pkg_full AS` vs answer `create package pkg_full as` (3 queries, Case 5/6/15) |
| 2026-12-01 13:29 | TC cubrid-testcases | 93b0182c3 (#4386, CBRD-27527) | answer revised to `CREATE OR REPLACE PACKAGE [pkg_full] AS` |
| 2026-12-01 13:30 | engine feature/package | 7a4c44ce82 (#8685, CBRD-27527) | saved source quoted, printed again from parse tree |
| 2026-12-01..02 | CI | 5 runs on #8648, #8767 | PASS (all have 7a4c44ce82 + 93b0182c3) |

All 3 failing engines branch from feature/package at 1603ed44af (contains c159c8f383 and 9afde021c8, lacks 7a4c44ce82);
none of the 3 PR diffs touch the saved-source format (see ancestry.tsv).
Probable cause: #8640's answer was generated on a PR head without #8682; once both were on feature/package the
answer no longer matched. The CBRD-27527 TC revision (#4386) realigned the answer.

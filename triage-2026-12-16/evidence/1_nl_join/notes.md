# 1_nl_join triage notes (2026-12-16)

Cause chain
- TC 7d3d3fea2 (CUBRID/cubrid-testcases #3208, CBRD-26006 part 2) added 1_nl_join on 2026-12-14 01:10Z; answer expects `temp(group by)` over an idx-join with outer sscan.
- Engine 3ba0ee2234 "[CBRD-27187] Let a GROUP BY over a join skip its sort without a LIMIT (#7799)" merged to develop 2026-12-14 10:43Z. With it, two GROUP BY queries pick outer iscan + `/* ---> skip GROUP BY */`; result rows unchanged, only the plan differs.
- TC fix 08c851316 "[CBRD-27187] Revise testcase for NL join plans over float NUMERIC keys (#5081)" merged to TC develop 2026-12-15 06:13Z; answer blob 098d4820 -> fb79abf5.

Run matrix (run-matrix.txt; 154 observations since 2026-12-14T15Z)
- FAIL 43: every one has engine containing 3ba0ee2234 AND TC sha lacking 08c851316 (old answer blob). 1 more FAIL (run 49474332930, PR 9227) lacks engine/TC sha metadata.
- PASS on engines lacking 3ba0ee2234 with old answer: 30 (+2 TC sha not local).
- PASS on engines containing 3ba0ee2234 with fixed answer: 39 TCFIX + 3 PR TC branches that cherry-picked the fixed answer blob fb79abf5 (PR 9234 19b2875314, PR 9100 815904e98f, PR 9230 64da0641b9).
- No observation of engine without 3ba0ee2234 + fixed answer (that combination would be expected to fail).
- Develop run 49322144433 (engine 3ba0ee2234 = the CBRD-27187 merge itself, TC a25c46d80c) FAILs; the other develop workflow_dispatch runs that day are at earlier engine shas (no 3ba0ee2234) and PASS.
- Last failure: run 49533337599 (PR 8921, engine f323e9de27, TC branch f0cccb94d5 lacking 08c851316), 2026-12-15T15:07Z. All ~50 later observations PASS, including PR 8921 rerun 49588503078.

Co-failures in shard 09: 1_nl_join usually fails alone (e.g. runs 49322144433, 49430176254, 49289198890). Sporadic co-failers: cbrd_28841 (7), cbrd_28076 (4), cbrd_26707 (4), others <=2 -- different TCs/causes, not a shard crash.

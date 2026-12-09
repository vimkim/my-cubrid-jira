# sql/03 (and 00) failures after the latest collateral notes: first crasher and fix ancestry

TCs: _014_repeat (note 77, 2026-12-04T07:45:41Z), cbrd_28452 (note 137, 2026-12-08T05:31:24Z), cbrd_28455 (note 139, 2026-12-08T05:31:25Z).

Sources
- hist-fail-since-1204-<tc>.json, hist-fail-after-note-<tc>.json: `cubrid-tcc history <path> --suite sql --outcome FAIL --since ... --json` (the --since filter uses run creation time, so runs created before but completed after a note, 47991853496 and 47992994601, only show with --since 2026-12-04)
- dl/<run>-s<shard>/: build.read, failed.list, summary_info, ctp_log.tgz (+ ctp/ extracted) from the retained CI store
- scan-<run>-s<shard>.txt: result-file mtimes in execution order (UTC) with core lines from .err files (scan.py)
- victim-errors.txt: result vs answer diff of each victim TC, counts of Error codes (victim.py)
- fix-ancestry.txt: `git merge-base --is-ancestor <fix> <engine>` in ~/gh/cb/develop (ancestry.sh); pr-heads-now.txt; pr-timeline.txt

All PRs target develop. "lacks" = engine head is not a descendant of the fix commit. Fix commits (develop, KST):
- CBRD-28447 e10902423e 2026-12-08 13:54 (#8859): parallel scan worker finalize -> qfile_end_scan_fix -> qmgr_get_page_type assert
- CBRD-28451 d4b9862fef 2026-12-07 20:42 (#8862): domain_unresolved_error assert in scan_switch_index_partition
- CBRD-28566 54baa5928d 2026-12-08 14:00 (#8893): qfile_tuple_put_value size check
- CBRD-28569 ce34603339 2026-12-08 18:35 (#9027): qexec_init_next_partition assert
- CBRD-28561 306e9ea6f7 2026-12-08 14:48 (#8888): heap_attrvalue_locate
- CBRD-28629 e228a2a9d0 2026-12-08 13:39 (#8938): stx_map_stream_to_xasl

| run | done (UTC) | PR | engine | merge-base with develop (KST) | cores before the victim TCs (UTC order) | missing fix | victims failing (assigned) |
|---|---|---|---|---|---|---|---|
| 47991853496 (shard 00, rerun reusing build of 47734059962) | 12-08 05:23 | #8935 | 8b9676fbd5 | 03d0e4e6f7 12-07 09:22 | 05:21:13 cbrd_28447 core (qmgr_get_page_type); 05:21:26 victims; later cbrd_28566, cbrd_28629 cores | e10902423e (28447) | cbrd_28452 cbrd_28455 |
| 47992994601 (shard 03) | 12-08 06:15 | #9022 | 29d63e46de | 87306c1252 12-07 16:00 | 06:14:21 cbrd_28451 core (domain_unresolved_error); 06:14:42 victims | d4b9862fef (28451) | cbrd_28452 cbrd_28455 |
| 48041281860 (shard 03) | 12-08 18:05 | #9048 | aeb4b56551 | 87306c1252 12-07 16:00 | 18:03:37 cbrd_28447, 18:03:55 cbrd_28451 cores; 18:04:00 cbrd_28452/28455; 18:04:13 cbrd_28566, 18:04:21 cbrd_28569 cores; 18:04:28 _014_repeat | e10902423e, d4b9862fef, 54baa5928d, ce34603339 | _014_repeat cbrd_28452 cbrd_28455 |
| 48048229527 (shard 03) | 12-08 18:27 | #9040 | ea5ffbdf0b | e228a2a9d0 12-08 13:39 | 18:25:22 cbrd_28447 core; 18:25:35 victims; later cbrd_28561 core | e10902423e (28447); engine has d4b9862fef | cbrd_28452 cbrd_28455 |

Earlier failures (before the 12-08 note), already analyzed in triage-2026-12-08/evidence/sql_cluster and triage-2026-12-04/evidence/sql03, unchanged: 47969146800 (PR #9022, 9b6de9969c, cbrd_28451 core, lacks d4b9862fef), 47601115546 and 47465847937 (PR #8878, eebc7244fa, cbrd_28237/28426 cores, lack 4f8ad702f2/81da1ce21e), 47248861591 (PR #8052, cbrd_28426 core, lacks 81da1ce21e).

Own-answer check: in every run above, the result of cbrd_28452/cbrd_28455/_014_repeat differs from the answer only by connection errors (-581 on the first CREATE/INSERT, then -493/-494/-995 because the tables do not exist, plus -64 in _014_repeat from the same missing tables). Run 48048229527 cbrd_28455 shows a 2.0 row in t_merge because the server came back mid-test: t_out failed to create (-493), so MERGE failed and t_merge kept 1,2,3. No wrong rows on an engine that served the statements.

Cure evidence: PR #8935 was rebased (head 81aba338cd has e10902423e, d4b9862fef, 54baa5928d, e228a2a9d0); run 47995454473 (shard 03, 12-08 07:27 UTC, same TC commit 88641e52cd as the failing 47991853496) PASSED cbrd_28452, cbrd_28455 and _014_repeat. PR #9022 and PR #9048 heads are now rebased onto develop 434fa9f381 and contain all six fixes (pr-heads-now.txt). PR #9040 head ea5ffbdf0b is still unrebased and lacks e10902423e, 306e9ea6f7, 54baa5928d, ce34603339.

Why the TC set grew under the same engine: tc/pr-<N> follows the testcases develop. The TC cbrd_28447 reached testcases develop on 2026-12-08 around 05:00 UTC together with its engine fix (develop 04:54 UTC). A rerun (or new run) of a PR whose engine predates the fix then runs the new TC and crashes. Engine 8b9676fbd5 PASSed on 12-07 with TC commit bd80eb0f (no cbrd_28447) and FAILed on 12-08 with TC commit 88641e52 (not a same-commit pair; not strict flaky).

Same-SHA PASS/FAIL groups in the 14d stats (flaky_groups): eebc7244fa (PR #8878, shard 00 PASS vs shard 03 FAIL, same TC commit 7bdaf864: crasher cbrd_28237 sits in the other shard layout, covered by the 12-08 sweep) and fff09de167 (PR #8900, 12-04 sweep rerun-47086909488.txt). See same-sha-groups.txt.

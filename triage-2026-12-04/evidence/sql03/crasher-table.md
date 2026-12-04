# sql/03 failing runs since 2026-11-20 for the 11 t-sql03 TCs: first crasher and fix ancestry

Sources: evidence/sql03/shard-<run>.txt (result-file mtimes + .err core lines from ctp_log.tgz), evidence/sql03/fix-ancestry.txt (`git merge-base --is-ancestor`), evidence/sql03/failing-runs-map.txt (cubrid-tcc history --outcome FAIL).
All PRs below target `develop`. "lacks" = the engine head is not a descendant of the crasher's develop fix commit.

| run | done (UTC) | PR | engine | engine/develop merge-base | first crasher (core) | crasher fix | engine has fix? | assigned TCs failing |
|---|---|---|---|---|---|---|---|---|
| 45343088601 | 11-24 08:00 | #8688 feature/default_expr | 7b59dcb0e5 | 11-24 | none (PR's own DEFAULT-expression change; ~20 NOK) | - | - | _016 |
| 45541869091 | 11-25 04:54 | #8688 | b4c3d84ba8 | 11-24 | none (same PR change) | - | - | _016 |
| 45580684694 | 11-25 12:44 | #8743 | 5fc0f13199 | 11-25 17:12 KST | cbrd_28321 (qdata_check_output_column) | e23905d89a #8701 | lacks | _014 _015 _016 |
| 45583367470 | 11-25 13:33 | #8746 | 9cf692a080 | 11-25 16:34 KST | cbrd_28137 (btree_select_visible_object_for_range_scan) | a5819390d3 #8668 | lacks | _014 _015 |
| 45603558494 | 11-25 17:07 | #8736 | fb05460a1f | 11-25 20:07 KST | cbrd_28255 (er_dump_call_stack_internal) | ca39c2c6a4 #8711 | lacks | _014 _015 _016 |
| 45748441331 | 11-26 03:37 | #8746 | debc9b9061 | 11-25 16:34 KST | cbrd_28137 + cbrd_28138 | a5819390d3 | lacks | _014 |
| 45751475179 | 11-26 04:21 | #8743 (rerun, shard 00) | 5fc0f13199 | 11-25 17:12 KST | cbrd_28321 | e23905d89a | lacks | _014 _015 |
| 45771146940 | 11-26 09:02 | #8723 | ac15960204 | 11-26 14:22 KST | cbrd_28298 (db_to_number) | 7ac243883e #8709 | lacks | _014 _015 _016 |
| 45808408439 | 11-26 14:48 | #8770 | e02f4e9fa1 | 11-26 14:22 KST | cbrd_28298 | 7ac243883e | lacks | _014 _015 _016 |
| 45938510576 | 11-27 05:39 | #8749 | d03cff27d1 | 11-25 17:23 KST | cbrd_28137 | a5819390d3 | lacks | _014 _015 _016 |
| 46844322978 | 12-02 09:06 | #8885 | 7c8c3b966a | 12-01 14:19 KST | cbrd_28040 (qdata_check_output_column), then cbrd_28413 (expr_k_hostvar) | 11af1ecdd9 #8526 / 86811ab6d2 #8791 | lacks both | 28413 28426 28532 |
| 46847984677 | 12-02 10:13 | #8754 | 98a60c1964 | 12-01 02:00 KST | cbrd_28040, cbrd_28413, cbrd_28500 (qdata_copy_to_accumulator) | 11af1ecdd9 / 86811ab6d2 / 53e3c88a1e | lacks all | 28413 28426 28452 28532 |
| 46849796390 | 12-02 10:27 | #8688 | 21e8194c82 | 12-02 11:24 KST | none: own pre-fix answers (cbrd_28426 plan/result diff, cbrd_28532 FK accepted instead of -920) | 2c48c513d8 #8782 / 34eda32fe0 #8861 | lacks both | 28426 28532 |
| 46863051590 | 12-02 12:54 | #8493 | d9603f814c | 12-02 19:19 KST | none: cbrd_28455 own pre-fix answer (0 rows instead of 2) | 9a1f70b2ab #8803 | lacks | 28455 |
| 46879264308 | 12-02 14:50 | #8889 | d8ddca3888 | 12-01 15:27 KST | cbrd_28040, then cbrd_28413 | 11af1ecdd9 / 86811ab6d2 | lacks both | 28413 28426 28452 28532 |
| 47005944428 | 12-03 01:04 | #8886 | 16ee410b04 | 12-02 15:10 KST | cbrd_28500 | 53e3c88a1e #8872 | lacks | _014 _015 _016 28532 |
| 47011436532 | 12-03 01:43 | #8886 | fcb1228157 | 12-02 15:10 KST | cbrd_28500 | 53e3c88a1e | lacks | _014 _015 _016 28532 |
| 47034509086 | 12-03 05:43 | #8903 | 100f0d65cf | 12-02 22:29 KST | cbrd_28394 (qfile_slot_get_column_data, dbtype_function.i:2381) | 825613235c #8828 (12-03 09:29 KST) | **lacks** (has 28500 fix and every victim's fix) | _014 28413 28426 28452 28455 28532 28549 28551 28552 |
| 47040810609 | 12-03 08:39 | #8900 | fff09de167 | 12-03 08:18 KST | cbrd_28394 | 825613235c | **lacks** (has every victim's fix) | all 11 |
| 47248861591 | 12-04 03:02 | #8052 feature/CBRD-27508 (base develop) | efdeb6432d | 12-04 00:58 KST | cbrd_28426 Case 16 wrong rows, then Case 17 abort (eval_pred assert via eval_key_filter, query_evaluator.c:2242) | 81da1ce21e #8887 (12-04 02:57 KST); TC Cases 16-19 = testcases 35e2caffcc (#4641, 12-03 17:56Z), present in tc/pr-8052 60abc65b8b | **lacks** 81da1ce21e (has 2c48c513d8 and every victim's fix) | _014 _015 _016 28426 28452 28455 28532 28549 28551 28552 |

Same-SHA PASS/FAIL ("flaky group") for every TC: engine fff09de167 + TC 29fb3f6d01 (PR #8900): FAIL in 47040810609 shard 03, PASS in 47086909488 shard 00. 47086909488 is a rerun of 47040810609 (build.read run_id=47040810609) with a different shard layout; cbrd_28394 cored again there (deterministic crasher), but the TCs after it passed because the server was back before they ran. See rerun-47086909488.txt. For _016_insert the second group (5fc0f13199, PR #8743) is the same pattern with cbrd_28321 (45580684694 vs 45751475179).

No failing run has an engine that contains the crasher's develop fix. The 2026-12-03b side note on 47034509086 ("engine has the fix") was about the CBRD-28500 fix only; that run's crasher cbrd_28394 needs 825613235c, which the engine lacks.

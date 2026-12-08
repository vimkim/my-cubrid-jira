#!/usr/bin/env bash
set -euo pipefail

# 02_hash_join_mode (draft_subtask)
cubrid-tcr link sql/_36_guava/cbrd_27379/cases/02_hash_join_mode.sql --suite sql --issue <NEW_CBRD_02_hash_join_mode> --relation tracks
cubrid-tcr link sql/_36_guava/cbrd_27379/cases/02_hash_join_mode.sql --suite sql --issue CBRD-27379 --relation origin
# 02_rebuild_lib (draft_subtask)
cubrid-tcr link shell/_30_banana_qa/issue_5765_timezone_support/01_backup_restore/02_rebuild_lib/cases/02_rebuild_lib.sh --suite shell --issue <NEW_CBRD_02_rebuild_lib> --relation tracks
# bug_bts_12516 (resolved)
cubrid-tcr link shell/_06_issues/_13_2h/bug_bts_12516/cases/bug_bts_12516.sh --suite shell --issue CBRD-28520 --relation fixed_by
cubrid-tcr note shell/_06_issues/_13_2h/bug_bts_12516/cases/bug_bts_12516.sh --suite shell --body "Fixed by cubrid-testcases-private-ex#5513 (CBRD-28520, merged 2026-12-07T04:05:18Z, commit df23da82e7); all 14 failures in the 14d window ran pre-#5513 testcase_sha (including tc/pr-8894 d4d07ae067 and tc/pr-8891 7b83adf03f, both behind_by=1), and 20/20 develop runs plus 104/104 runs after 2026-12-07T06:10Z passed." --ref "https://github.com/CUBRID/cubrid-testcases-private-ex/pull/5513" --reason resolved
# cbrd_22509 (draft_subtask)
cubrid-tcr link shell/_06_issues/_18_2h/cbrd_22509/cases/cbrd_22509.sh --suite shell --issue <NEW_CBRD_cbrd_22509> --relation tracks
# cbrd_26659_oos_read_relations (existing)
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_read_relations.sql --suite sql --issue CBRD-28578 --relation tracks
# cbrd_26659_oos_record_boundaries (existing)
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_record_boundaries.sql --suite sql --issue CBRD-28578 --relation tracks
# cbrd_26659_oos_representation (existing)
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_representation.sql --suite sql --issue CBRD-28578 --relation tracks
# cbrd_26659_oos_schema (existing)
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_schema.sql --suite sql --issue CBRD-28578 --relation tracks
# cbrd_26659_oos_schema_materialize (existing)
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_schema_materialize.sql --suite sql --issue CBRD-28578 --relation tracks
# cbrd_26659_oos_schema_rewrites (existing)
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_schema_rewrites.sql --suite sql --issue CBRD-28578 --relation tracks
# cbrd_26659_oos_storage_policy (existing)
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_storage_policy.sql --suite sql --issue CBRD-28578 --relation tracks
# cbrd_26659_oos_string_compression (existing)
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_string_compression.sql --suite sql --issue CBRD-28578 --relation tracks
# cbrd_26659_oos_transactions (existing)
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_transactions.sql --suite sql --issue CBRD-28578 --relation tracks
# cbrd_26659_oos_triggers (existing)
cubrid-tcr link sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_triggers.sql --suite sql --issue CBRD-28578 --relation tracks
# cbrd_28239 (resolved)
cubrid-tcr link sql/_13_issues/_26_2h/cases/cbrd_28239.sql --suite sql --issue CBRD-28239 --relation fixed_by
cubrid-tcr note sql/_13_issues/_26_2h/cases/cbrd_28239.sql --suite sql --body "Answer updated in cubrid-testcases#4755 (0d5b10cb80, merged 2026-12-08T04:53:41Z) to match CBRD-28345 (PR #8863) hash join trace. Retained result from run 47988959058 (EID 279246) matches 0d5b10cb80 answer byte-for-byte, and PRs #8960/#8938/#8978 already passed with identical answer blob 647a387491. Failure at 2026-12-08T04:59:05Z (run 47988959058) ran on pre-#4755 tc/pr-8936 (06b1999543); remaining un-synced tc/pr-* branches may fail until re-synced." --ref "https://github.com/CUBRID/cubrid-testcases/pull/4755" --reason resolved
# cbrd_28242 (pr_caused)
cubrid-tcr note sql/_13_issues/_26_2h/cases/cbrd_28242.sql --suite sql --reason collateral --ref run:47601115546 --body "No new JIRA issue (CBRD-28582 sweep 2026-12-08): not flaky, stale-base/collateral in shard sql/03 and sql/00. Latest failures runs 47601115546 (shard 03) and 47500858425 (shard 00, PR #8878, engine eebc7244fa): cbrd_28237 aborted cub_server (lacks CBRD-28237 fix 4f8ad702f2 #8904); run 47269076442 (PR #8903, ca121b8a96): cbrd_28426/cbrd_28237 cores (lacks 81da1ce21e, 4f8ad702f2). Three Dec 3 runs (47030004317, 47034509086, 47035131162) lacked CBRD-28242 fix f2a8d64a5f. Action: rebase PR onto develop."
cubrid-tcr link sql/_13_issues/_26_2h/cases/cbrd_28242.sql --suite sql --issue CBRD-28242 --relation origin
# cbrd_28249 (pr_caused)
cubrid-tcr note sql/_13_issues/_26_2h/cases/cbrd_28249.sql --suite sql --reason collateral --ref run:47601115546 --body "No new JIRA issue (CBRD-28582 sweep 2026-12-08): not flaky, collateral in shard sql/03 and sql/00. Runs 47601115546/47500858425 (PR #8878, eebc7244fa) and 47269076442 (PR #8903, ca121b8a96) failed with -581/-493 after cbrd_28237/28426 cored cub_server (engines lack 4f8ad702f2/81da1ce21e). Run 45553102165 (PR #8660, 3da1e5d466) was an early pre-fix iteration lacking 2f1e842b09. Action: rebase PR onto develop."
cubrid-tcr link sql/_13_issues/_26_2h/cases/cbrd_28249.sql --suite sql --issue CBRD-28249 --relation origin
# cbrd_28255 (pr_caused)
cubrid-tcr note sql/_13_issues/_26_2h/cases/cbrd_28255.sql --suite sql --reason collateral --ref run:47601115546 --body "No new JIRA issue (CBRD-28582 sweep 2026-12-08): not flaky, collateral in shard sql/03 and sql/00. Recent runs 47601115546/47500858425 (PR #8878, eebc7244fa) and 47269076442 (PR #8903, ca121b8a96) failed with -581/-493 after cbrd_28237/28426 cored cub_server (engines lack 4f8ad702f2/81da1ce21e). Earlier runs were 45603558494 (own pre-ca39c2c6a4 crash) and 45737221159/45753049092 (cbrd_28137 collateral). Action: rebase PR onto develop."
cubrid-tcr link sql/_13_issues/_26_2h/cases/cbrd_28255.sql --suite sql --issue CBRD-28255 --relation origin
# cbrd_28283 (pr_caused)
cubrid-tcr note sql/_13_issues/_26_2h/cases/cbrd_28283.sql --suite sql --reason collateral --ref run:47601115546 --body "No new JIRA issue (CBRD-28582 sweep 2026-12-08): not flaky, stale-base/collateral in shard sql/03 and sql/00. Recent runs 47601115546/47500858425 (PR #8878) and 47269076442 (PR #8903) failed with -581/-493 after cbrd_28237/28426 cored cub_server (engines lack 4f8ad702f2/81da1ce21e). Nov 30 runs 46338192461/46377660111/46430814766 cored in cbrd_28283 itself because their engines lacked CBRD-28283 fix 8d8d353f99 (#8718). Action: rebase PR onto develop."
cubrid-tcr link sql/_13_issues/_26_2h/cases/cbrd_28283.sql --suite sql --issue CBRD-28283 --relation origin
# cbrd_28295 (pr_caused)
cubrid-tcr note sql/_13_issues/_26_2h/cases/cbrd_28295.sql --suite sql --reason collateral --ref run:47601115546 --body "No new JIRA issue (CBRD-28582 sweep 2026-12-08): not flaky, stale-base/collateral in shard sql/03 and sql/00. Recent runs 47601115546/47500858425 (PR #8878) and 47269076442 (PR #8903) failed with -581/-493 after cbrd_28237/28426 cored cub_server (engines lack 4f8ad702f2/81da1ce21e). Earlier failures were pre-19d1d8e1d9 (3 runs), earlier crasher collateral (8 runs), and PR #8688 own expression-print diff (46606287597). Action: rebase PR onto develop."
cubrid-tcr link sql/_13_issues/_26_2h/cases/cbrd_28295.sql --suite sql --issue CBRD-28295 --relation origin
# cbrd_28298 (pr_caused)
cubrid-tcr note sql/_13_issues/_26_2h/cases/cbrd_28298.sql --suite sql --reason collateral --ref run:47601115546 --body "No new JIRA issue (CBRD-28582 sweep 2026-12-08): not flaky, stale-base/collateral in shard sql/03 and sql/00. Recent runs 47601115546/47500858425 (PR #8878) and 47269076442 (PR #8903) failed with -581/-493 after cbrd_28237/28426 cored cub_server (engines lack 4f8ad702f2/81da1ce21e). Earlier failures lacked CBRD-28298 fix 7ac243883e (#8709) or followed cbrd_28283 core (46377660111). Action: rebase PR onto develop."
cubrid-tcr link sql/_13_issues/_26_2h/cases/cbrd_28298.sql --suite sql --issue CBRD-28298 --relation origin
# cbrd_28321 (pr_caused)
cubrid-tcr note sql/_13_issues/_26_2h/cases/cbrd_28321.sql --suite sql --reason collateral --ref run:47601115546 --body "No new JIRA issue (CBRD-28582 sweep 2026-12-08): not flaky, collateral in shard sql/03 and sql/00. Recent runs 47601115546/47500858425 (PR #8878) and 47269076442 (PR #8903) failed with -581/-493 after cbrd_28237/28426 cored cub_server (engines lack 4f8ad702f2/81da1ce21e). Earlier failures were 2 pre-e23905d89a PR #8742 runs and earlier crasher collateral (cbrd_28137/28255/28298/28283). Action: rebase PR onto develop."
cubrid-tcr link sql/_13_issues/_26_2h/cases/cbrd_28321.sql --suite sql --issue CBRD-28321 --relation origin
# cbrd_28325 (pr_caused)
cubrid-tcr note sql/_13_issues/_26_2h/cases/cbrd_28325.sql --suite sql --reason collateral --ref run:47601115546 --body "No new JIRA issue (CBRD-28582 sweep 2026-12-08): not flaky, stale-base/collateral in shard sql/03 and sql/00. Recent runs 47601115546/47500858425 (PR #8878) and 47269076442 (PR #8903) failed with -581/-493 after cbrd_28237/28426 cored cub_server (engines lack 4f8ad702f2/81da1ce21e). Dec 3 runs 47030004317/47034509086/47035131162 lacked CBRD-28325 fix 860ee29c7e (#8772) and/or hit cbrd_28394 core. Action: rebase PR onto develop."
cubrid-tcr link sql/_13_issues/_26_2h/cases/cbrd_28325.sql --suite sql --issue CBRD-28325 --relation origin
# cbrd_28365 (pr_caused)
cubrid-tcr note sql/_13_issues/_26_2h/cases/cbrd_28365.sql --suite sql --reason collateral --ref run:47601115546 --body "No new JIRA issue (CBRD-28582 sweep 2026-12-08): not flaky, collateral in shard sql/03 and sql/00. Runs 47601115546/47500858425 (PR #8878) and 47269076442 (PR #8903) failed with -581/-493 after cbrd_28237/28426 cored cub_server (engines lack 4f8ad702f2/81da1ce21e). Run 46915239972 tested develop commit 41a64fd187 before CBRD-28365 fix edc4a146f1 (#8790) against post-fix TC 38cd134f9f. Action: rebase PR onto develop."
cubrid-tcr link sql/_13_issues/_26_2h/cases/cbrd_28365.sql --suite sql --issue CBRD-28365 --relation origin
# cbrd_28371 (pr_caused)
cubrid-tcr note sql/_36_guava/cbrd_28371/cases/cbrd_28371.sql --suite sql --reason collateral --ref run:47601115546 --body "No new JIRA issue (CBRD-28582 sweep 2026-12-08): not flaky. Of 65 failing runs, 59 (Nov 27-30) were stale TC branches lacking c0c0ab9608 (cubrid-testcases#4535 adding bitmap heap scan to answer) and 1 (45954484090, PR #8251) lacked engine fix 446437aa63 (#8738). All 6 failures since 2026-11-30T17:58Z (46430814766, 46566825271, 47248861591, 47269076442, 47500858425, 47601115546) are -581/-493/-677 collateral after cbrd_28232/28206/28345_spill_exchange/28237 cored cub_server on stale PR bases. Action: rebase PR onto develop."
cubrid-tcr link sql/_36_guava/cbrd_28371/cases/cbrd_28371.sql --suite sql --issue CBRD-28371 --relation origin
# cbrd_28372 (pr_caused)
cubrid-tcr note sql/_13_issues/_26_2h/cases/cbrd_28372.sql --suite sql --reason collateral --ref run:47601115546 --body "No new JIRA issue (CBRD-28582 sweep 2026-12-08): not flaky, PR-caused/collateral in shard sql/03 and sql/00. Runs 47601115546/47500858425 (PR #8878, eebc7244fa) failed with -581/-493 after cbrd_28237 cored cub_server (lacks 4f8ad702f2 #8904). Earlier failures: 46847984677 (PR #8754 lacks 752406c1e6), 46849796390 (PR #8688 default_expr -495), 47026679628 (PR #8887 intermediate commit 04ed311a8d fixed before merge 81da1ce21e). Action: rebase PR onto develop."
cubrid-tcr link sql/_13_issues/_26_2h/cases/cbrd_28372.sql --suite sql --issue CBRD-28372 --relation origin
# cbrd_28390 (pr_caused)
cubrid-tcr note sql/_36_guava/cbrd_28390/cases/cbrd_28390.sql --suite sql --reason collateral --ref run:47601115546 --body "No new JIRA issue (CBRD-28582 sweep 2026-12-08): not flaky, collateral in shard sql/09 and sql/00. All 4 failures (47248861591 PR #8052, 47269076442 PR #8903, 47500858425 PR #8878, 47601115546 PR #8878) failed with -581/-493 after cbrd_28345_spill_exchange/cbrd_28237 cored cub_server (engines lack 19d436cc48/4f8ad702f2). Action: rebase PR onto develop."
cubrid-tcr link sql/_36_guava/cbrd_28390/cases/cbrd_28390.sql --suite sql --issue CBRD-27351 --relation origin
# cbrd_28403 (draft_subtask)
cubrid-tcr link shell/_06_issues/_26_2h/cbrd_28403/cases/cbrd_28403.sh --suite shell --issue <NEW_CBRD_cbrd_28403> --relation tracks
# cbrd_28452 (pr_caused)
cubrid-tcr note sql/_13_issues/_26_2h/cases/cbrd_28452.sql --suite sql --reason collateral --ref run:47969146800 --body "No new JIRA issue (CBRD-28582 sweep 2026-12-08): not flaky, collateral in shard sql/03. Returned after 2026-12-04 collateral note [83] because new stale-base PRs hit different crashers: run 47969146800 (PR #9022, 9b6de9969c) failed with -581/-493/-494 after cbrd_28451 cored cub_server in domain_unresolved_error (PR #9022 lacks CBRD-28451 fix d4b9862fef #8862); runs 47601115546/47465847937 (PR #8878, eebc7244fa) followed cbrd_28237/28426 cores (lacks 4f8ad702f2/81da1ce21e). Action: rebase PR onto develop."
cubrid-tcr link sql/_13_issues/_26_2h/cases/cbrd_28452.sql --suite sql --issue CBRD-28452 --relation origin
# cbrd_28454 (pr_caused)
cubrid-tcr note sql/_36_guava/cbrd_28454/cases/cbrd_28454.sql --suite sql --reason collateral --ref run:47601115546 --body "No new JIRA issue (CBRD-28582 sweep 2026-12-08): not flaky, stale-base/collateral in shard sql/09 and sql/00. Runs 46844322978/46847984677/46858138284/46879264308/47011436532 lacked CBRD-28454 fix c524092d8a (#8802). Runs 47248861591/47269076442/47500858425/47601115546 failed with -581/-493 collateral after cbrd_28345_spill_exchange/cbrd_28237 cored cub_server (engines lack 19d436cc48/4f8ad702f2). Action: rebase PR onto develop."
cubrid-tcr link sql/_36_guava/cbrd_28454/cases/cbrd_28454.sql --suite sql --issue CBRD-28454 --relation origin
# cbrd_28455 (pr_caused)
cubrid-tcr note sql/_13_issues/_26_2h/cases/cbrd_28455.sql --suite sql --reason collateral --ref run:47969146800 --body "No new JIRA issue (CBRD-28582 sweep 2026-12-08): not flaky, collateral in shard sql/03. Returned after 2026-12-04 collateral note [84] because new stale-base PRs hit different crashers: run 47969146800 (PR #9022, 9b6de9969c) failed with -581/-493/-995 after cbrd_28451 cored cub_server in domain_unresolved_error (PR #9022 lacks CBRD-28451 fix d4b9862fef #8862); run 47601115546 (PR #8878, eebc7244fa) followed cbrd_28237 core (lacks 4f8ad702f2 #8904). Action: rebase PR onto develop."
cubrid-tcr link sql/_13_issues/_26_2h/cases/cbrd_28455.sql --suite sql --issue CBRD-28455 --relation origin
# view03 (draft_subtask)
cubrid-tcr link shell/_37_elderberry/cbrd_23842_cdc/ddl/view/view03/cases/view03.sh --suite shell --issue <NEW_CBRD_view03> --relation tracks

# Recurring stale-base crasher blockers (prevent collateral victims from returning until stale PRs rebase):
cubrid-tcr blocker add CBRD-28237 --title 'cbrd_28237.sql qexec_execute_query core on stale bases lacking PR #8904' --fix-issue CBRD-28237 --pr engine#8904 --target-branch develop
cubrid-tcr blocker add CBRD-28345 --title 'cbrd_28345_spill_exchange.sql mspace_free/mspace_malloc core on stale bases lacking PR #8863' --fix-issue CBRD-28345 --pr engine#8863 --target-branch develop
cubrid-tcr blocker add CBRD-28451 --title 'cbrd_28451.sql domain_unresolved_error core on stale bases lacking PR #8862' --fix-issue CBRD-28451 --pr engine#8862 --target-branch develop

# cbrd_26659_oos_large_keys evidence

Same 3 failing runs as cbrd_26659_oos_insert_select (shard sql/09). Shared evidence is in
../cbrd_26659_oos_insert_select/ :
- evidence-files-3runs.txt  (failed.list, build.read, tc.read per run)
- summary_info-*.txt        (per-case ok/nok with timing; fail cascade starts at oos_fk_actions)
- ctp-log-excerpts-3runs.txt (fk_actions .err core stack + insert_select / large_keys answer-vs-result diffs)
- core-stack-47070152093.txt (pgbuf_fix_debug <- file_alloc <- oos_file_alloc_new <- oos_find_best_page <- oos_insert_many <- locator_insert_force)
- pr-files-oos-check.txt    (PR bases = develop; PRs touch no OOS/page-buffer code; engines contain fc874e82; CBRD-28578 fix PR #8903 not merged)
- jira-CBRD-28578.txt

Files here: diagnose.json, tcr-show.txt, tcc-explain-<run>.txt (per-run history for this TC).
large_keys diff: Error:-581 (ER_DB_NO_MODIFICATIONS) / -493 instead of 0 / rows, run 47088681090 and 47046909028 record 0 ms (server down).

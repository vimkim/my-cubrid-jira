Read /home/vimkim/gh/my-cubrid-jira-triage-2026-12-04/triage-2026-12-04/BRIEF.md and follow it. Your tab label: t-misc.

Assigned TCs (flaky queue):
- sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_insert_select.sql  (3 fails, shard sql/09, same 3 runs as the next one, 2 branches)
- sql/_36_guava/cbrd_26659/cases/cbrd_26659_oos_large_keys.sql     (3 fails, same runs)
- shell/_06_issues/_12_2h/bug_bts_8363/cases/bug_bts_8363.sh        (2 fails, shards 17 and 20, different runs)
- shell/_05_addition/bug_xdbms_sus1468/cases/bug_xdbms_sus1468.sh   (12 fails; had a reason=resolved TCR note on 2026-12-03 05:51Z claiming TC fix 89a8bd639 (#5331); it is back, so it failed after the note: check whether the new failures are on TC commits with or without that fix)

Key questions:
- OOS pair: which PRs/branches failed (OOS feature PRs? feature/* base -> other-branch; PR's own change -> pr_caused)? Did cub_server crash in sql/09 before them (collateral)? Use the cubrid-oos-context skill only if the verdict depends on OOS spec behavior.
- bug_bts_8363: true flaky or collateral? Two isolated failures may be noise; say so with evidence.
- bug_xdbms_sus1468: does the earlier resolved note still hold?

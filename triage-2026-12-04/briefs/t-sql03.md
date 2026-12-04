Read /home/vimkim/gh/my-cubrid-jira-triage-2026-12-04/triage-2026-12-04/BRIEF.md and follow it. Your tab label: t-sql03.

Assigned TCs (11, all sql suite, all failed with runner_error in shard sql/03, heavily co-failing in the same runs):
- sql/_14_mysql_compatibility_2/_01_string_functions/cases/_014_repeat.sql
- sql/_14_mysql_compatibility_2/_01_string_functions/cases/_015_substring_index.sql
- sql/_14_mysql_compatibility_2/_01_string_functions/cases/_016_insert.sql
- sql/_13_issues/_26_2h/cases/cbrd_28532.sql
- sql/_13_issues/_26_2h/cases/cbrd_28426.sql
- sql/_13_issues/_26_2h/cases/cbrd_28413.sql
- sql/_13_issues/_26_2h/cases/cbrd_28452.sql
- sql/_13_issues/_26_2h/cases/cbrd_28455.sql
- sql/_13_issues/_26_2h/cases/cbrd_28549.sql
- sql/_13_issues/_26_2h/cases/cbrd_28551.sql
- sql/_13_issues/_26_2h/cases/cbrd_28552.sql

Key questions:
1. For each failing sql/03 run since 2026-11-20, which TC crashed cub_server first (core / stack / result-file order), and does that run's engine contain the crasher's develop fix? (2026-12-03b found cbrd_28500 crashing PR #8886 heads lacking fix 53e3c88a1e.)
2. Are any failures on engines that DO contain all relevant fixes (fresh develop base)? The 12-03b sweep saw run 47034509086 (PR #8903, engine 100f0d65cf, has the fix) where cbrd_28394 crashed. A crash on a fresh base is a real defect: draft one [TC][flaky] Sub-task (or reuse an existing CBRD issue) for the crasher only.
3. Failures still occur within the last 72h (cbrd_28532 last failed 2026-12-04 03:02Z, run 47248861591, PR tc/pr-8052). Check these latest runs specifically.
4. Are the _26_2h TCs (cbrd_28xxx) themselves crashers (TC merged before/independently of the engine fix: tc_ahead_of_engine/stale_base) or only collateral victims?
Use subagents if useful, but keep writes to your assigned files.

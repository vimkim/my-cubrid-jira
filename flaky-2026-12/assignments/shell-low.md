# Assignment: shell-low

Read ../BRIEF.md first. Your TCs (5):

- `shell` `shell/_06_issues/_26_2h/cbrd_28307/cases/cbrd_28307.sh` (fails=6, prs=2, flaky_groups=2)
- `shell` `shell/_40_guava/cbrd_26896/cbrd_26896_b/cases/cbrd_26896_b.sh` (fails=4, prs=2, flaky_groups=1)
- `shell` `shell/_06_issues/_26_2h/cbrd_27286/cases/cbrd_27286.sh` (fails=3, prs=2, flaky_groups=2)
- `shell` `shell/_06_issues/_18_2h/cbrd_21737/cases/cbrd_21737.sh` (fails=4, prs=1, flaky_groups=1)
- `shell` `shell/_39_fig_cake/cbrd_23768/cases/cbrd_23768.sh` (fails=2, prs=1, flaky_groups=1)

These have weak evidence (prs<=2). Main question: flaky or caused by the failing PR? cbrd_21737 failed only on PR 8632 (CBRD-28062-oos-param, author vimkim); cbrd_27286 also failed on 8632. Use pr_caused or hold when appropriate.

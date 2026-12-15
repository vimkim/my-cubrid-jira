# _008_round-1021 and _010_trunc-1021 (shared evidence)

TCs:
- sql/_04_operator_function/_05_arighmetic_op/_008_round/cases/1021.sql
- sql/_04_operator_function/_05_arighmetic_op/_010_trunc/cases/1021.sql

Both fail in exactly the same 44 runs (tcc history fail run sets identical).

## Symptom (failure-diffs.txt)
Query `round(test_numeric, test_numeric)` / `trunc(test_numeric, test_real)`, row 2:
answer `0E-10`, actual `0.0000000000`.

## Cause
- cubrid-testtools#820 (CTP, merged 2026-12-10T07:56Z, jar deploy commit 2306858dd4 08:01Z) changed
  JDBC NUMERIC output from exponent form (0E-10) to plain form.
- cubrid-testcases bfe6a0dcd (#4938, CUBRIDQA-1704, merged 2026-12-10 07:56Z) updated both 1021.answer
  files `0E-10` -> `0.0000000000` (git show bfe6a0dcd -- .../1021.answer).
- PR CI uses tc/pr-N TC branches as initialized; branches created before bfe6a0dcd keep the old answer
  and fail deterministically against the new CTP.

## Counts (ancestry-all.tsv, occurrences since 2026-12-10T08Z)
- FAIL on TC sha lacking bfe6a0dcd: 54 occurrences; FAIL on TC sha containing it: 1 (run 48583768219).
- PASS on TC sha containing bfe6a0dcd: 522.
- 48583768219 (PR #7566, head feature/package, created 2026-12-10T15:42Z): reverse diff
  (answer 0.0000000000, actual 0E-10). CI took CTP from cubrid-testtools branch feature/package, which
  merged develop (#820) only at 2026-12-11T04:05Z (bfd483de1d). Old CTP + new answer. Not an engine issue.
- Last 72h failures (PRs #9115, #8979, #9112, #8926, #9017, last run 49237950110 on 2026-12-14) all
  on stale TC branches; since 2026-12-14T12Z: 153 PASS on fixed TC shas, 0 FAIL.

## develop (develop-runs.txt)
Only develop-TC-branch failures are workflow_dispatch "dispatch all <sha>" backfill runs of older
develop engine commits (48580294841..48580386733 on 2026-12-10, 48814002546 on 2026-12-11) with TC shas
older than bfe6a0dcd (e.g. e2cc911dba, 765a89ca69, 54b1ec9cfb): 17 FAIL, all lacks_fix; 46 dispatch PASS
all with fix. No develop-HEAD regression.

## flaky_groups (flaky-groups.txt)
Same engine+TC sha PASS/FAIL pairs (PR #8835, #9099): PASS before the CTP deploy (2026-12-09/10 early),
FAIL after. Mixed outcome comes from the CTP version change (tcc records ctp_sha as unknown), not
intermittency.

## Prior sweeps
triage-2026-12-11 and triage-2026-12-14 classified the same CTP-answer cluster (130 / 143 sql TCs,
incl. _008_round 1017-1022 and _010_trunc 1018-1024) as pr_caused, `--reason collateral`.
Dup search (dup-search.json): CBRD-28828 covers medium _02_xtests only (different TCs, answers not updated);
no CBRD issue for these sql TCs.

Older: 2 FAIL on PR #7374 (2026-11-19/29, tc/pr-7374), outside the 14-day window.

# bug_xdbms_sus1468 evidence notes

`failure-noks.txt`: NOK line of every non-PASS run; all show
`bug_xdbms_sus1468-1 : NOK rows_1=10000 rows_2=2000 ...` (case 2 insert stops at exactly 2000 rows).
`outcomes-by-tc-blob.txt`: outcome counts per TC file blob.

- First FAIL 2026-11-30T19:37Z, right after TC commit d18fb37d5 "[CUBRIDQA-1136] Revise 20 shell testcases whose
  Java client could not find the table that csql created as PUBLIC (11.5) (#5256)" (2026-11-30 18:27 KST) -> blob 01fca3c1a0.
  Blob 01fca3c1a0: 100 PASS / 10 FAIL. Earlier blob 4ded2edf8a: 660 PASS / 0 FAIL.
- Fixed by 89a8bd639 "[CUBRIDQA-1136] Fix the unstable bug_xdbms_sus1468: prepare the insert of ss_int once (11.5)
  (#5331)" (2026-12-02 10:44 KST) -> blob a4497ff90c (= origin/develop): 58 PASS / 0 FAIL.
- Last FAIL 2026-12-01T18:04Z, before the fix. Every failing PR is unrelated to the TC (TC regression, not engine).
- CUBRIDQA-1136 "Fix the unstable test case" is Open (umbrella QA issue).

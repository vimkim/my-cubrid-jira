# cbrd_27650 evidence notes

`failure-noks.txt`: NOK lines of every non-PASS run (JUnit XML from the CI result store; exit 0).
`outcomes-by-tc-blob.txt`: outcome counts per TC file blob.

- All 44 FAIL are on TC blob 1eb5946852, the TC as added by 179664a30 (#4876, 2026-11-17).
  Two signatures: `S1: fault injection 700001 did not fire within 90 s` and
  `S5: other sessions on the worker of dq at the failure: d1, expected none`.
- TC revised by b8bb8829f "[CBRD-27650][CBRD-28288] Revise cbrd_27650: S5 waits for a settled placement and
  retries, S1 opens 10 sessions (#5182)" (2026-11-26 16:46 KST) -> blob e3e2d9ee4d (= origin/develop).
- Blob e3e2d9ee4d: 423 PASS / 0 non-PASS (2026-11-26T10:48Z .. 2026-12-02T17:54Z).
- The last FAIL (2026-11-30, run 46396889650, PR 8740) still ran the old blob (PR TC branch without #5182).
- CBRD-27650 and CBRD-28288 are both Resolved.

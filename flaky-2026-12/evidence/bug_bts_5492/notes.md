# bug_bts_5492 evidence notes

`failure-noks.txt`: NOK lines of every failing run.
`phase2-signature.txt`: per failing run, pid1, JDBC "Request timed out" CAS info, NPE (exit 0).
`outcomes-by-tc-blob.txt`: TC blob fa4bee9add unchanged in the window (last TC change 5d551074d, 2026-10-20,
CUBRIDQA-1136): 814 PASS / 10 FAIL.

TC phase 2 sets MIN_NUM_APPL_SERVER=1, MAX_NUM_APPL_SERVER=1, APPL_SERVER_MAX_SIZE=1, restarts the broker, records
the CAS pid (pid1), runs SessionTest.java, then waits up to 60 s for exactly one broker1_cub_cas process with a new pid.

All 10 failing runs share one pattern:
- the JDBC client gets `Request timed out[CAS INFO-localhost:13091,1,<pid>]` from a CAS whose pid differs from
  pid1 (the CAS was already restarted once during the run), 2 runs then also get `CAS INFO ...,0,0` and an NPE;
- result2.log stops early (missing `[L_ID] C1 - 4` lines);
- `bug_bts_5492-2 : NOK no single broker1 CAS within 60 s after the run, got pid2=[]`;
- `bug_bts_5492-3 : NOK` (result2 diff).

Related, not duplicate: CBRD-26528 "CAS 프로세스 재시작 판단 기준 변경" (Tested): broker now restarts a CAS on RSS+SWAP
instead of VSIZE, which is why the TC sets APPL_SERVER_MAX_SIZE=1.
JIRA search: `text ~ "bug_bts_5492"` in CBRD: no hit; in CUBRIDQA: CUBRIDQA-1700 (QAHome UI, unrelated).

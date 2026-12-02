# bug_bts_8907 evidence notes

`failure-noks.txt`: every failing run shows only `bug_bts_8907-2 : NOK` (the result check).
`prepare-fail-codes.txt`: `cci_prepare fail:` codes in the failure body of every failing run (exit 0).
`outcomes-by-tc-blob.txt`: TC blob 6163ca090a unchanged in the window: 816 PASS / 12 FAIL.

TC logic (cases/bug_bts_8907.sh, test.c): a CCI client prepares `insert into t1 values(1)` every 1 s.
The script stops the server after 10 s, waits 3 s, starts server and broker, waits 10 s, kills the client.
Check 2 passes when result.txt has a `cci_prepare fail: -677` (ER_BO_CONNECT_FAILED) line followed by a successful
prepare (`num1 >= 1`).

Failing runs: num1=0 every time. 10 of 11 runs show exactly 16 x `cci_prepare fail: -224`
(ER_OBJ_NO_CONNECT, "A database has not been restarted.") and no -677; one run (46616973773, PR 8803) shows 17 x
`-4` (ER_INTERRUPTED). In every run the client never prepares again in the 10 s after the restart.

Console excerpt (run 46616973773, shard 37):
```
+ cubrid server stop bug8907      ++ cubrid server stop: success
+ cubrid server start bug8907     ++ cubrid server start: success
+ num1=0
--------fail:-----
cci_prepare fail: -4
+ write_nok result.txt
bug_bts_8907-2 : NOK
```

Existing registry signature (tc-health): `bug_bts_8907-reconnect-window-224` "CCI reconnect window after server
restart sees only -224 (ER_OBJ_NO_CONNECT), no -677 then prepared". No JIRA link.
JIRA search: `text ~ "bug_bts_8907"` in CBRD and CUBRIDQA: no hit.

# cbrd_28271 post-note failure analysis (2026-12-03)
TCR note id 60 created 2026-12-02T19:45:13Z, reason=null.

## Outcome x TC commit contains 5cbe997e2 (TC PR #5343, merged 2026-12-02T07:50Z)
      2 ERROR HAS_5343
     43 FAIL NO_5343
     86 PASS HAS_5343
      1 PASS MISSING
     39 PASS NO_5343
(MISSING = 1 PASS whose TC sha ac8761d299 is not in the local clone)

## Failures completed after the note (completion times from cubrid-tcr show)
run          shard completed            engine      tc_sha      tc_has_5343  engine_has_4a16c60cee  event
46915266470  17    2026-12-02T21:08:06Z  9bbc50d325  b18abad1b9  NO_5343     has_4a16c60cee         workflow_dispatch 'dispatch all <engine>' on develop, created 2026-12-02T15:29Z
46915277062  17    2026-12-02T21:35:18Z  3c5e26f3f3  9fc2b3e9e8  NO_5343     has_4a16c60cee         workflow_dispatch 'dispatch all <engine>' on develop, created 2026-12-02T15:29Z
46915272743  29    2026-12-02T21:48:34Z  c524092d8a  b18abad1b9  NO_5343     has_4a16c60cee         workflow_dispatch 'dispatch all <engine>' on develop, created 2026-12-02T15:29Z
46915280923  29    2026-12-02T22:01:27Z  9874899928  9fc2b3e9e8  NO_5343     has_4a16c60cee         workflow_dispatch 'dispatch all <engine>' on develop, created 2026-12-02T15:29Z
46915295768  29    2026-12-02T22:14:29Z  86811ab6d2  e91e484557  NO_5343     has_4a16c60cee         workflow_dispatch 'dispatch all <engine>' on develop, created 2026-12-02T15:29Z
46915287030  29    2026-12-02T22:24:28Z  8146b890a1  9fc2b3e9e8  NO_5343     has_4a16c60cee         workflow_dispatch 'dispatch all <engine>' on develop, created 2026-12-02T15:29Z

All 6 are workflow_dispatch backfill runs (see post_note_runs.jsonl) for develop commits from 2026-12-02 04:50Z-07:42Z,
queued at 15:29Z (before the note) and finished 21:08Z-22:24Z (after it). Each pins the TC develop commit of its era
(9fc2b3e9e8 05:09Z, b18abad1b9 07:33Z, e91e484557 04:25Z), all before #5343 merged at 07:50Z.
Signature in every post-note FAIL: 'cbrd_28271-2 : NOK page : free '1152' (slots.log)' (excerpt_46915277062.txt, excerpt_46915280923.txt).
No new signature. No FAIL/ERROR on any TC commit containing 5cbe997e2 except the 2 stale-base ERRORs below.

## The 2 ERRORs (stale base, TC already has #5343)
98a60c1964 NO_4a16c60cee NO_f4c1a82107 not_on_develop 2026-12-02T17:32:41+09:00 [CBRD-28378] Publish OOS bestspace hints under the page latch, o
d8ddca3888 NO_4a16c60cee NO_f4c1a82107 not_on_develop 2026-12-02T19:31:07+09:00 [CBRD-28550] Size a grown fetch area for the object and its desc
Signature: cbrd_28271-3 NOK sa_crash, csql core 'Core dumped in serial_update_serial_object at src/query/serial.c:1760' (excerpt_46879264308.txt)

## PASS after fix
86 PASS observations on TC commits containing 5cbe997e2, across 77 distinct engine commits; latest PASS indexed 2026-12-03T06:04Z.

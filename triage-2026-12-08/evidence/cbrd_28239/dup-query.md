# [TC] cbrd_28239.sql: show trace HASHJOIN vs SCAN hash_probe + SUBQUERY HASH BUILD

`sql/_13_issues/_26_2h/cases/cbrd_28239.sql`

CBRD-28239 (PR #8911)에서 추가된 cbrd_28239.sql의 show trace 답지가 CBRD-28345 (PR #8863) 이후 HASHJOIN BUILD/PROBE 대신 SCAN (hash_probe: #?) + SUBQUERY (uncorrelated) HASH BUILD를 출력해 실패한다.

# Fix report: review 6152112705 on CUBRID/cubrid-testcases#4582

Branch `tc/pr-8844` in `/home/vimkim/gh/cubrid-testcases/tc-pr-8844`. Nothing was pushed; base before this work was 4fbb39bb6.

## Commits (split per sql/AGENTS.md, as the lead's correction asked)

- 0501ebe9e Revise testcase for cbrd_28051: label each case and list the cases in Coverage
- 503bebb03 Revise testcase for 1003: add a header block and case labels
- 696431a1a Revise testcase for cbrd_26659_oos_bigone: make Cases 1 and 2 say that their table does not exist

Each message says why (review 6152112705, the New TC section of writing-rules) and what changed, and ends with the Co-Authored-By line.

## Files and answer diffs (git diff --numstat 4fbb39bb6)

| File | .sql | .answer | Answer change |
|---|---|---|---|
| cbrd_28051_fixed_part_ddl | +40/-15 | +56/-0 | 14 label blocks only |
| cbrd_28051_force_inline_add_column | +29/-9 | +36/-0 | 9 label blocks only |
| cbrd_28051_self_ref_drop_super | +13/-3 | +16/-0 | 4 label blocks only |
| 1003 | +16/-3 | +8/-0 | 2 label blocks only |
| cbrd_26659_oos_bigone | +6/-6 | +2/-2 | text of the Case 1 and Case 2 labels only |

Check: I ran each file with its OLD answer, removed the evaluate-label blocks from the old answer and the new result,
and compared them. All five were identical (script: /mnt/nvme/data-5/tmp/claude-1000/-home-vimkim-gh-cubrid-testcases-tc-pr-8844/00ae4967-eb1a-46f5-a85f-f48e13748601/scratchpad/strip.py).
Every query result and error code is unchanged. No statement was added, removed, or reordered.

## Attempts (engine /home/vimkim/.cub/install/CBRD-28051/debug_gcc, 0b5698b)

Old-answer runs (failed as expected; only the label lines differ):
- /home/vimkim/tk/28051h1 (cbrd_28051 cases): fail=3
- /home/vimkim/tk/28051h2 (1003.sql): fail=1
- /home/vimkim/tk/28051h3 (cbrd_26659_oos_bigone.sql): fail=1

New-answer runs:
- /home/vimkim/tk/28051h4/verify.txt: total=3 success=3 fail=0 (cbrd_28051 directory)
- /home/vimkim/tk/28051h5/verify.txt: total=1 success=1 fail=0 (1003.sql)
- /home/vimkim/tk/28051h6/verify.txt: total=1 success=1 fail=0 (cbrd_26659_oos_bigone.sql)

## Comment placement

The remaining `--` comments state only premises: byte arithmetic, "a 16100-byte FORCE_INLINE value stays in the row",
"Cases 1 and 2 find no table", and "unlike Case 1, col1 is bit(100000)". All expected results are now in the labels'
`result =`. For cbrd_26659 the error code -1428 moved out of the comment above the CREATE into the Case 1 label.
I added byte-arithmetic premise comments to Case 2 and Case 4 of fixed_part_ddl (16237 bytes) and to t_c1 of Case 9.

## Rules not satisfied, and why

- `run_cci` check (writing-rules "Answer files"): not run. The helper runs only the JDBC `run`. The answer changes
  are label lines only, so a CCI difference is unlikely. The lead could run it before the merge.
- 1003.sql has no `drop ... if exists ddl_0001` before its first CREATE (Cleanup rule). Adding one adds an answer
  line, and the brief allows only label changes. Its end-of-file `drop ddl_0001` stays as it was.
- 1003.sql header names no issue key of its own: it is an old TC with no issue. The header mentions CBRD-28051 as
  the reason for Case 1.
- cbrd_26659 header Description still says that a too-large row is rejected with ER_HEAP_OOS_OVERPASS_MAXOBJ_SIZE
  "whether it holds an OOS value or not". The engine statement is still true, but only Case 4 (with an OOS value)
  still shows it. I left the Description as it was, because the brief said to keep the other cases unchanged.
- The commit split follows the lead's correction (sql/AGENTS.md), not the single message of the original brief.

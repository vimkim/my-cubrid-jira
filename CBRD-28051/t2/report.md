# CBRD-28051 review attempt 7: T-2 TC fixes and T-1 PR drafts

Nothing was pushed or posted. No PR, JIRA issue, engine worktree (`~/gh/cb/CBRD-28051`), or review worktree (`~/gh/cb/CBRD-28051-pr-8844`) was changed. The private TC worktree was only read.

## TC commits (public `tc/pr-8844`, local, ahead of `origin/tc/pr-8844` by 2)

| SHA | Subject |
|---|---|
| `0b3d15791` | `Revise testcase for cbrd_28051: add Cases 13 and 14 for ADD CLASS ATTRIBUTE with an attached INHERIT` |
| `bdb28ac3a` | `Revise testcase for cbrd_26659_oos_bigone: check the rejected CREATE of the BIT(140000) table as Case 1` |

Parent: `b35ae02a2`. Each commit touches one TC (`.sql` and `.answer`).

### `cbrd_28051_force_inline_inheritance.sql` (T-2 item 1 and item 2)

- **Line 39 comment fixed.** Old text: "Each table has … a row with a 100-byte value". New text: every table with a `content` column gets the 16100-byte row, and only `fi_s_sub`, `fi_r_c`, `fi_w_c` and `fi_k_c` also get the 100-byte row, which Cases 8, 9, 12 and 14 keep. The 16356-byte figure now names the row with the 16100-byte value, and says "or more", because Case 11 reaches 16360 (replay `fe1_recheck.out`).
- **Other comments checked against the answer.** Line 114 (Cases 8/9 reuse), line 137 (Case 11) and line 149 (Case 12) match the answer and need no change. The header Scenario now also names ADD CLASS ATTRIBUTE.
- **New Case 13**: `alter table fi_k_c add class attribute ca int inherit x of fi_k_b;` with the 16100-byte row. The answer shows `Error:-1397`. `db_attribute` lists only `x INSTANCE BIT 8 fi_k_a`, so no `ca` was added. The UPDATE prints `1` and the rows are `1 1 16100` and `2 0 100`.
- **New Case 14**: delete the large row, then run the same ALTER. It is accepted (`0`). `db_attribute` lists `ca CLASS INTEGER 10 null` and `x INSTANCE BIT 1600 fi_k_b`. The UPDATE of row 2 prints `1`, and the row is `2 1 100`.
- Coverage gains Cases 13 and 14. `fi_k_*` is dropped at the start and at the end.

**Answer diff** (`cbrd_28051_force_inline_inheritance.answer`, `git diff --numstat b35ae02a2`: **+50 -0**): one more `0` for the new `drop table if exists` at the top, the Case 13 and Case 14 blocks, and one more `0` for the new final `drop table`. No existing line changed.

### `cbrd_26659_oos_bigone.sql` (T-2 item 3; follows "Changing an existing TC")

- The `t_oos_big_over` CREATE moved out of the setup into a labelled **Case 1**: `result = -1428, no table`, followed by `select count(*) as over_tables from db_class where class_name = 't_oos_big_over';`.
- The old Cases 1 and 2 (INSERT into the missing table, `-493` three times each) are removed. The header says that the -1397 of a row whose fixed part fits but whose small inline variable value does not is checked by `cbrd_28051_fixed_part_ddl` Case 3.
- The old Cases 3-7 are now Cases 2-6. Only the number in each label changed; the statements are the same. The final DROP is `drop table t_oos_big_edge, t_oos_big_resid;`, because `t_oos_big_over` never exists. The `db_class` check of Case 6 still names all three tables.
- The header Description now states the CREATE-time -1428 and which cases print what. Coverage is renumbered. The comment that the checker flagged as "may state an expected result" (old line 29) is gone. The new comment above Case 1 states only the 17508 fixed bytes, a premise, and no outcome.

**Answer diff** (`git diff --numstat origin/develop`: **+8 -26**; against `b35ae02a2`: +9 -21):
- The setup prints three `0` lines, not four, because the CREATE moved into Case 1.
- Case 1 prints `Error:-1428` and `over_tables 0`.
- The develop blocks of the old Cases 1 and 2 are gone: `Error:-1397`, an empty select, and `row_count 0`. The branch blocks are gone too: six `Error:-493` lines.
- The labels of Cases 2-6 are renumbered. Their data lines (MD5, `has_oos`, and row counts) are byte-identical to before.

### Answers

The answers come from CTP runs (native testkit, `sql-attempt.sh`) on `/home/vimkim/.cub/install/CBRD-28051/debug_gcc`. `cubrid_rel` prints `11.5.0.3203-171a499`. As `fe1/report.md` records ("Build identity"), the binaries were built at 03:29 from the working tree whose `execute_schema.c` is byte-identical to `492c574637`, and the version string kept the HEAD at build time. The behavior matches the attempt-7 replays, which ran on `492c574637`: Case 13 gives -1397, like A7-5.
- `28051-t2-a1` (whole `cbrd_28051`): 1 NOK, the inheritance file against its old answer, as expected. The `.result` was copied with `cp` to the answer. The other 3 results are byte-identical to their answers.
- `28051-t2-a2` (whole `cbrd_26659`, 28 files): 1 NOK, bigone against its old answer, as expected. The `.result` was copied. The other 27 results are byte-identical.
- No answer was edited by hand. I reviewed every changed line (above).

## Rules check

`cubrid-tc-rules-check --repo /home/vimkim/gh/cubrid-testcases/tc-pr-8844 --branch tc/pr-8844 --base origin/develop`: **PASS: 0 error(s), 5 warning(s), 0 waived, 6 TC file(s) checked** (exit 0). All 5 warnings are subjects of older, already-pushed commits (`15912a2cb`, `4fbb39bb6`, `c90b50552`, `dacaf34cd`, `ebe2fa565`). The two new commits are not flagged, and the earlier `cbrd_26659_oos_bigone.sql:29` comment warning is gone. Output: [rules-check.txt](rules-check.txt).

## CTP runs (new attempt directories)

All runs use `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/scripts/sql-attempt.sh`. Every directory was new: `ls -d /home/vimkim/tk/28051-t2-*` showed none of them before its run.

| Attempt | Scope | Result | Summary |
|---|---|---|---|
| `/home/vimkim/tk/28051-t2-a1` | whole `sql/_36_guava/cbrd_28051` (answer generation) | runner 0; 1 NOK expected (inheritance, old answer) | `evidence/testkit-28051-t2-a1.txt` |
| `/home/vimkim/tk/28051-t2-a2` | whole `sql/_36_guava/cbrd_26659` (answer generation) | runner 0; 1 NOK expected (bigone, old answer) | `evidence/testkit-28051-t2-a2.txt` |
| `/home/vimkim/tk/28051-t2-a3` | **whole `sql/_36_guava/cbrd_28051`** with the new answers | runner 0, **4/4 success** | `evidence/testkit-28051-t2-a3.txt` |
| `/home/vimkim/tk/28051-t2-a4` | **whole `sql/_36_guava/cbrd_26659`** with the new answer | runner 0, **28/28 success** | `evidence/testkit-28051-t2-a4.txt` |
| `/home/vimkim/tk/28051-t2-a5` | `sql/_01_object/_01_type/_002_bit_varbit/cases/1003.sql` (unchanged in this round; checked for the PR body) | runner 0, **1/1 success** | `evidence/testkit-28051-t2-a5.txt` |

The evidence directory is `/home/vimkim/gh/my-cubrid-jira/CBRD-28051/evidence/`. a3 and a4 ran on the working tree that the two commits hold; nothing changed in it after the commits.


## run_cci

**Not run. No local CCI runner works here.**
- The native testkit runs only `sql` and `medium` natively (`sqlsuite.Tasks()`). For `sql_by_cci` it falls back to CTP's own `run.sh` with `ccqt`.
- I tried that fallback once, in `/home/vimkim/tk/28051-t2-c1`, with a copy of `sql-attempt.sh` that uses `conf/sql_by_cci.conf` and the task `sql_by_cci` (scratchpad `cci-attempt.sh`). CTP created the DB and compiled `ccqt`, but `cubrid master start` failed. The conf sets `ha_mode=yes`, and the CTP fallback has no contained environment. `ccqt` then waited on "Failed to connect to database server 'basic'".
- I stopped the task and killed only the processes whose command line holds `28051-t2-c1`. None are left, and nothing listens on 1822 or 33120. The directory is kept and has no verdict.

**Why the CCI output is not expected to differ:**
- None of the touched cases has an `.answer_cci` file. The only `.answer_cci` in these directories is `cbrd_26659_oos_read_paths.answer_cci`, for an untouched file, and `1003` has none. So the CCI run compares the touched files with their `.answer`.
- The two changed `.sql` files have none of the known causes of a JDBC/CCI difference that `writing-rules.md` lists:
  - no `.queryPlan` file and no `--@queryplan`
  - no `?` anywhere, so no statement runs prepared
  - no CR and no non-ASCII byte
  - no `--+ server-message`, so CBRD-25636 does not apply
  - no `$` bind lines
- Cases 13 and 14 use the same statement forms (`alter`, `select` from `db_attribute`, `update`, `select`) as Cases 11 and 12, which were already on the branch.

**Residual risk:** `test_sql_by_cci` of engine PR CI (run 46946208832) was still pending at the time of writing. That run uses the pushed `tc/pr-8844` (`b35ae02a2`), not these local commits. The new commits get their first CCI run after they are pushed.

## T-1 drafts (not applied, not committed)

- `/home/vimkim/gh/my-cubrid-docs/cbrd-28051/tc-pr-4582-title.txt`: `[CBRD-28051] Add sql testcase for the DDL-time row size checks of fixed-length and FORCE_INLINE columns`
- `/home/vimkim/gh/my-cubrid-docs/cbrd-28051/tc-pr-4582-body.md`
- `/home/vimkim/gh/my-cubrid-docs/cbrd-28051/tc-pr-5283-title.txt`: `[CBRD-28051] Revise the histogram answer of cbrd_20145_1 for the HEAP_GET_MAXSLOTTED_RECLENGTH request of CREATE TABLE`
- `/home/vimkim/gh/my-cubrid-docs/cbrd-28051/tc-pr-5283-body.md`

Each body starts with the Jira link and `Engine PR: CUBRID/cubrid#8844`. Each lists the TC files with their cases, the before and after builds, and every changed existing answer line with its reason. They are in Korean with English identifiers, and they use only repo-relative paths and public URLs.

- The public body gives the case ranges of the final `tc/pr-8844` content: `fixed_part_ddl` 1-14, `self_ref_drop_super` 1-4, `force_inline_add_column` 1-9, `force_inline_inheritance` 1-14, plus the two changed existing TCs.
- **Before** (develop `fc874e82ad`, not run): the oversized CREATE succeeds and the writes fail. Evidence: the develop answers of `cbrd_26659_oos_bigone` and `1003`, and `42671ec/replay/c1_c2_v2.out`. The inheritance DDL is accepted and the next UPDATE fails with -1397. Evidence: `0b5698b/replay/{addsuper,inherit_resolution,dropsuper_resolution}.out` and `171a499-a6/replay/fe1_recheck.out`.
- The public body says openly that Cases 6, 7 and 13 have no before-replay.
- **After** (`492c574637`): the attempt-7 replays and the CTP counts of this run.
- The 5283 body gives the reason for the `HEAP_GET_MAXSLOTTED_RECLENGTH` line: `check_min_record_size` calls `heap_get_maxslotted_reclength`, which sends one more request. At `fc874e82ad`, only `log_applier.c` calls it. After: `28051-fe1-s1` OK 1/1 (debug). A release build was not run, and the body says so.

## Not done

- Push, PR title and body updates, and the lead's commit of the four draft files: not done, as the brief says.
- `run_cci` / `sql_by_cci`: not run (see above).
- No develop (`fc874e82ad`) build was run. The "before" part of the drafts cites the published replays and the develop answer files. Cases 6 and 7 (DROP/RENAME of a superclass column) and Case 13 (`ADD CLASS ATTRIBUTE … INHERIT`) have no published before-replay, and the public draft says so.
- No release-build run of the private shell TC. The 5283 draft says so, and `shell/AGENTS.md` asks for both builds.
- The private-ex rulebook files `shell/rules/*.md` were read for the PR and answer-file rules (The PR, Answer files, Changing an existing TC), not line by line in full.
- Minor findings P3 2-5 of the review (file split, effect checks of `force_inline_add_column`, ORDER BY, older commit subjects) were out of this brief's scope and were not changed.

## 요약

- TC 커밋 2개를 로컬에 만들었습니다: `0b3d15791`(cbrd_28051 Case 13/14 `ADD CLASS ATTRIBUTE … INHERIT`, 39행 주석 수정)과 `bdb28ac3a`(cbrd_26659_oos_bigone의 CREATE -1428을 Case 1로 만들고, 옛 Case 1/2를 지우고 번호를 다시 매김). 답지는 모두 CTP 결과를 복사해 만들었습니다.
- rules-check는 오류 0, 경고 5(모두 이미 push된 커밋 제목)입니다. CTP는 cbrd_28051 4/4, cbrd_26659 28/28, 1003 1/1로 통과했습니다. CCI는 로컬 실행 환경(HA master 시작 실패)이 없어 돌리지 못했고, 출력이 달라질 요소가 없음을 확인했습니다.
- #4582와 #5283의 제목과 본문 초안을 `my-cubrid-docs/cbrd-28051/tc-pr-{4582,5283}-{title.txt,body.md}`에 썼습니다(커밋하지 않음). push, PR 수정, 게시는 하지 않았습니다.

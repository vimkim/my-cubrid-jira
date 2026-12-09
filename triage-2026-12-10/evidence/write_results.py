import json,os
S='/home/vimkim/gh/my-cubrid-jira-triage-2026-12/triage-2026-12-10'
E=S+'/evidence'
def ev(d,*fs): return [f'{E}/{d}/{f}' for f in fs]
P28643='sql/_13_issues/_26_2h/cases/cbrd_28643.sql'
P66='shell/_06_issues/_26_2h/cbrd_27966/cases/cbrd_27966.sh'
P66_1='shell/_06_issues/_26_2h/cbrd_27966_1/cases/cbrd_27966_1.sh'
P14='sql/_14_mysql_compatibility_2/_01_string_functions/cases/_014_repeat.sql'
P15='sql/_14_mysql_compatibility_2/_01_string_functions/cases/_015_substring_index.sql'

N28643=("CBRD-28582 triage 2026-12-10: 신규 JIRA 이슈 없음, 기존 CBRD-28643으로 추적한다. 최근 14일 실패 69건(PR 52개)의 원인은 세 가지다. "
 "(1) 51건: CBRD-28642 엔진 커밋 667c37be36(#8947, 2026-12-09 06:00Z 머지)이 type checking으로 잘린 outer join ON 조건을 'ON 1 <> 0'으로 출력하게 바꿨고, "
 "Case 5의 --@queryplan Query stmt 줄이 'on ? <> ?'를 포함하게 되어 정답(#4722, 12-07)과 달라졌다. 이 커밋을 포함한 엔진은 51회 모두 실패, 통과 0회다. develop HEAD도 포함하므로 develop 기반 모든 PR이 실패한다. "
 "(2) 13건: CBRD-28643 수정 d98e2cb888(#8946)이 없는 PR 엔진(stale base). (3) 5건: 같은 shard sql/03에서 앞선 cbrd_28447/28561/28566/28569/28629가 cub_server를 core로 죽인 뒤의 -581/-493 연쇄 실패. "
 "정답 갱신 TC PR cubrid-testcases#4912(hornetmj, draft, 미머지)가 열려 있다. 조치: #4912 머지.")
N66=("CBRD-28582 triage 2026-12-10: 신규 JIRA 이슈 없음(stale base). TC는 cubrid-testcases-private-ex#5490(2026-12-09 11:00:29Z)으로 엔진 수정 #8534(fe7078d4ff, 11:00:35Z)와 함께 다시 들어왔다. "
 "재추가 이후 15회 중 실패 1회(run 48287340072, PR #9090, 엔진 310387ab85, develop 기준 cad1c980b0 2026-12-08)는 수정이 없는 엔진에서 'Num_recs ... expected 0', checkdb 'Found not vacuumed HEAP record', "
 "vacuum_check_not_vacuumed_rec_header assert core로 CBRD-27966 증상 그대로 실패했다. 수정을 포함한 엔진 14회는 모두 통과했다. 조치: 실패한 PR을 최신 develop으로 rebase한다.")
def n14(tc):
    return (f"CBRD-28582 triage 2026-12-10: 신규 JIRA 이슈 없음. flaky가 아니라 같은 shard sql/03에서 앞서 실행된 회귀 TC가 cub_server를 core로 죽여서 생긴 연쇄 실패(collateral)다. "
     + ("2026-12-09 노트 이후 실패 5 run(관측 7건): 48237559079(PR #9046), 48238739422(#9043), 48251409736(#9060), 48279511489(#9080), 48287340072(#9090). " if tc=='_014_repeat' else
        "2026-12-04 노트 이후 실패 2 run: 48251409736(PR #9060), 48287340072(#9090). (이전 노트 이후 08일 run들은 2026-12-09 분석에서 _014_repeat와 함께 확인) ")
     + "각 run에서 이 TC는 cbrd_28569(qexec_init_next_partition, CBRD-28569 수정 ce34603339 없음), cbrd_28447(qmgr_get_page_type, e10902423e 없음), cbrd_28561(heap_attrvalue_locate, 306e9ea6f7 없음), "
       "cbrd_28629(stx_map_stream_to_xasl, e228a2a9d0 없음), cbrd_28680(qdata_check_output_column, CBRD-28680 수정 d106c50fa9 #9053 없음) 중 하나의 core 직후 6~16초 안에 실행되어 "
       "-581/-493/-494와 없는 테이블의 -64로만 정답과 달랐다(자체 오답 없음). 조치: 실패한 PR을 최신 develop으로 rebase한다.")
results=[
 dict(id='cbrd_28643',suite='sql',bucket='untriaged_repeated',triage_stage='analyze',path=P28643,verdict='existing',origin_issue='CBRD-28643',summary='',draft_file=None,comment_file=None,existing_issue='CBRD-28643',
   failure_signature="Case 5 --@queryplan 'Query stmt' line now prints 'on ? <> ?' since CBRD-28642 engine commit 667c37be36 (#8947); answer from #4722 lacks it",
   relates_with=[],dup_candidates=['CBRD-28643','CBRD-28642'],
   proposed_commands=[f"cubrid-tcr link {P28643} --suite sql --issue CBRD-28643 --relation tracks",
                      f"cubrid-tcr note {P28643} --suite sql --ref tc#4912 --body \"{N28643}\"",
                      "(human, optional) cubrid-tcr blocker add CBRD-28643 --title 'cbrd_28643 answer predates CBRD-28642 ON 1 <> 0 print (#8947); every develop-based PR fails test_sql' --culprit engine#8947 --culprit-confidence confirmed --fix-issue CBRD-28643 --pr tc#4912"],
   evidence=ev('cbrd_28643','diagnose.json','hist-all.json','explain-48334509235.txt','summary_info-48334509235-s03.txt','fix-ancestry.tsv','ancestry-28642-667c37be36.tsv','no28642-fail-rows.txt','tc-pr-4912.json','tc-pr-4912.diff','scan-48000152270-s03.txt','scan-48027503731-s03.txt','scan-48048225657-s03.txt','ancestry.py'),
   notes="14d 56F/181P over 52 PRs (all-time retained 69F/224P). Ancestry of 667c37be36 (CBRD-28642, merged 2026-12-09T06:00Z): FAIL 51 / PASS 0 with it; without it FAIL 18 / PASS 224. Of the 18: 13 lack d98e2cb888 (CBRD-28643 fix #8946, stale base), 5 (48000152270, 48027503731, 48048225657, 48237559079, 48251409736) are collateral after cbrd_28447/28561/28566/28569/28629 cores in sql/03 (-581/-493/-494 only). Result diff (run 48279511489): line 106 'Query stmt' gets 'on ? <> ?'. Fix: cubrid-testcases#4912 (draft, hornetmj, opened 2026-12-09T16:47Z) updates exactly that line under CBRD-28643. CBRD-28643 and CBRD-28642 are Resolved, so no Relates link to the EPIC. Not a new Sub-task: the fix PR exists and names the origin issue. A blocker add (CBRD-28643, --pr tc#4912) would let PR authors see readiness; left to a human because the unattended rules pre-approve blocker add only for stale_base/tc_ahead_of_engine."),
 dict(id='cbrd_27966',suite='shell',bucket='untriaged_repeated',triage_stage='analyze',path=P66,verdict='stale_base',origin_issue='CBRD-27966',summary='',draft_file=None,comment_file=None,existing_issue='CBRD-27966',
   failure_signature="CBRD-27966 symptom (Num_recs expected 0, checkdb not vacuumed HEAP record, vacuum_check_not_vacuumed_rec_header assert core) on PR engine without fix fe7078d4ff (#8534)",
   relates_with=['cbrd_27966_1'],dup_candidates=['CBRD-27966'],
   proposed_commands=["cubrid-tcr blocker add CBRD-27966 --title 'cbrd_27966/cbrd_27966_1 re-added by tc-private-ex#5490 with engine #8534 (2026-12-09 11:00Z); PRs based before it fail with the CBRD-27966 assert' --fix-issue CBRD-27966 --pr engine#8534",
     f"cubrid-tcr link {P66} --suite shell --issue CBRD-27966 --relation fixed_by",
     f"cubrid-tcr note {P66} --suite shell --ref run:48287340072 --body \"{N66}\""],
   evidence=ev('cbrd_27966','diagnose-cbrd_27966.json','hist-since-readd-cbrd_27966.json','fix-ancestry-cbrd_27966.tsv','junit-48287340072-s14.xml','failed-48287340072-s14.list'),
   notes="Notes 58/68 (2026-12-02/03) covered the 7 failures of 2026-11-30..12-01 (TC merged before its engine fix and reverted). TC re-added by tc-private-ex#5490 at 2026-12-09T11:00:29Z together with engine PR #8534 (merge fe7078d4ff at 11:00:35Z). Since then: 14 PASS all on engines with fe7078d4ff, 1 ERROR (run 48287340072, PR #9090 draft, engine 310387ab85, merge-base cad1c980b0 2026-12-08 14:38 KST) without it. Not auto rebase_pending because earlier failures predate the TC change (work item #1192 area)."),
 dict(id='cbrd_27966_1',suite='shell',bucket='untriaged_repeated',triage_stage='analyze',path=P66_1,verdict='stale_base',origin_issue='CBRD-27966',summary='',draft_file=None,comment_file=None,existing_issue='CBRD-27966',
   failure_signature="Same as cbrd_27966 (shard 41 of run 48287340072): engine lacks fe7078d4ff (#8534)",
   relates_with=['cbrd_27966'],dup_candidates=['CBRD-27966'],
   proposed_commands=["(shared) cubrid-tcr blocker add CBRD-27966 ... (see cbrd_27966.json)",
     f"cubrid-tcr link {P66_1} --suite shell --issue CBRD-27966 --relation fixed_by",
     f"cubrid-tcr note {P66_1} --suite shell --ref run:48287340072 --body \"{N66.replace('15회 중','15회 중')}\""],
   evidence=ev('cbrd_27966','diagnose-cbrd_27966_1.json','hist-since-readd-cbrd_27966_1.json','fix-ancestry-cbrd_27966_1.tsv','failed-48287340072-s41.list'),
   notes="Same pattern as cbrd_27966: since re-add 14 PASS with fix, 1 ERROR (run 48287340072 shard 41) without it."),
 dict(id='_014_repeat',suite='sql',bucket='flaky',triage_stage='analyze',path=P14,verdict='pr_caused',origin_issue=None,summary='',draft_file=None,comment_file=None,existing_issue=None,
   failure_signature="Collateral -581/-493/-494/-64 after a crasher TC cored cub_server earlier in shard sql/03 on PR engines lacking its develop fix",
   relates_with=['_015_substring_index','cbrd_28643'],dup_candidates=[],
   proposed_commands=[f"cubrid-tcr note {P14} --suite sql --reason collateral --ref run:48287340072 --body \"{n14('_014_repeat')}\""],
   evidence=ev('sql03_cluster','fix-ancestry.txt','victim-errors.txt','victim-diff.txt','scan-48237559079-s03.txt','scan-48238739422-s03.txt','scan-48251409736-s03.txt','scan-48279511489-s03.txt','scan-48287340072-s03.txt','hist-after-note-_014_repeat.json','diagnose-_014_repeat.json'),
   notes="After note of 2026-12-09T05:21Z: 7 FAIL observations in 5 runs, 71 PASS. Crasher before it (UTC): 48237559079 cbrd_28569 09:46:55 -> 09:47:08; 48238739422 cbrd_28447/28561/28629 -> 10:13:37; 48251409736 cbrd_28569 13:29:03 -> 13:29:16; 48279511489 cbrd_28680 16:44:21 -> 16:44:32; 48287340072 cbrd_28561/28569/28680 -> 17:56:16. Each engine lacks the crasher fix (fix-ancestry.txt). Diff vs answer = connection errors + -64 only."),
 dict(id='_015_substring_index',suite='sql',bucket='flaky',triage_stage='analyze',path=P15,verdict='pr_caused',origin_issue=None,summary='',draft_file=None,comment_file=None,existing_issue=None,
   failure_signature="Collateral -581/-493/-494/-64 after cbrd_28569/28561/28680 cored cub_server earlier in shard sql/03",
   relates_with=['_014_repeat'],dup_candidates=[],
   proposed_commands=[f"cubrid-tcr note {P15} --suite sql --reason collateral --ref run:48287340072 --body \"{n14('_015_substring_index')}\""],
   evidence=ev('sql03_cluster','fix-ancestry.txt','victim-errors.txt','victim-diff.txt','scan-48251409736-s03.txt','scan-48287340072-s03.txt','hist-after-note-_015_substring_index.json','diagnose-_015_substring_index.json'),
   notes="After note of 2026-12-04T07:45Z: 4 FAIL observations in 2 runs (48251409736 PR #9060, 48287340072 PR #9090), 585 PASS. Earlier post-note failures were analyzed in triage-2026-12-09 with _014_repeat (same runs). Ran 1s after _014_repeat in both runs, right after the cores."),
]
os.makedirs(S+'/results',exist_ok=True)
for r in results:
    json.dump(r,open(f"{S}/results/{r['id']}.json",'w'),ensure_ascii=False,indent=2)
print('ok',len(results))

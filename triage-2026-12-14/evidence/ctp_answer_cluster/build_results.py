"""Write results/<id>.json and cluster-table.tsv for the CTP answer cluster recheck (queue idx 2..144)."""
import json, os, collections
SWEEP = '/home/vimkim/gh/my-cubrid-jira-triage-2026-12/triage-2026-12-14'
STALE_RUNS = {48580370930: 'develop dispatch run 48580370930(TC 765a89ca6, bfe6a0dcd 없음)'}
OTHER = {
    48583768219: 'PR #7566(feature/package, develop에 없는 엔진) run 48583768219: 같은 run에서 165건 실패',
    49121607663: 'PR #9206(열린 PR) run 49121607663: 같은 run에서 312건 실패',
    48717082915: 'PR #9122 run 48717082915 shard 00: TC 브랜치가 삭제되어 TC 커밋 확인 불가',
}
s11 = json.load(open('/home/vimkim/.local/state/cubrid-tc-health/auto-triage/2026-12-11/summary.json'))
idmap = {a['path']: a['id'] for a in s11['analyzed']}
snap = json.load(open(f'{SWEEP}/triage-snapshot.json'))['items']
cls = {r['idx']: r for r in json.load(open('classify.json'))}
def mkid(p):
    b = os.path.splitext(os.path.basename(p))[0]
    parts = p.split('/'); par = parts[-3] if parts[-2] == 'cases' else parts[-2]
    return b if len(b) >= 6 and not b.isdigit() else f'{par}-{b}'
ids = {}
for n in range(2, 145):
    p = snap[n]['path']; ids[n] = idmap.get(p) or mkid(p)
cnt = collections.Counter(ids.values())
for n, i in ids.items():
    if cnt[i] > 1 and snap[n]['path'] not in idmap:
        parts = snap[n]['path'].split('/'); ids[n] = f'{parts[1]}-{parts[-3]}-{i}'
dups = [k for k, v in collections.Counter(ids.values()).items() if v > 1]; assert not dups, [(n, ids[n], snap[n]["path"]) for n in ids if ids[n] in dups]
# per-TC detail from history
hist = {}
for n in range(2, 145):
    h = json.load(open(f'/tmp/triage-1214/hist/{n}.json'))
    seen = set(); fails = []
    for o in h['occurrences']:
        k = (o['run_id'], o['shard'], o['outcome'])
        if k in seen or o['outcome'] != 'FAIL': continue
        seen.add(k)
        c = o.get('completed_at') or o.get('first_seen') or ''
        if c < '2026-12-10T23:00': continue
        fails.append((c, o['run_id'], (o.get('pull_request') or {}).get('number')))
    hist[n] = sorted(fails)
table = ['id\tpath\tfails_since_1211\tstale\tother\tother_runs\tpass_on_fixed_tc\tstale_prs\tref_run']
for n in range(2, 145):
    r = cls[n]; p = snap[n]['path']; iid = ids[n]
    other_runs = sorted({o[2] for o in r['other_runs']} - set(STALE_RUNS))
    stale = r['fails'] - sum(1 for o in r['other_runs'] if o[2] not in STALE_RUNS)
    other = r['fails'] - stale
    stale_fails = [f for f in hist[n] if f[1] not in OTHER]
    prs = sorted({f[2] for f in stale_fails if f[2]})
    ref = stale_fails[-1][1]
    pr_txt = ', '.join(f'#{x}' for x in prs[:10]) + (' 등' if len(prs) > 10 else '')
    if any(f[1] in STALE_RUNS for f in stale_fails):
        pr_txt += ', ' + STALE_RUNS[48580370930]
    other_txt = '; '.join(OTHER[x] for x in other_runs)
    body = (f"CBRD-28582 triage 2026-12-14: 신규 JIRA 이슈 없음. flaky가 아니다. 2026-12-11 노트와 같은 원인(CTP 답지 통합: "
            f"CUBRID/cubrid-testtools#820과 cubrid-testcases bfe6a0dcd [CUBRIDQA-1704], 2026-12-10 머지)이다. "
            f"그 노트 이후 실패 {r['fails']}회 중 {stale}회는 bfe6a0dcd가 없는 TC 브랜치(PR {pr_txt})에서 났다. ")
    if other:
        body += f"나머지 {other}회는 develop과 무관한 PR 고유 실패다({other_txt}). "
    body += (f"bfe6a0dcd를 포함한 TC 브랜치에서는 위 PR 고유 run을 빼면 실패 0회, 통과 {r['pass_fixed']}회다. "
             f"조치: 실패한 PR의 tc/pr-N 브랜치를 최신 cubrid-testcases develop 위로 rebase(또는 develop merge)한다.")
    tcr = dict(case=p, suite='sql', reason='collateral', ref=f'run:{ref}', body=body)
    res = dict(id=iid, suite='sql', bucket=snap[n]['category'], triage_stage='analyze', path=p, verdict='pr_caused',
               origin_issue=None, summary='', draft_file=None, comment_file=None, existing_issue=None,
               failure_signature='Fails only on tc/pr-N branches lacking cubrid-testcases bfe6a0dcd (CTP answer consolidation) or in PR-only mass-failure runs (#7566 feature/package, #9206)',
               relates_with=['ctp_answer_cluster'], dup_candidates=[],
               proposed_commands=[f"cubrid-tcr note {p} --suite sql --reason collateral --ref run:{ref} --body \"{body}\""],
               evidence=[f'{SWEEP}/evidence/ctp_answer_cluster/README.md', f'{SWEEP}/evidence/ctp_answer_cluster/cluster-table.tsv',
                         f'{SWEEP}/evidence/ctp_answer_cluster/classify.json'],
               notes=f'Since 2026-12-11 note: {r["fails"]} FAIL ({stale} stale TC branch, {other} PR-only runs {other_runs}); {r["pass_fixed"]} PASS on TC with bfe6a0dcd. Reappeared because the TCR reason lapses on any later failure.',
               tcr=tcr, gate=dict(dup_clear=True, checks_clean=True, dry_run_ok=None, evidence_runs=stale))
    json.dump(res, open(f'{SWEEP}/results/{iid}.json', 'w'), indent=1, ensure_ascii=False)
    table.append(f"{iid}\t{p}\t{r['fails']}\t{stale}\t{other}\t{','.join(map(str,other_runs))}\t{r['pass_fixed']}\t{','.join(map(str,prs))}\t{ref}")
open('cluster-table.tsv', 'w').write('\n'.join(table) + '\n')
print(len(table) - 1)

"""Re-check queued TCs against the CTP answer consolidation (cubrid-testcases bfe6a0dcd).

For each TC, split failures since CUT by whether the run's TC commit contains FIX.
Reads /tmp/triage-1214/list.tsv and hist/<idx>.json (cubrid-tcc history --json).
"""
import json, subprocess, collections
REPO = '/home/vimkim/gh/cubrid-testcases/develop'
FIX = 'bfe6a0dcd9ae917919947fed5a45d3bf8ff01a31'
CUT = '2026-12-10T23:00'
cache = {}
def has(t):
    if not t: return None
    if t not in cache:
        r = subprocess.run(['git', '-C', REPO, 'merge-base', '--is-ancestor', FIX, t], capture_output=True)
        cache[t] = {0: True, 1: False}.get(r.returncode)
    return cache[t]
out = []
for line in open('/tmp/triage-1214/list.tsv'):
    idx, suite, path = line.rstrip('\n').split('\t')
    d = json.load(open(f'/tmp/triage-1214/hist/{idx}.json'))
    seen = set(); fails = []; passes = []
    for o in d.get('occurrences', []):
        k = (o['run_id'], o['shard'], o['outcome'])
        if k in seen: continue
        seen.add(k)
        c = o.get('completed_at') or o.get('first_seen') or ''
        if c < CUT: continue
        rec = dict(t=c[:16], outcome=o['outcome'], tc=o['testcase_sha'], has_fix=has(o['testcase_sha']),
                   pr=(o.get('pull_request') or {}).get('number'), run=o['run_id'], shard=o['shard'],
                   engine=o['engine_sha'], event=(o.get('metadata') or {}).get('event'))
        if o['outcome'] == 'FAIL': fails.append(rec)
        elif o['outcome'] == 'PASS': passes.append(rec)
    stale = [f for f in fails if f['has_fix'] is False]
    other = [f for f in fails if f['has_fix'] is not False]
    out.append(dict(idx=int(idx), suite=suite, path=path, fails=len(fails), stale=len(stale), other=len(other),
                    other_runs=[(f['t'], f['pr'], f['run'], f['shard'], (f['tc'] or '')[:10], f['has_fix'], (f['engine'] or '')[:10]) for f in other],
                    pass_fixed=len([p for p in passes if p['has_fix']]), pass_stale=len([p for p in passes if p['has_fix'] is False]),
                    stale_prs=sorted({f['pr'] for f in stale if f['pr']})))
json.dump(out, open('classify.json', 'w'), indent=1)
for r in out:
    flag = 'ALLSTALE' if r['other'] == 0 and r['fails'] else ('NOFAIL' if not r['fails'] else 'MIXED')
    print(r['idx'], flag, r['path'][-75:], 'F', r['fails'], 'stale', r['stale'], 'other', r['other'], 'Pfix', r['pass_fixed'], 'Pstale', r['pass_stale'])

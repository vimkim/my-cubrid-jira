import json,subprocess,sys,glob,os
REPO='/home/vimkim/gh/cubrid-testcases/develop'
FIX='bfe6a0dcd9ae917919947fed5a45d3bf8ff01a31'
CUT='2026-12-10T13:30'
cache={}
def has(t):
    if not t: return None
    if t not in cache:
        r=subprocess.run(['git','-C',REPO,'merge-base','--is-ancestor',FIX,t],capture_output=True)
        cache[t]={0:True,1:False}.get(r.returncode)
    return cache[t]
lst=[l.rstrip('\n').split('\t') for l in open('/tmp/triage-1211/list.tsv')]
out=[]
for idx,suite,path in lst:
    d=json.load(open(f'/tmp/triage-1211/hist/{idx}.json'))
    seen=set();fails=[];passes=[]
    for o in d.get('occurrences',[]):
        k=(o['run_id'],o['shard'],o['outcome'])
        if k in seen: continue
        seen.add(k)
        c=o.get('completed_at') or o.get('first_seen') or ''
        rec=(c,o['outcome'],o['testcase_sha'],has(o['testcase_sha']),(o.get('pull_request') or {}).get('number'),o['run_id'],o['engine_sha'],o.get('metadata',{}).get('event'))
        (fails if o['outcome']=='FAIL' else passes).append(rec)
    stale=[f for f in fails if f[0]>=CUT and f[3] is False]
    other=[f for f in fails if not (f[0]>=CUT and f[3] is False)]
    counter=[p for p in passes if p[0]>=CUT and p[3] is False]
    out.append(dict(idx=int(idx),suite=suite,path=path,fails=len(fails),stale=len(stale),other=len(other),other_runs=[(f[0][:16],f[4],f[5],f[3]) for f in other],counter_pass=len(counter),counter_runs=[(p[0][:16],p[4],p[5]) for p in counter],passes_after=len([p for p in passes if p[0]>=CUT])))
json.dump(out,open('/tmp/triage-1211/classify.json','w'),indent=1)
for r in out:
    flag='ALLSTALE' if r['other']==0 else 'MIXED'
    print(r['idx'],flag,r['suite'],r['path'][-70:],'F',r['fails'],'stale',r['stale'],'other',r['other'],'counterPass',r['counter_pass'])

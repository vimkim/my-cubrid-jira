import json,subprocess,sys,collections
hist, fix = sys.argv[1], sys.argv[2]
d=json.load(open(hist))
G='/home/vimkim/gh/cb/develop'
cache={}
def anc(sha):
    if sha in cache: return cache[sha]
    r=subprocess.run(['git','-C',G,'cat-file','-e',sha+'^{commit}'],capture_output=True)
    if r.returncode!=0:
        subprocess.run(['git','-C',G,'fetch','-q','origin',sha],capture_output=True)
        r=subprocess.run(['git','-C',G,'cat-file','-e',sha+'^{commit}'],capture_output=True)
        if r.returncode!=0: cache[sha]='missing'; return 'missing'
    r=subprocess.run(['git','-C',G,'merge-base','--is-ancestor',fix,sha])
    cache[sha]= 'has_fix' if r.returncode==0 else 'no_fix'
    return cache[sha]
tab=collections.Counter(); rows=[]
for o in d['occurrences']:
    a=anc(o['engine_sha']); out=o['outcome']
    tab[(out,a)]+=1
    pr=(o.get('pull_request') or {}).get('number')
    rows.append((o.get('first_seen'),o['run_id'],o['shard'],o['engine_sha'][:10],o['testcase_sha'][:10],pr,out,a))
for k,v in sorted(tab.items()): print(k,v)
rows.sort(key=lambda r:r[0] or '')
with open(sys.argv[3],'w') as f:
    for r in rows: f.write('\t'.join(map(str,r))+'\n')

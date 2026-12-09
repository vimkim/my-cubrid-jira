import os,sys,time,glob,re
base=sys.argv[1]
res=[]
errs=[]
for root,_,files in os.walk(base):
    for f in files:
        p=os.path.join(root,f)
        if f.endswith('.result'): res.append((os.path.getmtime(p),p))
        if f.endswith('.err'): errs.append((os.path.getmtime(p),p))
res.sort()
def short(p):
    i=p.find('/sql/')
    return p[i+5:] if i>=0 else p
print('# result files (execution order by mtime):',len(res))
for t,p in res:
    e=p[:-7]+'.err'
    extra=''
    if os.path.exists(e):
        txt=open(e,errors='replace').read()
        cores=re.findall(r'core\.\d+ \[[^\]]+\][^\n|]*',txt)
        extra=' <-- .err: '+' | '.join(c.strip() for c in cores) if cores else ' <-- .err (no core line)'
    print(time.strftime('%H:%M:%S',time.gmtime(t)),short(p),extra)
print('# .err files')
for t,p in errs:
    txt=open(p,errors='replace').read()
    print(time.strftime('%H:%M:%S',time.gmtime(t)),short(p),'|',' '.join(txt.split())[:400])

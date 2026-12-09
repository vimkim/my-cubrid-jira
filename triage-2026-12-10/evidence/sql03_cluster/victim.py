import os,sys,re,difflib,collections
base=sys.argv[1]; tcs=sys.argv[2:]
CONN={'-581','-493','-494','-995','-677','-21019','-21024','-495'}
def find(name,ext):
    for root,_,files in os.walk(base):
        if name+ext in files: return os.path.join(root,name+ext)
for tc in tcs:
    r=find(tc,'.result'); a=find(tc,'.answer')
    print(f'--- {tc}: result={"yes" if r else "NO"} answer={"yes" if a else "NO"}')
    if not r or not a: continue
    rl=open(r,errors='replace').read().splitlines(); al=open(a,errors='replace').read().splitlines()
    codes=collections.Counter(re.findall(r'Error:(-\d+)','\n'.join(rl)))
    print('  result Error codes:',dict(codes),'| result lines',len(rl),'answer lines',len(al))
    sm=difflib.SequenceMatcher(None,al,rl,autojunk=False)
    nonconn=0; conn=0; other=[]
    for tag,i1,i2,j1,j2 in sm.get_opcodes():
        if tag=='equal': continue
        seg=rl[j1:j2]
        for l in seg:
            m=re.match(r'Error:(-\d+)',l)
            if m and m.group(1) in CONN: conn+=1
            elif l.strip() and not l.startswith('====='): other.append((j1+1,l)); nonconn+=1
    print(f'  differing result lines that are connection errors: {conn}; other differing result lines: {nonconn}')
    for ln,l in other[:12]: print('   other@',ln,l[:150])

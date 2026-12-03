import sys,re,subprocess
repo=sys.argv[1]; rev=sys.argv[2]
for line in sys.stdin:
    p=line.strip().replace('/home/cubrid-testcases/','')
    if not p: continue
    try: src=subprocess.run(['git','-C',repo,'show',f'{rev}:{p}'],capture_output=True,check=True).stdout.decode('utf-8','replace')
    except Exception: print('MISSING',p); continue
    # strip comments
    s=re.sub(r'/\*.*?\*/','',src,flags=re.S); s='\n'.join(l for l in s.split('\n') if not l.strip().startswith('--'))
    assigned=set(m.lower() for m in re.findall(r'(?i)\bset\s+@(\w+)\s*=',s))|set(m.lower() for m in re.findall(r'@(\w+)\s*:=',s))
    dealloc=set()
    for m in re.findall(r'(?i)(?:deallocate|drop)\s+variable\s+([^;]+);',s):
        dealloc|=set(x.lower() for x in re.findall(r'@(\w+)',m))
    leak=assigned-dealloc
    if leak: print(len(leak),p,sorted(leak))

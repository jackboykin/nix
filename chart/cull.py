"""cull.py MODULE...: drop modules one at a time; answer what others ask of them with the stock value"""
import json,os,re,subprocess,sys,tempfile
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(R); A='hull/parts/absent.json'; K='hull/modules.json'
def nix(expr,**env):
    return subprocess.run(['nix','eval','--impure','--json','--show-trace','--expr',expr],capture_output=True,text=True,env={**os.environ,**env})
T='(let o = (import ./.).orion; in [(o.extendModules {}).config.system.build.toplevel.drvPath (builtins.length o.unclaimed)])'
def ev(): return nix(T.replace('./.',R))
def stock(p):
    q='.'.join(json.dumps(x) for x in p.split('.'))
    r=nix(f'(import {R}).stock.config.{q}'); return (True,json.loads(r.stdout)) if r.returncode==0 else (False,None)
def asked(err):
    m=re.findall(r"error: attribute '([^']+)' missing\s+at (\S+?):(\d+):(\d+):",err)
    if not m: return None,err[-300:]
    a,f,l,c=m[-1]
    try: src=open(f).read().split('\n')
    except OSError: return None,f
    line=src[int(l)-1]; at=line[int(c)-1:]
    x=re.match(r'config\.([\w.-]+)',at)
    p=x and x.group(1)
    if not p:
        v=re.match(r'(\w+)((?:\.[\w-]+)*)',at)
        d=v and re.search(r'\b'+v.group(1)+r' = config\.([\w.-]+);','\n'.join(src))
        if d: p=d.group(1)+v.group(2)
    return p,f"{f.split('/modules/')[-1]}:{l}: {line.strip()}"
def lost():
    r=nix(f'(import {R}).orion.unclaimed'); return {d['path']:d['file'].split('/nixos/modules/')[-1].replace(R+'/','') for d in json.loads(r.stdout)}
def settle(ans):
    new=[]
    for _ in range(40):
        r=ev()
        if r.returncode==0: return new,None
        p,where=asked(r.stderr)
        if not p: return new,where
        ok,v=stock(p)
        if not ok or p in ans: return new,f'{p} <- {where}'
        if any(p.startswith(q+'.') or q.startswith(p+'.') for q in ans): return new,f'overlap {p}'
        ans[p]=v; new.append(p); json.dump(ans,open(A,'w'),indent=2,sort_keys=True)
    return new,'too many'
if sys.argv[1:]==['settle']:
    print(settle(json.load(open(A)))); [print(p,' <-',f) for p,f in sorted(lost().items())]; sys.exit()
before=lost()
for mod in sys.argv[1:]:
    keep=json.load(open(K)); ans=json.load(open(A)); k0,a0=list(keep),dict(ans)
    if mod not in keep: print('?',mod); continue
    keep.remove(mod); json.dump(keep,open(K,'w'),indent=1); new,why=settle(ans)
    if why:
        json.dump(k0,open(K,'w'),indent=1); json.dump(a0,open(A,'w'),indent=2,sort_keys=True); print('KEEP',mod,'|',' '.join(why.split())[:230],flush=True)
    else:
        now=lost(); print('gone',mod,new,flush=True)
        for p in sorted(now.keys()-before.keys()): print('    lost',p,'<-',now[p],flush=True)
        before=now
print(len(json.load(open(K))),'modules')

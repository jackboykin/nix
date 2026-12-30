import os,re,sys,difflib
def tree(r):
    d={}
    for p,ds,fs in os.walk(r,followlinks=True):
        rel=os.path.relpath(p,r)
        ds[:]=[x for x in ds if os.path.normpath(f'{rel}/{x}') not in ('profiles','zoneinfo','terminfo','fonts/conf.d')]
        for f in fs:
            q=f'{p}/{f}'
            try: b=open(q,'rb').read() if os.path.exists(q) else b'dangling '+os.readlink(q).encode()
            except PermissionError: b=b'?'
            d[os.path.normpath(f'{rel}/{f}')]=re.sub(rb'/nix/store/[a-z0-9]{32}-',b'S/',b)
    return d
a,b=[tree(x) for x in sys.argv[1:3]]
for f in sorted(a.keys()|b.keys()):
    if f not in b: print('-',f)
    elif f not in a: print('+',f)
    elif a[f]!=b[f]:
        print('~',f)
        if len(sys.argv)>3:
            for l in list(difflib.unified_diff(a[f].decode(errors='replace').split('\n'),b[f].decode(errors='replace').split('\n'),lineterm='',n=0))[2:14]: print('     ',l[:170])

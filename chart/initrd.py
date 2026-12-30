import sys,subprocess,re
b=open(sys.argv[1]+'/initrd','rb').read(); i=b.find(b'\x28\xb5\x2f\xfd')
raw=subprocess.run(['zstd','-dc'],input=b[i:],capture_output=True).stdout
l=subprocess.run(['cpio','-it','--quiet'],input=raw,capture_output=True).stdout.decode()
print('\n'.join(sorted({re.sub(r'nix/store/[a-z0-9]{32}-','S/',x) for x in l.split('\n')})))

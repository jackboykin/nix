"""boot a vm script, log in on the serial console as jack, print what the probe says"""
import atexit,shutil,signal,subprocess,sys,os,re,time,tempfile,select
def end(*_):
    # the vm outlives its script, so take the whole session
    try: os.killpg(p.pid,signal.SIGKILL)
    except ProcessLookupError: pass
    shutil.rmtree(home,ignore_errors=True)
signal.signal(signal.SIGTERM,lambda *_: sys.exit(1)); signal.signal(signal.SIGHUP,lambda *_: sys.exit(1))
home=tempfile.mkdtemp(prefix="hull-vm."); img=home+'/luks.img'
open(img,'wb').truncate(2<<30)
subprocess.run([os.environ['CRYPTSETUP'],'-q','luksFormat','--pbkdf','pbkdf2','--pbkdf-force-iterations','1000',img,'-d','-'],input=b'right',check=True)
p=subprocess.Popen([sys.argv[1],img],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,cwd=home,start_new_session=True)
atexit.register(end)
buf=b'';seen=0;stage='name';again=0;t=time.time()
def say(text): p.stdin.write(text.encode());p.stdin.flush()
while time.time()-t<170:
    if select.select([p.stdout],[],[],1)[0]:
        chunk=os.read(p.stdout.fileno(),65536)
        if not chunk: break
        buf+=chunk
    now=time.time(); tail=buf[seen:]
    if stage=='name' and b'login: ' in tail and now>again: say('jack\n'); again=now+6
    if stage in('name','word') and b'Password: ' in tail: seen=len(buf); stage='shell'; again=now+6; time.sleep(.5); say('right\n')
    if stage=='shell' and now>again: say('print $"SHELL (whoami) (tty)"\r'); stage='done'
else: print('gave up after 170 s')
s=re.sub(r'\x1b[\[\]][0-9;?]*[a-zA-Z]?','',buf.decode(errors='replace')).replace('\r','\n')
open(sys.argv[1].replace('/','_')[-20:]+'.log','w') if 0 else open('/tmp/vm-last.log','w').write(s)
for l in s.split('\n'):
    if re.search(r'PROBE|SHELL jack|Login incorrect|panic',l) and 'PROBE log sops' not in l: print(l[l.find('PROBE') if 'PROBE' in l else 0:][:170])
end=[l for l in s.split('\n') if 'shutdown[1]:' in l]
print('SHUTDOWN', 'clean' if not end else '\nSHUTDOWN '.join(['not clean']+end))

"""boot a vm script, log in on the serial console as jack, print what the probe says"""
import atexit,shutil,signal,subprocess,sys,os,re,time,tempfile,select
def end(*_):
    # the vm outlives its script, so take the whole session
    try: os.killpg(p.pid,signal.SIGKILL)
    except ProcessLookupError: pass
    shutil.rmtree(home,ignore_errors=True)
signal.signal(signal.SIGTERM,lambda *_: sys.exit(1)); signal.signal(signal.SIGHUP,lambda *_: sys.exit(1))
home=tempfile.mkdtemp(prefix="hull-vm."); img=home+'/luks.img'
open(img,'wb').truncate(64<<20)
subprocess.run([os.environ['CRYPTSETUP'],'-q','luksFormat','--pbkdf','pbkdf2','--pbkdf-force-iterations','1000',img,'-d','-'],input=b'right',check=True)
os.environ['QEMU_OPTS']=f'-drive file={img},if=none,id=luks,format=raw -device virtio-blk-pci,drive=luks,serial=luksroot'
p=subprocess.Popen([sys.argv[1]],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,cwd=home,start_new_session=True)
atexit.register(end)
buf=b'';sent=0;t=time.time()
while time.time()-t<170:
    if select.select([p.stdout],[],[],1)[0]:
        chunk=os.read(p.stdout.fileno(),65536)
        if not chunk: break
        buf+=chunk
    if sent==0 and b'login: ' in buf: time.sleep(1);p.stdin.write(b'jack\n');p.stdin.flush();sent=1
    if sent==1 and b'Password: ' in buf: time.sleep(.5);p.stdin.write(b'right\n');p.stdin.flush();sent=2;m=time.time()
    if sent==2 and time.time()-m>6: p.stdin.write(b'print $"SHELL (whoami) (tty)"\r');p.stdin.flush();sent=3
else: print('gave up after 170 s')
s=re.sub(r'\x1b[\[\]][0-9;?]*[a-zA-Z]?','',buf.decode(errors='replace')).replace('\r','\n')
open(sys.argv[1].replace('/','_')[-20:]+'.log','w') if 0 else open('/tmp/vm-last.log','w').write(s)
for l in s.split('\n'):
    if re.search(r'PROBE|SHELL jack|Login incorrect|panic',l) and 'PROBE log sops' not in l: print(l[l.find('PROBE') if 'PROBE' in l else 0:][:170])

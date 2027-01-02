# one signal = exactly one exception, over a sweep of moments. usage: dbl.py EXE N
import subprocess,sys,time,threading
H='import time,signal,sys,contextlib\n'
BODY={
'generator':'def g():\n  while 1: yield sum(range(50))\ndef run():\n  for x in g(): str(x)',
'genfinally':'def g():\n  try:\n    while 1: yield sum(range(50))\n  finally: time.sleep(.05)\ndef run():\n  for x in g(): str(x)',
'cm':'@contextlib.contextmanager\ndef cm():\n  yield 1\ndef run():\n  while 1:\n    with cm(): exec("x=1")',
'coro':'import asyncio\nasync def c():\n  while 1:\n    for i in range(50): str(i)\n    await asyncio.sleep(0)\ndef run(): asyncio.run(c())',
'deep':'def d(n): return d(n-1) if n else getattr(time,"q",None)\ndef run():\n  while 1: d(60)',
'sortkey':'class K:\n  def __init__(s,v): s.v=v\n  def __lt__(s,o): return getattr(s,"z",s.v)<o.v\ndef run():\n  while 1: sorted(map(K,range(40)))',
'repr':'class K:\n  def __repr__(s): return "k%s"%getattr(s,"z",1)\ndef run():\n  while 1: repr([K()]*20); f"{K()!r}"',
'del':'class K:\n  def __del__(s): pass\ndef run():\n  while 1: K(); getattr(K,"z",0)',
'blind':'def one():\n  try:\n    while 1: getattr(time,"q",None)\n  except (KeyboardInterrupt,T): pass\ndef run():\n  one(); global n; n+=1',
'blindret':'def one():\n  try:\n    while 1: exec("x=1")\n  except KeyboardInterrupt: return 1\n  except T: return 2\ndef run():\n  one(); global n; n+=1',
'finally':'def run():\n  try:\n    while 1: getattr(time,"q",None)\n  finally:\n    for i in range(3000): str(i)\n    time.sleep(.1)',
'pbkdf2':'import hashlib\ndef run():\n  while 1: hashlib.pbkdf2_hmac("sha256",b"a",b"b",50000)',
'with':'class W:\n  def __enter__(s): pass\n  def __exit__(s,*a): time.sleep(.05)\ndef run():\n  with W():\n    while 1: getattr(time,"q",None)',
'slowexcept':'def run():\n  try:\n    while 1: exec("def f(): pass")\n  except KeyboardInterrupt: time.sleep(.1); raise',
}
TAIL='''
class T(Exception): pass
%s
n=0; L=[]; t0=time.monotonic()
print("ready",flush=True)
end=time.time()+1.5
while time.time()<end:
    try:
        if n: time.sleep(.3)
        else: run()
    except (KeyboardInterrupt,T) as e:
        n+=1; L.append((id(e),type(e).__name__,time.monotonic()-t0,e.__traceback__.tb_lineno if e.__traceback__ else None, e.__context__))
if n!=1: print(L)
print("n",n)
'''
HAND='def h(s,f): raise T("x")\nsignal.signal(2,h)'
exe,N=sys.argv[1],int(sys.argv[2]); sem=threading.Semaphore(int(sys.argv[3]) if len(sys.argv)>3 else 6); KINDS=sys.argv[4].split(',') if len(sys.argv)>4 else list(BODY); HH=[int(c) for c in sys.argv[5]] if len(sys.argv)>5 else [0,1]; LOG=open('/tmp/dbl.log','w'); res={}
def go(k,hh,i):
  with sem:
    p=subprocess.Popen([exe,'-c',H+BODY[k]+TAIL%(HAND if hh else '')],stdin=-3,stdout=-1,stderr=-1)
    p.stdout.readline(); time.sleep(.02+.4*i/N); p.send_signal(2); w=threading.Timer(9,p.kill); w.start()
    o,e=p.communicate(); w.cancel(); o[-4:]==b'n 1\n' or LOG.write('#### %s %s %.3f\n%s%s\n'%(k,hh,i/N,o.decode(),e.decode())); LOG.flush(); res.setdefault((k,hh),[]).append((o[-4:]==b'n 1\n' and 'n 1') or (o.decode().strip() or str(p.returncode))+(' ERR '+e.decode()[-200:] if e else ''))
T=[threading.Thread(target=go,args=(k,hh,i)) for k in KINDS for hh in HH for i in range(N)]
[t.start() for t in T]; [t.join() for t in T]
for k,v in sorted(res.items()): print(k,{x:v.count(x) for x in set(v)})

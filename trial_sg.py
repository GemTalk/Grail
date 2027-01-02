import subprocess,sys,threading,time
src=open('tests/scripts/program_signals.py').read().split("names = [name")[0]
g={'__name__':'x','__file__':'x'}; exec(src,g)
prog=g['START']%''+g['CASES']['twenty signals, and a file that is written'][1]
a='file.close()\nprint(set(range(written)) - set(map(int, open(path)))); os.unlink(path)'
assert a in prog
prog=prog.replace(a,'W=lambda t: os.write(2,t)\nW(b"a")\nfile.close(); W(b"b")\nx=set(range(written)) - set(map(int, open(path))); W(b"c"); print(x, flush=True); W(b"d"); os.unlink(path)\nimport atexit; atexit.register(W,b"e"); W(b"f")')
EXE,N,C=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]); sem=threading.Semaphore(C); bad=[]
def go(i):
  with sem:
    p=subprocess.Popen([EXE,'-c',prog],stdin=subprocess.DEVNULL,stdout=subprocess.PIPE,stderr=subprocess.PIPE,text=True)
    w=threading.Timer(90,p.kill); w.start(); got=[]
    got.append(p.stdout.readline()); time.sleep(.5); p.send_signal(2)
    for k in range(19):
      got.append(p.stdout.readline()); time.sleep(.05+.003*(k%7)); p.send_signal(2)
    o,e=p.communicate(); w.cancel()
    if o!='set()\n' or p.returncode or e!='abcdfe': bad.append(i); print('BAD',i,p.returncode,repr(o),len([x for x in got if x]),e[-9000:],flush=True)
T=[threading.Thread(target=go,args=(i,)) for i in range(N)]; [t.start() for t in T]; [t.join() for t in T]; print('bad',len(bad),'of',N)

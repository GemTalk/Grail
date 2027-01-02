# send SIGINT at a sweep of moments after "ready"; the program must say "caught"
import subprocess,sys,time,threading
P={
'tls':('import socket,ssl; l=socket.create_server(("127.0.0.1",0)); c=socket.create_connection(l.getsockname()); x=ssl._create_unverified_context()','x.wrap_socket(c)'),
'import':('import sys','import json.tool, csv, textwrap, tomllib, statistics, fractions, difflib, pydoc; import time; time.sleep(9)'),
'exec':('import time','for i in range(300): exec("def f%d(a,*b,c=1,**k):\\n  class X:\\n    def m(self): return [a for a in b if a]\\n  return X" % i)\n    time.sleep(9)'),
'attrs':('import time','\n    t=time.time()\n    while time.time()-t<9: sorted({str(i):hash(i) for i in range(50)}.items()); "%s" % [getattr(time,n,None) for n in dir(time)]; f"{t:>10.3f}".encode().decode()'),
}
W='\ntry:\n    %s\nexcept KeyboardInterrupt: print("caught")\nprint("end")'
exe,k,n,hi=sys.argv[1],sys.argv[2],int(sys.argv[3]),float(sys.argv[4]); a,b=P[k]; bad=[]; sem=threading.Semaphore(6)
def go(i):
  with sem:
    d=hi*i/n
    p=subprocess.Popen([exe,'-c',a+'\nprint("ready",flush=True)'+W%b],stdin=-3,stdout=-1,stderr=-1)
    p.stdout.readline(); time.sleep(d); p.send_signal(2); w=threading.Timer(7,p.kill); w.start()
    o,e=p.communicate(); w.cancel()
    if o!=b'caught\nend\n': bad.append((round(d,3),p.returncode,o[-60:],e[-700:].decode()))
T=[threading.Thread(target=go,args=(i,)) for i in range(n)]; [t.start() for t in T]; [t.join() for t in T]
print(k,len(bad),'of',n); [print('  ',x[0],x[1],x[2],x[3][-int(sys.argv[5]) if len(sys.argv)>5 else -160:].replace('\n',' | ')) for x in sorted(bad)[:12]]

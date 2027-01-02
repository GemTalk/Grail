# the case that hung on Linux, many times: a worker in short sleeps, main in join
import subprocess,sys,time,signal
C='''import signal, sys, time, threading
done = threading.Event()
def work():
    while not done.is_set(): time.sleep(0.01)
print("ready", flush=True)
thread = threading.Thread(target=work); thread.start()
n = 0
while n < 20:
    try:
        while True: thread.join(0.5)
    except KeyboardInterrupt: n += 1; print(n, flush=True)
done.set(); thread.join(); print("end")'''
bad=0
for r in range(int(sys.argv[2])):
    ps=[subprocess.Popen([sys.argv[1],'-c',C],stdout=subprocess.PIPE,stderr=subprocess.PIPE,stdin=subprocess.DEVNULL,text=True) for _ in range(4)]
    for p in ps: p.stdout.readline()
    time.sleep(.4)
    for p in ps:
        import threading
        got=''
        def hung(p=p):
            p.send_signal(signal.SIGUSR1); time.sleep(3); p.kill()
        w=threading.Timer(12,hung); w.start()
        for i in range(20):
            p.send_signal(signal.SIGINT); l=p.stdout.readline()
            if not l: break
            got=l.strip(); time.sleep(.05+0.003*(i%7))
        o=p.communicate(); w.cancel()
        if p.returncode or o[0]!='end\n': bad+=1; print('BAD',got,o[0][:9000],o[1][:9000],p.returncode,flush=True)
print('waits bad',bad)

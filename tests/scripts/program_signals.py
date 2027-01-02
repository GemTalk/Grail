"""What a signal sent to a Python program does (GemTalk/Grail#4117).

Starts a program for each case with sys.executable, sends it the signal when it
says that it is ready, and compares what it writes and how it ends with what
python3 3.14 does.  Run by test_grail_launcher.sh, and the same under python3:

    ./grail tests/scripts/program_signals.py
    python3 tests/scripts/program_signals.py

A program is only ever signalled through the Popen that started it.
"""
import os
import signal
import subprocess
import sys
import threading
import time

INT, TERM, HUP, USR1 = signal.SIGINT, signal.SIGTERM, signal.SIGHUP, signal.SIGUSR1

START = 'import signal, sys, time\n%sprint("ready", flush=True)\n'

# name: (signal, program, what it writes after "ready", how it ends)
CASES = {
    'a loop': (INT, 'n = 0\nwhile True: n += 1', '', -INT),
    'a sleep': (INT, 'time.sleep(30)', '', -INT),
    'calls that catch every error': (
        INT, 'class A: pass\na = A()\nwhile True: getattr(a, "x", None); hasattr(a, "y")',
        '', -INT),
    'except KeyboardInterrupt': (
        INT, '''try: time.sleep(30)
except KeyboardInterrupt as e: print("caught", repr(e))
finally: print("finally")
time.sleep(0.01); print("goes on")''',
        "caught KeyboardInterrupt()\nfinally\ngoes on\n", 0),
    'finally and atexit, when nobody catches it': (
        INT, '''import atexit; atexit.register(print, "atexit")
try: time.sleep(30)
finally: print("finally")''', 'finally\natexit\n', -INT),
    'a handler, and the sleep goes on': (
        INT, '''def handler(number, frame): print(number == signal.SIGINT, frame.f_code.co_name)
signal.signal(signal.SIGINT, handler)
print("set", flush=True)
start = time.monotonic(); time.sleep(3); print(time.monotonic() - start >= 2.9)''',
        'True <module>\nTrue\n', 0),
    'a handler that raises': (
        USR1, '''def handler(number, frame): raise ValueError("from the handler")
signal.signal(signal.SIGUSR1, handler)
print("set", flush=True)
try:
    while True: pass
except ValueError as e: print(e)''', 'from the handler\n', 0),
    'a handler that exits': (
        TERM, '''signal.signal(signal.SIGTERM, lambda number, frame: sys.exit(7))
print("set", flush=True)
time.sleep(30)''', '', 7),
    'SIG_IGN': (
        INT, '''signal.signal(signal.SIGINT, signal.SIG_IGN)
print("set", flush=True)
time.sleep(2); print("end")''', 'end\n', 0),
    'SIG_DFL': (
        INT, '''signal.signal(signal.SIGINT, signal.SIG_DFL)
print("set", flush=True)
try: time.sleep(30)
finally: print("not run")''', '', -INT),
    'SIGTERM': (TERM, 'try: time.sleep(30)\nfinally: print("not run")', '', -TERM),
    'SIGHUP': (HUP, 'while True: pass', '', -HUP),
    'the wakeup descriptor': (
        USR1, '''import socket
a, b = socket.socketpair(); b.setblocking(False); a.settimeout(20)
signal.signal(signal.SIGUSR1, lambda number, frame: None)
signal.set_wakeup_fd(b.fileno())
print("set", flush=True)
print(a.recv(5) == bytes([signal.SIGUSR1]))''', 'True\n', 0),
    'the main thread waits for another': (
        INT, '''import threading
done = threading.Event()
def work():
    while not done.is_set(): time.sleep(0.01)
thread = threading.Thread(target=work); thread.start()
try: thread.join()
except KeyboardInterrupt: print("caught"); done.set()
thread.join(); print("end")''', 'caught\nend\n', 0),
    'the main thread waits for one that does not': (
        INT, '''import threading
stop = False
def work():
    time.sleep(0.1)
    while not stop: pass
thread = threading.Thread(target=work); thread.start()
try: thread.join()
except KeyboardInterrupt: print("caught"); stop = True
thread.join(); print("end")''', 'caught\nend\n', 0),
    'a lock, and what waits after it': (
        INT, '''import threading
lock = threading.Lock(); lock.acquire()
try: lock.acquire()
except KeyboardInterrupt: print("caught")
lock.release()
print(lock.acquire(timeout=1), lock.acquire(timeout=0.1))''', 'caught\nTrue False\n', 0),
    'a sleep, and the sleep after it': (
        INT, '''try: time.sleep(3)
except KeyboardInterrupt: print("caught")
start = time.monotonic(); time.sleep(4); print(time.monotonic() - start >= 3.9)''',
        'caught\nTrue\n', 0),
    'a program that waits for a child': (
        INT, '''import subprocess
child = subprocess.Popen(["/bin/sleep", "30"])
try: child.wait()
except KeyboardInterrupt: print("caught"); child.kill()
print(child.wait())''', 'caught\n-9\n', 0),
    # As with system(3): the signal is the child's while that runs.
    'os.system': (
        INT, '''import os
print(os.system("sleep 2; exit 3"))
try: os.kill(os.getpid(), signal.SIGINT); time.sleep(30)
except KeyboardInterrupt: print("caught")''', '768\ncaught\n', 0),
    'asyncio.run': (
        INT, '''import asyncio
async def main():
    print("set", flush=True)
    try: await asyncio.sleep(30)
    except asyncio.CancelledError: print("cancelled"); raise
try: asyncio.run(main())
except KeyboardInterrupt: print("caught")''', 'cancelled\ncaught\n', 0),
    'loop.add_signal_handler': (
        TERM, '''import asyncio
async def main():
    stop = asyncio.Event()
    asyncio.get_running_loop().add_signal_handler(signal.SIGTERM, stop.set)
    print("set", flush=True)
    await asyncio.wait_for(stop.wait(), 30); print("stopped")
asyncio.run(main())''', 'stopped\n', 0),
    'a program that is always in C': (
        INT, '''import hashlib
try:
    while True: hashlib.pbkdf2_hmac("sha256", b"a", b"b", 200000)
except KeyboardInterrupt: print("caught")''', 'caught\n', 0),
    'an atexit callback that waits': (
        INT, '''import atexit
def last():
    try: time.sleep(30)
    except KeyboardInterrupt: print("caught")
atexit.register(last)''', 'caught\n', 0),
    # A thread that sleeps is waiting inside the scheduler when the signal finds
    # it, and was lost there.
    'twenty signals, and a thread that sleeps': (
        INT, '''import threading
done = threading.Event()
def work():
    while not done.is_set(): time.sleep(0.01)
thread = threading.Thread(target=work); thread.start()
caught = 0
while caught < 20:
    try:
        while True: thread.join(0.5)
    except KeyboardInterrupt:
        caught += 1
        if caught < 20: print(caught, flush=True)
done.set(); thread.join(); print("end")''', 'end\n', 0),
    # Much of what these call catches every exception, and lost a third of them.
    'twenty signals, in exec and getattr': (
        INT, '''source = "def f(a, *b, c=1):\\n  class X:\\n    def m(self): return [a for a in b]"
caught = 0
while caught < 20:
    try:
        while True:
            exec(source)
            f"{[getattr(time, name, None) for name in dir(time)]}".encode().decode()
    except KeyboardInterrupt:
        caught += 1
        if caught < 20: print(caught, flush=True)
time.sleep(0.5); print("end")''', 'end\n', 0),
    # What write() took is in the file, however the flush was interrupted.
    'twenty signals, and a file that is written': (
        INT, '''import os, tempfile
number, path = tempfile.mkstemp(); os.close(number)
file = open(path, "w"); written = caught = 0
while caught < 20:
    try:
        while True:
            file.write("%d\\n" % written); written += 1
            file.flush()
    except KeyboardInterrupt:
        caught += 1
        if caught < 20: print(caught, flush=True)
file.close()
print(set(range(written)) - set(map(int, open(path)))); os.unlink(path)''', 'set()\n', 0),
    'a clause that only passes': (
        INT, '''def run():
    try:
        while True: getattr(time, "x", None)
    except KeyboardInterrupt: pass
run(); time.sleep(0.5); print("end")''', 'end\n', 0),
    # Each has done away with the exception, which is not to come again.
    'a finally that raises': (
        INT, '''def run():
    try:
        while True: pass
    finally: raise ValueError
try: run()
except ValueError: pass
time.sleep(0.5); print("end")''', 'end\n', 0),
    'a write to a socket that waits for its reader': (
        INT, '''import socket
one, other = socket.socketpair()
print("set", flush=True)
try: one.sendall(bytes(50000000))
except KeyboardInterrupt: print("caught")''', 'caught\n', 0),
    'a clause that clears the traceback': (
        INT, '''try:
    while True: pass
except KeyboardInterrupt as e: e.with_traceback(None)
time.sleep(0.5); print("end")''', 'end\n', 0),
    'raise_signal': (None, 'signal.raise_signal(signal.SIGTERM); print("not run")', '', -TERM),
    'os.kill': (None, 'import os; os.kill(os.getpid(), signal.SIGTERM); print("not run")',
                '', -TERM),
    'SIGHUP left ignored': (
        HUP, 'time.sleep(2); print(signal.getsignal(signal.SIGHUP) == signal.SIG_IGN)',
        'True\n', 0),
}

TRACEBACK = '''Traceback (most recent call last):
  File "<string>", line 3, in <module>
    time.sleep(30)
    ~~~~~~~~~~^^^^
KeyboardInterrupt
'''


# Grail's own tests have it say when it compiles something another way, in a line
# that is not the program's.
ENVIRONMENT = {name: value for name, value in os.environ.items() if name != 'GRAIL_IR_STRICT'}


def start(name):
    number, program, _, _ = CASES[name]
    # What it imports first: that can take seconds, while the others sleep.
    imports, line, rest = program.partition('\n')
    if not imports.startswith('import ') or not rest:
        imports, line, rest = '', '', program
    argv = [sys.executable, '-c', START % (imports + line) + rest]
    if name.endswith('left ignored'):
        argv = ['/bin/bash', '-c', "trap '' HUP; exec \"$@\"", 'bash'] + argv
    return subprocess.Popen(argv, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                            stderr=subprocess.PIPE, text=True, env=ENVIRONMENT)


def ready(name, child):
    for line in ('ready\n', 'set\n'):
        if line == 'ready\n' or '"set"' in CASES[name][1]:
            got = child.stdout.readline()
            if got != line:
                child.kill()
                return 'said %r\n%s' % (got, child.communicate()[1])
    return None


def finish(name, child):
    _, _, wanted, status = CASES[name]
    try:
        out, err = child.communicate(timeout=60)
    except subprocess.TimeoutExpired:
        child.kill()
        return 'does not end: %r' % (child.communicate(),)
    if (out, child.returncode) != (wanted, status):
        return 'got %r, %r, want %r, %r\n%s' % (out, child.returncode, wanted, status, err)
    if name == 'a sleep' and err != TRACEBACK:
        return 'the traceback is\n' + err
    if status == -INT and name != 'SIG_DFL' and not err.endswith('\nKeyboardInterrupt\n'):
        return 'no traceback: ' + err
    if (status != -INT or name == 'SIG_DFL') and err:
        return 'writes ' + err
    return None


def run(name):
    """Each program by itself: how long one takes to start says nothing about
    the others, which do not wait for it."""
    with six:
        child = start(name)
        problem = ready(name, child)
        if not problem:
            # The line is written just before the program gets to what it does.
            time.sleep(0.5)
            number = CASES[name][0]
            if number is not None:
                child.send_signal(number)
            if name.startswith('twenty'):
                for i in range(19):
                    child.stdout.readline()
                    # It is to be back in its try statement.
                    time.sleep(0.05 + 0.003 * (i % 7))
                    child.send_signal(number)
            problem = finish(name, child)
    if problem:
        failed.append(name)
        print('FAIL a signal, %s: %s' % (name, problem))


names = [name for name in CASES if not sys.argv[1:] or name in sys.argv[1:]]
failed = []
six = threading.Semaphore(6)
threads = [threading.Thread(target=run, args=(name,)) for name in names]
for thread in threads:
    thread.start()
for thread in threads:
    thread.join()
print('%d cases, %d failed' % (len(names), len(failed)))
sys.exit(bool(failed))

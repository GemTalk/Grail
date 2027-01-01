"""A thread that spins on time.sleep(0), or on a select() that answers at once,
lets the other threads run (#2676).

CPython releases the GIL in both calls, so a started thread gets the processor
while another thread polls.  Grail's threads are green and never preempt one
another, so these calls are the only places a polling loop can give the
processor away: before #2676's fix, time.sleep(0) returned without yielding,
and so did a select() that found a socket ready or had a zero timeout.  A
thread polling an always-writable socket (test_poplib's SSL server handler,
asyncore's loop) then held the processor for good.

A loop that never blocks gets the same from its lock releases.  CPython
switches threads every sys.getswitchinterval() (5 ms), whatever the running
thread is doing; Grail now does so when a _thread lock is released, which such
a loop does on every pass.  test_queue's readers spin on ``q.get(False)'',
which takes and releases the queue's mutex, and used to keep the writers from
ever running again.

A thread's interval is its own: one that wakes another thread is not switched
out for the time that thread had spent before it blocked.

Most checks spin in the MAIN thread until a thread it has started sets a flag,
and cap the spin, so a regression reads False rather than hanging.  Only the
lock rows depend on a clock, the switch interval, and the cap allows far more
than one interval of spinning.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
GreenThreadsYieldTestCase asserts is empty.
"""

import queue
import select
import socket
import sys
import threading
import time

CAP = 100000
r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


def spins_until_thread_runs(poll):
    """Start a thread that sets a flag, then call poll() until the flag is
    set.  True when the thread ran before CAP polls."""
    flag = []
    th = threading.Thread(target=lambda: flag.append(1))
    th.start()
    spins = 0
    while not flag and spins < CAP:
        poll()
        spins += 1
    th.join()
    return spins < CAP


srv = socket.create_server(('127.0.0.1', 0))
cli = socket.create_connection(srv.getsockname())
conn, _ = srv.accept()

t('sleep(0) returns None', lambda: time.sleep(0))
t('sleep(0) lets a started thread run',
  lambda: spins_until_thread_runs(lambda: time.sleep(0)))
t('a sub-millisecond sleep lets a started thread run',
  lambda: spins_until_thread_runs(lambda: time.sleep(0.0001)))
t('select on a writable socket answers it',
  lambda: select.select([], [cli], [], 0) == ([], [cli], []))
t('select on a writable socket lets a started thread run',
  lambda: spins_until_thread_runs(lambda: select.select([], [cli], [], 0)))
t('select with no timeout on a writable socket lets a started thread run',
  lambda: spins_until_thread_runs(lambda: select.select([], [cli], [])))
t('a zero-timeout select with nothing ready answers empty lists',
  lambda: select.select([conn], [], [], 0))
t('a zero-timeout select with nothing ready lets a started thread run',
  lambda: spins_until_thread_runs(lambda: select.select([conn], [], [], 0)))


def readable_after_send():
    cli.sendall(b'x')
    got = select.select([conn], [], [], 5)
    conn.recv(1)
    return got == ([conn], [], [])


t('select reports a socket readable once data arrives', readable_after_send)


lock = threading.Lock()
rlock = threading.RLock()
fifo = queue.Queue()


def with_lock():
    with lock:
        pass


def acquire_release():
    lock.acquire()
    lock.release()


def with_rlock():
    with rlock:
        pass


def get_nowait():
    try:
        fifo.get(False)
    except queue.Empty:
        pass


t('a loop taking a Lock with "with" lets a started thread run',
  lambda: spins_until_thread_runs(with_lock))
t('a loop calling acquire() and release() lets a started thread run',
  lambda: spins_until_thread_runs(acquire_release))
t('a loop taking an RLock lets a started thread run',
  lambda: spins_until_thread_runs(with_rlock))
t('a loop on queue.get(False) of an empty queue lets a started thread run',
  lambda: spins_until_thread_runs(get_nowait))

def looping_over_a_generator():
    def releases():
        while True:
            with lock:
                pass
            yield

    steps = releases()

    def step():
        next(steps)
        with_lock()

    return spins_until_thread_runs(step)


t('a loop releasing a lock here and in a generator lets a started thread run',
  looping_over_a_generator)


def woken_thread_has_a_slice_of_its_own():
    """The main thread spends its slice and then blocks.  The thread that wakes
    it releases one more lock before it is done, and is not switched out there:
    the time the main thread spent does not count against it."""
    order = []
    ready = threading.Lock()
    ready.acquire()

    def wakes_main():
        time.sleep(0.02)
        ready.release()
        with_lock()
        order.append('worker')

    interval = sys.getswitchinterval()
    sys.setswitchinterval(0.1)
    try:
        th = threading.Thread(target=wakes_main)
        th.start()
        with_lock()
        end = time.perf_counter() + 0.15
        while time.perf_counter() < end:
            pass
        ready.acquire()
        order.append('main')
        th.join()
    finally:
        sys.setswitchinterval(interval)
    return order


t('a thread that wakes another keeps the processor for its own slice',
  woken_thread_has_a_slice_of_its_own)

conn.close()
cli.close()
srv.close()


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'a loop calling acquire() and release() lets a started thread run': 'True',
    'a loop on queue.get(False) of an empty queue lets a started thread run': 'True',
    'a loop taking a Lock with "with" lets a started thread run': 'True',
    'a loop taking an RLock lets a started thread run': 'True',
    'a loop releasing a lock here and in a generator lets a started thread run': 'True',
    'a sub-millisecond sleep lets a started thread run': 'True',
    'a thread that wakes another keeps the processor for its own slice': "['worker', 'main']",
    'a zero-timeout select with nothing ready answers empty lists': '([], [], [])',
    'a zero-timeout select with nothing ready lets a started thread run': 'True',
    'select on a writable socket answers it': 'True',
    'select on a writable socket lets a started thread run': 'True',
    'select reports a socket readable once data arrives': 'True',
    'select with no timeout on a writable socket lets a started thread run': 'True',
    'sleep(0) lets a started thread run': 'True',
    'sleep(0) returns None': 'None',
}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)

"""A thread that spins on time.sleep(0), or on a select() that answers at once,
lets the other threads run (#2676).

CPython releases the GIL in both calls, so a started thread gets the processor
while another thread polls.  Grail's threads are green and never preempt one
another, so these calls are the only places a polling loop can give the
processor away: before #2676's fix, time.sleep(0) returned without yielding,
and so did a select() that found a socket ready or had a zero timeout.  A
thread polling an always-writable socket (test_poplib's SSL server handler,
asyncore's loop) then held the processor for good.

Each check spins in the MAIN thread until a thread it has started sets a flag,
and caps the spin, so a regression reads False rather than hanging.  Nothing
here waits on a clock.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
GreenThreadsYieldTestCase asserts is empty.
"""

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

conn.close()
cli.close()
srv.close()


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'a sub-millisecond sleep lets a started thread run': 'True',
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

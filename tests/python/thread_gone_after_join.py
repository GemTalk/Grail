"""A thread that join() has returned for is gone from the interpreter's tables.

CPython marks a thread finished only after deleting its thread state, so once
join() returns, sys._current_exceptions() and sys._current_frames() no longer
list it.  Grail's threading._bootstrap released the thread's _done lock while
the thread was still in _thread's live table, which it left only when its
GemStone process ended.  A release that yields once the thread's slice is
spent handed the processor to the joining thread, whose join() returned with
the worker still listed.  So test_sys-style checks read True where False is
expected (CI run 52182003836, HandledExceptionIsPerThreadTestCase).

Each worker busy-loops after it is told to leave, long enough to spend its
slice, so the release at its end is the point where it yields.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
import threading
import time

EXPECTED = {
    'a joined thread is gone from sys._current_exceptions': [False, False, False],
    'a joined thread is gone from sys._current_frames': [False, False, False],
    'a joined thread is gone from threading.enumerate': [False, False, False],
    'a running thread is listed in both': (True, True),
}


def _spin(seconds):
    t0 = time.perf_counter()
    while time.perf_counter() - t0 < seconds:
        pass


def _run_worker(after_join):
    inside, leave = threading.Event(), threading.Event()
    ident = []

    def worker():
        ident.append(threading.get_ident())
        try:
            raise ValueError('oops')
        except ValueError:
            inside.set()
            leave.wait()
        _spin(0.02)

    t = threading.Thread(target=worker)
    t.start()
    inside.wait()
    leave.set()
    t.join()
    return after_join(ident[0], t)


def _gone_from(table):
    return [_run_worker(lambda ident, t: ident in table()) for _ in range(3)]


def _running():
    inside, leave = threading.Event(), threading.Event()
    ident = []

    def worker():
        ident.append(threading.get_ident())
        inside.set()
        leave.wait()

    t = threading.Thread(target=worker)
    t.start()
    inside.wait()
    try:
        return (ident[0] in sys._current_exceptions(),
                ident[0] in sys._current_frames())
    finally:
        leave.set()
        t.join()


CHECKS = [
    ('a running thread is listed in both', _running),
    ('a joined thread is gone from sys._current_exceptions',
     lambda: _gone_from(sys._current_exceptions)),
    ('a joined thread is gone from sys._current_frames',
     lambda: _gone_from(sys._current_frames)),
    ('a joined thread is gone from threading.enumerate',
     lambda: [_run_worker(lambda ident, t: t in threading.enumerate())
              for _ in range(3)]),
]


def _results():
    out = {}
    for key, check in CHECKS:
        try:
            out[key] = check()
        except BaseException as exc:
            out[key] = 'raised %s: %s' % (type(exc).__name__, exc)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in sorted(_results().items()):
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

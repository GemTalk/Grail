"""A signal raised on another thread is handled by the main thread (#3965).

_thread.interrupt_main() and signal.raise_signal() mark the signal as pending
when a thread other than the main one calls them, and return.  The main thread
runs the handler as soon as it runs Python code again: a wait it is in goes on
to its end.
"""

import _thread
import select
import signal
import sys
import threading
import time

RESULTS = {}


def check(name, expected):
    def decorate(function):
        old = {n: signal.getsignal(n) for n in (signal.SIGINT, signal.SIGUSR1)}
        try:
            got = function()
        except BaseException as e:
            got = repr(e)
        finally:
            for n, handler in old.items():
                signal.signal(n, handler)
        RESULTS[name] = (got, expected)
        return function
    return decorate


def run_in_thread(function, then=None):
    """A started thread that calls function once the main thread waits."""
    def body():
        time.sleep(0.05)
        function()
        if then is not None:
            then()
    t = threading.Thread(target=body)
    t.start()
    return t


def logging_handler(signum=signal.SIGINT):
    log = []

    def handler(number, frame):
        log.append((int(number),
                    threading.current_thread() is threading.main_thread()))
    signal.signal(signum, handler)
    return log


@check('the issue', 'KeyboardInterrupt')
def _():
    t = threading.Thread(target=_thread.interrupt_main)
    try:
        t.start()
        t.join()
    except KeyboardInterrupt:
        t.join()
        return 'KeyboardInterrupt'


@check('join', [(2, True)])
def _():
    log = logging_handler()
    run_in_thread(_thread.interrupt_main).join()
    return log


@check('raise_signal', ([None], [(int(signal.SIGUSR1), True)]))
def _():
    log = logging_handler(signal.SIGUSR1)
    answers = []
    run_in_thread(
        lambda: answers.append(signal.raise_signal(signal.SIGUSR1))).join()
    return answers, log


@check('the thread goes on', (['after'], [(2, True)]))
def _():
    log = logging_handler()
    out = []
    run_in_thread(_thread.interrupt_main, lambda: out.append('after')).join()
    return out, log


@check('a sleep is not cut short', (True, [(2, True)]))
def _():
    log = logging_handler()
    start = time.monotonic()
    t = run_in_thread(_thread.interrupt_main)
    time.sleep(0.2)
    whole = time.monotonic() - start >= 0.19
    seen = list(log)
    t.join()
    return whole, seen


@check('a timed acquire is not cut short', (False, True, [(2, True)]))
def _():
    log = logging_handler()
    lock = threading.Lock()
    lock.acquire()
    start = time.monotonic()
    t = run_in_thread(_thread.interrupt_main)
    taken = lock.acquire(timeout=0.2)
    whole = time.monotonic() - start >= 0.19
    seen = list(log)
    t.join()
    return taken, whole, seen


@check('acquire', (True, [(2, True)]))
def _():
    log = logging_handler()
    lock = threading.Lock()
    lock.acquire()
    t = run_in_thread(_thread.interrupt_main, lock.release)
    taken = lock.acquire()
    seen = list(log)
    t.join()
    return taken, seen


@check('RLock.acquire', (True, [(2, True)]))
def _():
    log = logging_handler()
    lock = threading.RLock()
    held = threading.Event()

    def body():
        with lock:
            held.set()
            time.sleep(0.05)
            _thread.interrupt_main()
    t = threading.Thread(target=body)
    t.start()
    held.wait()
    taken = lock.acquire()
    seen = list(log)
    lock.release()
    t.join()
    return taken, seen


@check('a handler that raises around a with', 'KeyboardInterrupt')
def _():
    lock = threading.Lock()
    lock.acquire()
    t = run_in_thread(_thread.interrupt_main, lock.release)
    try:
        with lock:
            pass
        for _ in range(100):
            pass
        out = 'no exception'
    except KeyboardInterrupt:
        out = 'KeyboardInterrupt'
    t.join()
    return out


@check('Event.wait', (True, [(2, True)]))
def _():
    log = logging_handler()
    event = threading.Event()
    t = run_in_thread(_thread.interrupt_main, event.set)
    got = event.wait()
    seen = list(log)
    t.join()
    return got, seen


@check('select', (([], [], []), [(2, True)]))
def _():
    log = logging_handler()
    t = run_in_thread(_thread.interrupt_main)
    got = select.select([], [], [], 0.2)
    seen = list(log)
    t.join()
    return got, seen


@check('raised twice, handled once', [(2, True)])
def _():
    log = logging_handler()
    run_in_thread(_thread.interrupt_main, _thread.interrupt_main).join()
    return log


@check('two signals, lowest number first',
       [(2, True), (int(signal.SIGUSR1), True)])
def _():
    log = []

    def handler(number, frame):
        log.append((int(number),
                    threading.current_thread() is threading.main_thread()))
    signal.signal(signal.SIGINT, handler)
    signal.signal(signal.SIGUSR1, handler)
    run_in_thread(lambda: signal.raise_signal(signal.SIGUSR1),
                  _thread.interrupt_main).join()
    return log


@check('an ignored signal', None)
def _():
    signal.signal(signal.SIGINT, signal.SIG_IGN)
    run_in_thread(_thread.interrupt_main).join()


@check('the default action', None)
def _():
    signal.signal(signal.SIGINT, signal.SIG_DFL)
    run_in_thread(_thread.interrupt_main).join()


@check('another thread does not run it', ([], [(2, True)]))
def _():
    log = logging_handler()
    in_thread = []

    def waits():
        time.sleep(0.02)
        in_thread.extend(log)

    run_in_thread(_thread.interrupt_main, waits).join()
    return in_thread, log


@check('inside a generator', ([1], [(2, True)]))
def _():
    log = logging_handler()

    def body():
        run_in_thread(_thread.interrupt_main).join()
        yield len(log)
    return list(body()), log


@check('the handler gets a frame', True)
def _():
    frames = []
    signal.signal(signal.SIGINT, lambda number, frame: frames.append(frame))
    run_in_thread(_thread.interrupt_main).join()
    return [hasattr(f, 'f_code') for f in frames] == [True]


@check('nothing is left pending', [])
def _():
    log = logging_handler()
    threading.Thread(target=int).start()
    time.sleep(0.01)
    return log


def mismatches():
    return ['%s: %r, expected %r' % (name, got, expected)
            for name, (got, expected) in RESULTS.items() if got != expected]


if __name__ == '__main__':
    for _name, (_got, _expected) in RESULTS.items():
        if _got == _expected:
            print('OK', _name)
        else:
            print('FAIL', _name, repr(_got), 'expected', repr(_expected))
    sys.exit(1 if mismatches() else 0)

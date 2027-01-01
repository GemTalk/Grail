"""threading._shutdown(): what CPython runs as a program ends (#3851).

It calls the _register_atexit callbacks, the last registered first, and then
waits for the threads that are not daemons.  One callback is
concurrent.futures.thread's, without which the workers of an executor nobody
shut down would be waited for without end.  Verified by running this file with
CPython.
"""
import threading
import time
from concurrent.futures import ThreadPoolExecutor

RESULTS = {}
ORDER = []


def check(name, op, expected):
    try:
        got = op()
    except Exception as e:
        got = (type(e).__name__, str(e))
    RESULTS[name] = (type(got) is type(expected) and got == expected) or ascii(got)


callbacks_ran = threading.Event()


def worker():
    callbacks_ran.wait()
    time.sleep(0.1)     # _shutdown() has nothing left but to wait for this thread
    ORDER.append('thread')


def last_callback():
    ORDER.append('first registered')
    callbacks_ran.set()


never = threading.Event()
daemon = threading.Thread(target=never.wait, daemon=True)
daemon.start()
plain = threading.Thread(target=worker)
plain.start()
executor = ThreadPoolExecutor(2)
check('executor', lambda: executor.submit(pow, 2, 5).result(), 32)
threading._register_atexit(last_callback)
threading._register_atexit(ORDER.append, 'second registered')

threading._shutdown()
check('order', lambda: list(ORDER), ['second registered', 'first registered', 'thread'])
check('plain_has_ended', lambda: plain.is_alive(), False)
check('daemon_is_left', lambda: daemon.is_alive(), True)
check('workers_have_ended', lambda: [t.is_alive() for t in executor._threads], [False])
check('main_is_done', lambda: threading.main_thread().is_alive(), False)
check('no_more_callbacks', lambda: threading._register_atexit(int),
      ('RuntimeError', "can't register atexit after shutdown"))
check('no_more_work', lambda: executor.submit(int),
      ('RuntimeError', 'cannot schedule new futures after shutdown'))
check('twice', lambda: threading._shutdown(), None)
check('twice_calls_nothing', lambda: len(ORDER), 3)


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for _name, _got in RESULTS.items():
        print('OK' if _got is True else 'FAIL', _name, '' if _got is True else _got)

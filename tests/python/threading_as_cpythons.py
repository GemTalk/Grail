"""threading is CPython's module (#3867, #3868, #3869, #3203).

Grail had its own, whose Barrier ignored its timeouts, whose Event.wait()
answered False for an event set and cleared at once, whose join() of a thread
never started waited for ever, and which ran a thread started twice twice.
Verified by running this file with CPython.
"""
import _thread
import gc
import threading
import time

RESULTS = {}


def check(name, op, expected):
    try:
        got = op()
    except Exception as e:
        got = (type(e).__name__, str(e))
    RESULTS[name] = (type(got) is type(expected) and got == expected) or ascii(got)


def run(*bodies):
    """Run each body in a thread; what each answered or raised, in order."""
    out = [None] * len(bodies)

    def call(i, body):
        try:
            out[i] = body()
        except Exception as e:
            out[i] = type(e).__name__
    ts = [threading.Thread(target=call, args=(i, b)) for i, b in enumerate(bodies)]
    for t in ts:
        t.start()
    for t in ts:
        t.join(20)
    return out


# ---- Barrier
check('barrier_wait_timeout', lambda: threading.Barrier(2).wait(0.05), ('BrokenBarrierError', ''))
check('barrier_default_timeout', lambda: threading.Barrier(2, timeout=0.05).wait(), ('BrokenBarrierError', ''))
check('barrier_no_parties', lambda: threading.Barrier(0), ('ValueError', 'parties must be >= 1'))


def barrier_meets():
    b = threading.Barrier(3)
    return sorted(run(b.wait, b.wait, b.wait)), b.broken


def barrier_action_raises():
    b = threading.Barrier(2, action=lambda: 1 / 0)
    return sorted(run(lambda: b.wait(5), lambda: b.wait(5))), b.broken


def barrier_reset():
    b = threading.Barrier(2)

    def reset():
        while not b.n_waiting:
            time.sleep(0.001)
        b.reset()
    first = run(lambda: b.wait(5), reset)
    return first, b.broken, sorted(run(b.wait, b.wait))


def barrier_abort():
    b = threading.Barrier(2)

    def abort():
        while not b.n_waiting:
            time.sleep(0.001)
        b.abort()
    return run(lambda: b.wait(5), abort), b.broken


check('barrier_meets', barrier_meets, ([0, 1, 2], False))
check('barrier_action_raises', barrier_action_raises, (['BrokenBarrierError', 'ZeroDivisionError'], True))
check('barrier_reset', barrier_reset, (['BrokenBarrierError', None], False, [0, 1]))
check('barrier_abort', barrier_abort, (['BrokenBarrierError', None], True))


# ---- Event
def event_set_and_clear():
    e = threading.Event()
    waiting = []

    def wait():
        waiting.append(1)
        return e.wait(10)

    def pulse():
        while len(waiting) < 3:
            time.sleep(0.001)
        time.sleep(0.05)
        e.set()
        e.clear()
    return run(wait, wait, wait, pulse)


check('event_set_and_clear', event_set_and_clear, [True, True, True, None])
check('event_timeout', lambda: threading.Event().wait(0.01), False)


# ---- misuse
def start_twice():
    runs = []
    t = threading.Thread(target=runs.append, args=(1,))
    t.start()
    t.join()
    try:
        t.start()
    except RuntimeError as e:
        return str(e), runs


def join_self():
    return run(lambda: threading.current_thread().join())


def join_timeout_twice():
    """A join that times out leaves the thread alive for the next one."""
    e = threading.Event()
    t = threading.Thread(target=e.wait, args=(10,))
    t.start()
    t.join(0.01)
    first = t.is_alive()
    t.join(0.01)
    second = t.is_alive()
    e.set()
    t.join()
    return first, second, t.is_alive()


def daemon_while_running():
    e = threading.Event()
    t = threading.Thread(target=e.wait, args=(10,))
    t.start()
    try:
        t.daemon = True
    except RuntimeError as err:
        return str(err)
    finally:
        e.set()
        t.join()


check('start_twice', start_twice, ('threads can only be started once', [1]))
check('join_unstarted', lambda: threading.Thread(target=int).join(),
      ('RuntimeError', 'cannot join thread before it is started'))
check('join_self', join_self, ['RuntimeError'])
check('join_timeout_twice', join_timeout_twice, (True, True, False))
check('daemon_while_running', daemon_while_running, 'cannot set daemon status of active thread')


def released_inside_a_with():
    lock = threading.Lock()
    with lock:
        lock.release()


check('release_inside_a_with', released_inside_a_with, ('RuntimeError', 'release unlocked lock'))
check('release_unlocked', lambda: threading.Lock().release(), ('RuntimeError', 'release unlocked lock'))
check('lock_no_subclass', lambda: type('L', (threading.Lock,), {}),
      ('TypeError', "type '_thread.lock' is not an acceptable base type"))


# ---- names, reprs, what a thread reports of itself
def work():
    pass


check('default_name', lambda: threading.Thread(target=work).name.startswith('Thread-')
      and threading.Thread(target=work).name.endswith(' (work)'), True)
check('repr_initial', lambda: repr(threading.Thread(name='n', daemon=True)), '<Thread(n, initial daemon)>')
check('repr_event', lambda: repr(threading.Event()).endswith(': unset>'), True)
check('repr_semaphore', lambda: repr(threading.Semaphore(3)).endswith(': value=3>'), True)
check('repr_barrier', lambda: repr(threading.Barrier(3)).endswith(': waiters=0/3>'), True)
check('daemon_inherited', lambda: threading.Thread(target=int).daemon, False)
check('main_thread', lambda: (threading.current_thread() is threading.main_thread(),
                              threading.main_thread().name, threading.main_thread().is_alive()),
      (True, 'MainThread', True))
check('main_ident', lambda: threading.main_thread().ident == threading.get_ident(), True)
check('native_ids_differ', lambda: len({threading.get_native_id(), *run(threading.get_native_id)}), 2)


def native_ids_of_ended_threads():
    ids = []
    for _ in range(30):
        t = threading.Thread(target=int)
        t.start()
        t.join()
        ids.append(t.native_id)
        del t
        gc.collect()
    return len(set(ids))


def native_id_in_its_thread():
    out = []

    def body():
        out.append(threading.get_native_id())
        out.extend(threading.get_native_id() for _ in range(2))
    t = threading.Thread(target=body)
    t.start()
    t.join()
    return [n == t.native_id for n in out]


check('native_ids_of_ended_threads', native_ids_of_ended_threads, 30)
check('native_id_in_its_thread', native_id_in_its_thread, [True, True, True])
check('all_names_exist', lambda: [n for n in threading.__all__ if not hasattr(threading, n)], [])
check('thread_error', lambda: threading.ThreadError is RuntimeError, True)
check('except_hook_args', lambda: threading.ExceptHookArgs([1, 2, 3, 4]).thread, 4)


def foreign():
    """A thread that _thread started has a dummy Thread until it ends."""
    done = threading.Lock()
    done.acquire()
    seen = []

    def body():
        t = threading.current_thread()
        seen.append((type(t).__name__, t.daemon, t.is_alive(), t in threading.enumerate()))
        done.release()
    before = threading.active_count()
    _thread.start_new_thread(body, ())
    done.acquire()
    while _thread._count():
        time.sleep(0.001)
    return seen, threading.active_count() == before


check('foreign_thread', foreign, ([('_DummyThread', True, True, True)], True))


def timer():
    out = []
    t = threading.Timer(0.01, out.append, ['ran'])
    t.start()
    t.join()
    cancelled = threading.Timer(5, out.append, ['cancelled'])
    cancelled.start()
    cancelled.cancel()
    cancelled.join(2)
    return out, cancelled.is_alive()


check('timer', timer, (['ran'], False))


# ---- _thread's own handles
def handle():
    h = _thread._ThreadHandle()
    first = (h.is_done(), h.ident)
    answered = _thread.start_joinable_thread(lambda: None, handle=h)
    h.join()
    return first, answered is h, h.is_done(), h.ident != 0


def handle_again():
    h = _thread.start_joinable_thread(lambda: None)
    h.join()
    _thread.start_joinable_thread(lambda: None, handle=h)


check('handle', handle, ((False, 0), True, True, True))
check('handle_again', handle_again, ('RuntimeError', 'thread already started'))
check('handle_join_unstarted', lambda: _thread._ThreadHandle().join(), ('RuntimeError', 'thread not started'))
check('handle_not_callable', lambda: _thread.start_joinable_thread(1),
      ('TypeError', 'thread function must be callable'))
check('start_new_not_callable', lambda: _thread.start_new_thread(1, ()),
      ('TypeError', 'first arg must be callable'))


def start_new_with_keywords():
    out = []
    _thread.start_new_thread(lambda a, b: out.append((a, b)), (1,), {'b': 2})
    while not out:
        time.sleep(0.001)
    return out


check('start_new_with_keywords', start_new_with_keywords, [(1, 2)])


def interrupt():
    try:
        _thread.interrupt_main()
        time.sleep(0.01)
    except KeyboardInterrupt:
        return 'interrupted'


check('interrupt_main', interrupt, 'interrupted')
check('interrupt_main_bad', lambda: _thread.interrupt_main(-1), ('ValueError', 'signal number out of range'))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for _name, _got in RESULTS.items():
        print('OK' if _got is True else 'FAIL', _name, '' if _got is True else _got)

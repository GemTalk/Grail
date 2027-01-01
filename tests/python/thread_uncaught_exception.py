"""What an exception that leaves a ``_thread.start_new_thread`` thread does.

CPython's thread_run (Modules/_threadmodule.c) clears a SystemExit -- which is
what ``_thread.exit()`` raises -- and hands any other exception to
``sys.unraisablehook`` with ``err_msg`` "Exception ignored in thread started by
<repr of the function>".  Either way only that thread ends.

Grail had no ``_thread.exit``, and its thread caught only GemStone errors, so a
Python exception left the GsProcess unhandled and took the whole gem with it:
test_socket's client threads end with ``thread.exit()``, and the module's run
died on its first threaded test.

The threads are sequenced through the main thread: each one is waited for before
the next starts, so the hook calls arrive in a known order.  A thread that
should be quiet is followed by one that reports, so "quiet" is checked by the
hook having been called once per reporting thread, no more.

EXPECTED is CPython 3.14's output; mismatches() is what the Smalltalk test case
asserts is empty.
"""

import _thread
import sys
import time

r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = type(e).__name__


def wait_for(predicate, timeout=10.0):
    deadline = time.monotonic() + timeout
    while not predicate():
        if time.monotonic() > deadline:
            return False
        time.sleep(0.01)
    return True


def exit_raises():
    try:
        _thread.exit()
    except SystemExit as e:
        return (type(e).__name__, e.args)
    return 'returned'


t('_thread.exit raises SystemExit()', exit_raises)
t('_thread.exit_thread is there too', lambda: callable(_thread.exit_thread))

hooked = []
steps = []


def hook(unraisable):
    hooked.append(unraisable)


def calls_exit():
    steps.append('exit: before')
    _thread.exit()
    steps.append('exit: after')


def raises_system_exit():
    steps.append('SystemExit: before')
    raise SystemExit(3)


def raises_value_error():
    steps.append('ValueError: before')
    raise ValueError('boom')


def fails(key):
    raise KeyError(key)


def raises_key_error():
    steps.append('KeyError: before')
    fails('k')


def frames(tb):
    names = []
    while tb is not None:
        names.append((tb.tb_frame.f_code.co_name, tb.tb_lineno - tb.tb_frame.f_code.co_firstlineno))
        tb = tb.tb_next
    return names


def run_in_thread(function, reports):
    """Start function in a thread and wait until it has run: until the hook has
    been called ``reports`` more times, or, for a thread that should be quiet,
    until its first step is recorded and it has had time to finish."""
    seen = len(hooked)
    started = len(steps)
    _thread.start_new_thread(function, ())
    if reports:
        return wait_for(lambda: len(hooked) >= seen + reports)
    ok = wait_for(lambda: len(steps) > started)
    time.sleep(0.2)
    return ok


saved_hook = sys.unraisablehook
sys.unraisablehook = hook
try:
    t('a thread that calls _thread.exit() ran', lambda: run_in_thread(calls_exit, 0))
    t('a thread that raises SystemExit ran', lambda: run_in_thread(raises_system_exit, 0))
    t('a thread that raises ValueError reported', lambda: run_in_thread(raises_value_error, 1))
    t('a thread that raises KeyError reported', lambda: run_in_thread(raises_key_error, 1))
finally:
    sys.unraisablehook = saved_hook

t('each thread stopped where it raised', lambda: steps)
t('the hook was called once per reporting thread', lambda: len(hooked))
t('exception types', lambda: [u.exc_type.__name__ for u in hooked])
t('exception values', lambda: [str(u.exc_value) for u in hooked])
t('err_msg names the thread function', lambda: [
    u.err_msg == 'Exception ignored in thread started by %r' % f
    for u, f in zip(hooked, (raises_value_error, raises_key_error))])
t('object is None', lambda: [u.object for u in hooked])
t('exc_value is an instance of exc_type', lambda: [
    isinstance(u.exc_value, u.exc_type) for u in hooked])
t('the traceback starts at the thread function', lambda: [frames(u.exc_traceback) for u in hooked])
t('it is the exception\'s own', lambda: [u.exc_value.__traceback__ is u.exc_traceback for u in hooked])
t('the main thread carries on', lambda: 'yes')

EXPECTED = {
    '_thread.exit raises SystemExit()': "('SystemExit', ())",
    '_thread.exit_thread is there too': 'True',
    'a thread that calls _thread.exit() ran': 'True',
    'a thread that raises SystemExit ran': 'True',
    'a thread that raises ValueError reported': 'True',
    'a thread that raises KeyError reported': 'True',
    'each thread stopped where it raised': "['exit: before', 'SystemExit: before', 'ValueError: before', 'KeyError: before']",
    'the hook was called once per reporting thread': '2',
    'exception types': "['ValueError', 'KeyError']",
    'exception values': '[\'boom\', "\'k\'"]',
    'err_msg names the thread function': '[True, True]',
    'object is None': '[None, None]',
    'exc_value is an instance of exc_type': '[True, True]',
    'the traceback starts at the thread function': "[[('raises_value_error', 2)], [('raises_key_error', 2), ('fails', 1)]]",
    "it is the exception's own": '[True, True]',
    'the main thread carries on': "'yes'",
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
        sys.exit(0)
    for k in sorted(EXPECTED):
        actual = r[k]
        print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'DIFF', k, actual))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-4s %s is not in EXPECTED' % ('DIFF', extra))

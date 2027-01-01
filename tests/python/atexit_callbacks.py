"""Fixture: atexit's registry, and what _run_exitfuncs() does with it.

Grail kept the callbacks in the module, compared them by identity in
unregister(), and printed a failing callback's exception and raised it again.
CPython keeps them in the interpreter, compares with ==, and reports each
exception through sys.unraisablehook.  That they also run when a program ends
is checked by tests/scripts/test_grail_launcher.sh.
"""

import atexit
import sys

r = {}


def _error(call):
    try:
        return call()
    except TypeError as e:
        return str(e)


def _reports(run):
    """What sys.unraisablehook is given while run() runs, and run's answer."""
    seen = []

    def hook(u):
        seen.append((u.exc_type.__name__, str(u.exc_value), u.err_msg, u.object))

    old = sys.unraisablehook
    sys.unraisablehook = hook
    try:
        answer = run()
    finally:
        sys.unraisablehook = old
    return seen, answer


def order():
    calls = []

    def f(*args, **kwargs):
        calls.append((args, kwargs))

    atexit.register(f, 1, 2)
    atexit.register(f)
    atexit.register(f, 3, key="value")
    count = atexit._ncallbacks()
    answer = atexit._run_exitfuncs()
    return calls, count, answer, atexit._ncallbacks()


class _Named:
    """A callback whose repr is the same everywhere."""

    def __init__(self, action):
        self.action = action

    def __call__(self, *args):
        return self.action(*args)

    def __repr__(self):
        return "<named>"


def failures():
    calls = []

    def boom():
        raise ValueError("boom")

    atexit.register(calls.append, "ran")
    atexit.register(_Named(boom))
    atexit.register(_Named(sys.exit), 7)
    atexit.register(_Named(boom), "too many")
    seen, answer = _reports(atexit._run_exitfuncs)
    return [(s[0], s[2], s[3]) for s in seen], seen[1][1], seen[2][1], answer, calls


def registered_while_running():
    calls = []

    def f():
        calls.append("f")
        atexit.register(calls.append, "late")

    atexit.register(calls.append, "first")
    atexit.register(f)
    atexit._run_exitfuncs()
    left = atexit._ncallbacks()
    atexit._run_exitfuncs()
    return calls, left


def cleared_while_running():
    calls = []
    atexit.register(calls.append, "first")
    atexit.register(atexit._clear)
    atexit._run_exitfuncs()
    return calls


def bound_method():
    calls = []
    atexit.register(calls.append, 1)
    atexit.register(calls.append, 2)
    atexit.unregister(calls.append)
    return atexit._ncallbacks()


class _Equal:
    def __eq__(self, other):
        return True


def unregister_compares():
    for i in range(3):
        atexit.register(print, i)
    atexit.unregister(_Equal())
    return atexit._ncallbacks()


class _Failing:
    def __eq__(self, other):
        raise ValueError("no comparison")


def unregister_raises():
    atexit.register(print)
    try:
        atexit.unregister(_Failing())
    except ValueError as e:
        return str(e), atexit._ncallbacks()


def unregister_reenters():
    """The comparison unregisters a callback itself (CPython's #112127)."""
    out = []

    def f1():
        log.append(1)

    def f2():
        log.append(2)

    def f3():
        log.append(3)

    class Pred:
        def __eq__(self, other):
            nonlocal cnt
            cnt += 1
            if cnt == when:
                atexit.unregister(what)
            return other is f2

    for what in (f1, f2, f3):
        for when in range(1, 4):
            cnt = 0
            log = []
            for f in (f1, f2, f3):
                atexit.register(f)
            atexit.unregister(Pred())
            atexit._run_exitfuncs()
            out.append(log)
    return out


def two_instances():
    global atexit
    first = atexit
    saved = sys.modules.pop("atexit")
    try:
        import atexit as second
        calls = []
        first.register(calls.append, "first")
        second.register(calls.append, "second")
        counts = first._ncallbacks(), second._ncallbacks()
        first._run_exitfuncs()
        return second is first, counts, calls
    finally:
        sys.modules["atexit"] = saved


def decorator():
    @atexit.register
    def f():
        pass
    return f.__name__, atexit._ncallbacks()


CASES = [order, failures, registered_while_running, cleared_while_running,
         bound_method, unregister_compares, unregister_raises,
         unregister_reenters, two_instances, decorator]


def _run():
    # The callbacks registered so far are the process's own.  CPython's can
    # only be dropped, which test_atexit does too.
    for case in CASES:
        atexit._clear()
        try:
            r[case.__name__] = case()
        except BaseException as e:
            r[case.__name__] = f"{type(e).__name__}: {e}"
    atexit._clear()
    r["register()"] = _error(lambda: atexit.register())
    r["register(func=)"] = _error(lambda: atexit.register(func=print))
    r["register(1)"] = _error(lambda: atexit.register(1))
    r["unregister(unknown)"] = atexit.unregister(print)


_run()

EXPECTED = {
    'order': ([((3,), {'key': 'value'}), ((), {}), ((1, 2), {})], 3, None, 0),
    'failures': ([('TypeError',
                   'Exception ignored in atexit callback <named>',
                   None),
                  ('SystemExit',
                   'Exception ignored in atexit callback <named>',
                   None),
                  ('ValueError',
                   'Exception ignored in atexit callback <named>',
                   None)],
                 '7',
                 'boom',
                 None,
                 ['ran']),
    'registered_while_running': (['f', 'first'], 0),
    'cleared_while_running': ['first'],
    'bound_method': 0,
    'unregister_compares': 0,
    'unregister_raises': ('no comparison', 1),
    'unregister_reenters': [[3],
                            [3],
                            [3],
                            [3, 1],
                            [3, 1],
                            [3, 1],
                            [1],
                            [1],
                            [1]],
    'two_instances': (False, (2, 2), ['second', 'first']),
    'decorator': ('f', 1),
    'register()': 'register() takes at least 1 argument (0 given)',
    'register(func=)': 'register() takes at least 1 argument (0 given)',
    'register(1)': 'the first argument must be callable',
    'unregister(unknown)': None,
}

RESULTS = r


def mismatches():
    return ['%r: got %r, want %r' % (k, r.get(k, '<missing>'), EXPECTED.get(k))
            for k in sorted(set(r) | set(EXPECTED))
            if r.get(k, '<missing>') != EXPECTED.get(k)]


if __name__ == '__main__':
    for line in mismatches():
        print(line)
    print('%d checks, %d disagreeing' % (len(r), len(mismatches())))
    print('OK' if not mismatches() else 'FAIL')

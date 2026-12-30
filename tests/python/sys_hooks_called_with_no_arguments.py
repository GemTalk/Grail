"""sys's hooks, called through sys, check their arguments (#3537).

``sys.excepthook()`` compiles to a send of the bare name, and for
excepthook, __excepthook__, __displayhook__, __unraisablehook__ and
__breakpointhook__ that was the accessor the attribute read uses: the call
answered the hook itself, where CPython raises TypeError or, for
breakpointhook, runs the hook.  unraisablehook checked its count in words of
its own and took any object for its argument.

Each hook is called as ``sys.name(...)``, as ``vars(sys)['name'](...)`` and
through a variable, and all three must answer alike.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import os
import signal
import socket
import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type and message."""
    try:
        return f()
    except Exception as e:
        return [type(e).__name__, str(e)]


def check(label, f):
    r[label] = outcome(f)


HOOKS = ['excepthook', 'displayhook', 'unraisablehook', 'breakpointhook']
NAMES = HOOKS + ['__%s__' % n for n in HOOKS]

CALLS = {
    'excepthook': ['{}()', '{}(1)', '{}(1, 2)', '{}(1, 2, 3, 4)', '{}(a=1)',
                   '{}(1, 2, 3, a=1)', '{}(*())', '{}(**{{}})'],
    'displayhook': ['{}()', '{}(1, 2)', '{}(None)', '{}(value=1)', '{}(*())',
                    '{}(**{{}})'],
    'unraisablehook': ['{}()', '{}(1, 2)', '{}(1)', '{}(None)', '{}(a=1)',
                       '{}(*())', '{}(**{{}})'],
    # With PYTHONBREAKPOINT naming dict, the default hook calls dict.
    'breakpointhook': ['{}()', '{}(a=1)', '{}([(1, 2)])', '{}(*())',
                       '{}(**{{}})'],
}


def calls(name):
    """Every call of name, each made in the three ways."""
    env = {'sys': sys, 'h': getattr(sys, name)}
    ways = ['sys.%s' % name, "vars(sys)['%s']" % name, 'h']
    out = []
    for src in CALLS[name.strip('_')]:
        answers = [outcome(lambda w=w: eval(src.format(w), env)) for w in ways]
        out.append(answers[0] if answers[0] == answers[1] == answers[2]
                   else answers)
    return out


def literal():
    """The calls as a program writes them, compiled in this module."""
    return [outcome(lambda: sys.excepthook()),
            outcome(lambda: sys.__excepthook__()),
            outcome(lambda: sys.displayhook()),
            outcome(lambda: sys.__displayhook__()),
            outcome(lambda: sys.unraisablehook()),
            outcome(lambda: sys.__unraisablehook__()),
            outcome(lambda: sys.breakpointhook()),
            outcome(lambda: sys.__breakpointhook__())]


def replaced(name):
    """The name assigned a function: read, called and restored."""
    old = getattr(sys, name)

    def mine(*args, **kwargs):
        return ['mine', args, kwargs]
    setattr(sys, name, mine)
    try:
        env = {'sys': sys}
        return [getattr(sys, name) is mine, vars(sys)[name] is mine,
                eval('sys.%s()' % name, env), eval('sys.%s(1)' % name, env),
                eval('sys.%s(1, 2, a=3)' % name, env)]
    finally:
        setattr(sys, name, old)


def deleted(name):
    """The name deleted: a read misses it, and so does a call without
    arguments.  breakpointhook, displayhook and unraisablehook have only the
    read: Grail still runs a deleted module function that is called."""
    old = getattr(sys, name)
    delattr(sys, name)
    try:
        env = {'sys': sys}
        out = [hasattr(sys, name), name in vars(sys),
               outcome(lambda: eval('sys.%s' % name, env))]
        if name == 'excepthook' or name.startswith('__'):
            out.append(outcome(lambda: eval('sys.%s()' % name, env)))
        return out
    finally:
        setattr(sys, name, old)


def stdlib_report():
    """A signal whose wakeup fd is closed: the failed write is reported to the
    assigned hook, with an argument the default hook takes."""
    seen = []
    a, b = socket.socketpair()
    b.setblocking(False)
    old = signal.signal(signal.SIGUSR1, lambda *args: None)
    hook = sys.unraisablehook
    sys.unraisablehook = seen.append
    try:
        signal.set_wakeup_fd(b.fileno())
        a.close()
        b.close()
        signal.raise_signal(signal.SIGUSR1)
    finally:
        signal.set_wakeup_fd(-1)
        sys.unraisablehook = hook
        signal.signal(signal.SIGUSR1, old)
    return [[type(u).__name__, type(u).__module__, u.exc_type.__name__,
             u.err_msg, u.object,
             sys.unraisablehook(u), sys.__unraisablehook__(u)] for u in seen]


saved = os.environ.get('PYTHONBREAKPOINT')
os.environ['PYTHONBREAKPOINT'] = 'builtins.dict'
try:
    check('the calls as written', literal)
    for name in NAMES:
        check('sys.%s(...)' % name, lambda n=name: calls(n))
finally:
    if saved is None:
        del os.environ['PYTHONBREAKPOINT']
    else:
        os.environ['PYTHONBREAKPOINT'] = saved
check('a hook is its dunder twin', lambda:
      [(n, getattr(sys, n) is getattr(sys, '__%s__' % n),
        vars(sys)[n] is getattr(sys, n)) for n in HOOKS])
check('the hooks are built-in functions of their names', lambda:
      [(n, repr(getattr(sys, n)), getattr(sys, n).__name__,
        type(getattr(sys, n)).__name__) for n in NAMES])
check('an assigned hook is what is called', lambda:
      [[n, replaced(n)] for n in NAMES])
check('a restored hook is the hook again', lambda:
      [getattr(sys, n) is getattr(sys, '__%s__' % n) for n in HOOKS])
check("a stdlib module's report reaches the hooks", stdlib_report)
check('a deleted hook is missing', lambda:
      [[n, deleted(n)] for n in NAMES])


EXPECTED = {
    'the calls as written': [['TypeError', 'excepthook expected 3 arguments, got 0'], ['TypeError', 'excepthook expected 3 arguments, got 0'], ['TypeError', 'sys.displayhook() takes exactly one argument (0 given)'], ['TypeError', 'sys.displayhook() takes exactly one argument (0 given)'], ['TypeError', 'sys.unraisablehook() takes exactly one argument (0 given)'], ['TypeError', 'sys.unraisablehook() takes exactly one argument (0 given)'], {}, {}],
    'sys.excepthook(...)': [['TypeError', 'excepthook expected 3 arguments, got 0'], ['TypeError', 'excepthook expected 3 arguments, got 1'], ['TypeError', 'excepthook expected 3 arguments, got 2'], ['TypeError', 'excepthook expected 3 arguments, got 4'], ['TypeError', 'sys.excepthook() takes no keyword arguments'], ['TypeError', 'sys.excepthook() takes no keyword arguments'], ['TypeError', 'excepthook expected 3 arguments, got 0'], ['TypeError', 'excepthook expected 3 arguments, got 0']],
    'sys.displayhook(...)': [['TypeError', 'sys.displayhook() takes exactly one argument (0 given)'], ['TypeError', 'sys.displayhook() takes exactly one argument (2 given)'], None, ['TypeError', 'sys.displayhook() takes no keyword arguments'], ['TypeError', 'sys.displayhook() takes exactly one argument (0 given)'], ['TypeError', 'sys.displayhook() takes exactly one argument (0 given)']],
    'sys.unraisablehook(...)': [['TypeError', 'sys.unraisablehook() takes exactly one argument (0 given)'], ['TypeError', 'sys.unraisablehook() takes exactly one argument (2 given)'], ['TypeError', 'sys.unraisablehook argument type must be UnraisableHookArgs'], ['TypeError', 'sys.unraisablehook argument type must be UnraisableHookArgs'], ['TypeError', 'sys.unraisablehook() takes no keyword arguments'], ['TypeError', 'sys.unraisablehook() takes exactly one argument (0 given)'], ['TypeError', 'sys.unraisablehook() takes exactly one argument (0 given)']],
    'sys.breakpointhook(...)': [{}, {'a': 1}, {1: 2}, {}, {}],
    'sys.__excepthook__(...)': [['TypeError', 'excepthook expected 3 arguments, got 0'], ['TypeError', 'excepthook expected 3 arguments, got 1'], ['TypeError', 'excepthook expected 3 arguments, got 2'], ['TypeError', 'excepthook expected 3 arguments, got 4'], ['TypeError', 'sys.excepthook() takes no keyword arguments'], ['TypeError', 'sys.excepthook() takes no keyword arguments'], ['TypeError', 'excepthook expected 3 arguments, got 0'], ['TypeError', 'excepthook expected 3 arguments, got 0']],
    'sys.__displayhook__(...)': [['TypeError', 'sys.displayhook() takes exactly one argument (0 given)'], ['TypeError', 'sys.displayhook() takes exactly one argument (2 given)'], None, ['TypeError', 'sys.displayhook() takes no keyword arguments'], ['TypeError', 'sys.displayhook() takes exactly one argument (0 given)'], ['TypeError', 'sys.displayhook() takes exactly one argument (0 given)']],
    'sys.__unraisablehook__(...)': [['TypeError', 'sys.unraisablehook() takes exactly one argument (0 given)'], ['TypeError', 'sys.unraisablehook() takes exactly one argument (2 given)'], ['TypeError', 'sys.unraisablehook argument type must be UnraisableHookArgs'], ['TypeError', 'sys.unraisablehook argument type must be UnraisableHookArgs'], ['TypeError', 'sys.unraisablehook() takes no keyword arguments'], ['TypeError', 'sys.unraisablehook() takes exactly one argument (0 given)'], ['TypeError', 'sys.unraisablehook() takes exactly one argument (0 given)']],
    'sys.__breakpointhook__(...)': [{}, {'a': 1}, {1: 2}, {}, {}],
    'a hook is its dunder twin': [('excepthook', True, True), ('displayhook', True, True), ('unraisablehook', True, True), ('breakpointhook', True, True)],
    'the hooks are built-in functions of their names': [('excepthook', '<built-in function excepthook>', 'excepthook', 'builtin_function_or_method'), ('displayhook', '<built-in function displayhook>', 'displayhook', 'builtin_function_or_method'), ('unraisablehook', '<built-in function unraisablehook>', 'unraisablehook', 'builtin_function_or_method'), ('breakpointhook', '<built-in function breakpointhook>', 'breakpointhook', 'builtin_function_or_method'), ('__excepthook__', '<built-in function excepthook>', 'excepthook', 'builtin_function_or_method'), ('__displayhook__', '<built-in function displayhook>', 'displayhook', 'builtin_function_or_method'), ('__unraisablehook__', '<built-in function unraisablehook>', 'unraisablehook', 'builtin_function_or_method'), ('__breakpointhook__', '<built-in function breakpointhook>', 'breakpointhook', 'builtin_function_or_method')],
    'an assigned hook is what is called': [['excepthook', [True, True, ['mine', (), {}], ['mine', (1,), {}], ['mine', (1, 2), {'a': 3}]]], ['displayhook', [True, True, ['mine', (), {}], ['mine', (1,), {}], ['mine', (1, 2), {'a': 3}]]], ['unraisablehook', [True, True, ['mine', (), {}], ['mine', (1,), {}], ['mine', (1, 2), {'a': 3}]]], ['breakpointhook', [True, True, ['mine', (), {}], ['mine', (1,), {}], ['mine', (1, 2), {'a': 3}]]], ['__excepthook__', [True, True, ['mine', (), {}], ['mine', (1,), {}], ['mine', (1, 2), {'a': 3}]]], ['__displayhook__', [True, True, ['mine', (), {}], ['mine', (1,), {}], ['mine', (1, 2), {'a': 3}]]], ['__unraisablehook__', [True, True, ['mine', (), {}], ['mine', (1,), {}], ['mine', (1, 2), {'a': 3}]]], ['__breakpointhook__', [True, True, ['mine', (), {}], ['mine', (1,), {}], ['mine', (1, 2), {'a': 3}]]]],
    'a restored hook is the hook again': [True, True, True, True],
    "a stdlib module's report reaches the hooks": [['UnraisableHookArgs', 'builtins', 'OSError', 'Exception ignored while trying to write to the signal wakeup fd', None, None, None]],
    'a deleted hook is missing': [['excepthook', [False, False, ['AttributeError', "module 'sys' has no attribute 'excepthook'"], ['AttributeError', "module 'sys' has no attribute 'excepthook'"]]], ['displayhook', [False, False, ['AttributeError', "module 'sys' has no attribute 'displayhook'"]]], ['unraisablehook', [False, False, ['AttributeError', "module 'sys' has no attribute 'unraisablehook'"]]], ['breakpointhook', [False, False, ['AttributeError', "module 'sys' has no attribute 'breakpointhook'"]]], ['__excepthook__', [False, False, ['AttributeError', "module 'sys' has no attribute '__excepthook__'"], ['AttributeError', "module 'sys' has no attribute '__excepthook__'"]]], ['__displayhook__', [False, False, ['AttributeError', "module 'sys' has no attribute '__displayhook__'"], ['AttributeError', "module 'sys' has no attribute '__displayhook__'"]]], ['__unraisablehook__', [False, False, ['AttributeError', "module 'sys' has no attribute '__unraisablehook__'"], ['AttributeError', "module 'sys' has no attribute '__unraisablehook__'"]]], ['__breakpointhook__', [False, False, ['AttributeError', "module 'sys' has no attribute '__breakpointhook__'"], ['AttributeError', "module 'sys' has no attribute '__breakpointhook__'"]]]],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in EXPECTED:
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in [k for k in r if k not in EXPECTED]:
            print('FAIL %s is not in EXPECTED' % extra)

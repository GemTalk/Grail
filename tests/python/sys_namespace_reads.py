"""Every name in sys's namespace can be read through vars(sys) (#3111).

sys is written in Smalltalk, and keeps some attributes as dictionary entries
behind one-line accessors.  ``getsizeof`` had an accessor and no entry.  The
attribute read never reached the accessor, so ``sys.getsizeof`` worked, but a
read through the namespace -- ``vars(sys)['getsizeof']``, ``.get``,
``.values()``, ``.items()`` -- runs the accessor, and the missing key ended
the program with an error no ``except`` caught.  So did any walk over the
namespaces of the loaded modules, once it met sys.

audit, getrefcount and call_tracing are kept the same way.  Each has an
accessor of its name beside the namespace value, so a call of that value with
no arguments answered the function itself, where CPython raises TypeError.
The rows call all four with CPython's argument errors, both as
``sys.name(...)`` and as ``vars(sys)['name'](...)``.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys
import types

r = {}


def outcome(f):
    """f's answer, or its exception's type and message."""
    try:
        return f()
    except Exception as e:
        return [type(e).__name__, str(e)]


def check(label, f):
    r[label] = outcome(f)


class NoSize:
    def __sizeof__(self):
        raise TypeError('no size')


def kind(v):
    """An int's type stands for it: sizes and reference counts differ."""
    return 'int' if type(v) is int else v


def calls(template, sources):
    """Each call in sources, the function written as template, evaluated."""
    env = {'sys': sys, 'NoSize': NoSize}
    return [outcome(lambda src=src: kind(eval(src.format(template), env)))
            for src in sources]


FUNCTIONS = ['audit', 'call_tracing', 'getrefcount', 'getsizeof']

CALLS = {
    'getsizeof': [
        '{}()', '{}([])', '{}([], 3)', '{}(object=[])', '{}([], default=3)',
        '{}(object=[], default=3)', '{}(NoSize(), 7)', '{}(NoSize(), default=7)',
        '{}(NoSize())', '{}(1, 2, 3)', '{}(x=1)', '{}(default=3)', '{}(1, x=1)',
        '{}([], object=1)', '{}(1, 2, default=3)',
        '{}(object=[], default=3, x=1)', '{}(object=[], x=1)',
        '{}(1, **{{"x": 1, "y": 2}})'],
    'getrefcount': [
        '{}()', '{}(object())', '{}(1, 2)', '{}(x=1)', '{}(object=1)',
        '{}(1, x=1)'],
    'call_tracing': [
        '{}()', '{}(len)', '{}(len, ([],))', '{}(divmod, (7, 2))',
        '{}(len, [1])', '{}(len, ([],), 3)', '{}(func=len, args=([],))',
        '{}(len, ([],), x=1)'],
    'audit': [
        '{}()', '{}(1)', '{}("e")', '{}("e", 1, 2)', '{}("e", x=1)',
        '{}(event="e")'],
}


def unreadable_namespaces():
    """The loaded modules whose namespace items() cannot list."""
    bad = []
    for name, m in list(sys.modules.items()):
        if isinstance(m, types.ModuleType):
            try:
                list(vars(m).items())
            except Exception:
                bad.append(name)
    return bad


check('values() reads every name', lambda:
      len(list(vars(sys).values())) == len(vars(sys)))
check('items() lists every name', lambda:
      [k for k, v in vars(sys).items()] == list(vars(sys)))
check("vars(sys)['getsizeof'] is sys.getsizeof", lambda:
      vars(sys)['getsizeof'] is sys.getsizeof)
check("vars(sys).get('getsizeof') is sys.getsizeof", lambda:
      vars(sys).get('getsizeof') is sys.getsizeof)
check('dict(vars(sys)) and vars(sys).copy() hold it', lambda:
      [dict(vars(sys))['getsizeof'] is sys.getsizeof,
       vars(sys).copy()['getsizeof'] is sys.getsizeof])
check('the namespace values are the built-in functions', lambda:
      [[n, repr(vars(sys)[n]), type(vars(sys)[n]).__name__,
        vars(sys)[n] is getattr(sys, n)] for n in FUNCTIONS])
check("a walk over every loaded module's namespace", unreadable_namespaces)
for name in FUNCTIONS:
    for template in ('sys.%s' % name, "vars(sys)['%s']" % name):
        check(template + '(...)', lambda t=template, n=name: calls(t, CALLS[n]))


EXPECTED = {
    'values() reads every name': True,
    'items() lists every name': True,
    "vars(sys)['getsizeof'] is sys.getsizeof": True,
    "vars(sys).get('getsizeof') is sys.getsizeof": True,
    'dict(vars(sys)) and vars(sys).copy() hold it': [True, True],
    'the namespace values are the built-in functions': [['audit', '<built-in function audit>', 'builtin_function_or_method', True], ['call_tracing', '<built-in function call_tracing>', 'builtin_function_or_method', True], ['getrefcount', '<built-in function getrefcount>', 'builtin_function_or_method', True], ['getsizeof', '<built-in function getsizeof>', 'builtin_function_or_method', True]],
    "a walk over every loaded module's namespace": [],
    'sys.audit(...)': [['TypeError', 'audit expected at least 1 argument, got 0'], ['TypeError', 'audit() argument 1 must be str, not int'], None, None, ['TypeError', 'sys.audit() takes no keyword arguments'], ['TypeError', 'sys.audit() takes no keyword arguments']],
    "vars(sys)['audit'](...)": [['TypeError', 'audit expected at least 1 argument, got 0'], ['TypeError', 'audit() argument 1 must be str, not int'], None, None, ['TypeError', 'sys.audit() takes no keyword arguments'], ['TypeError', 'sys.audit() takes no keyword arguments']],
    'sys.call_tracing(...)': [['TypeError', 'call_tracing expected 2 arguments, got 0'], ['TypeError', 'call_tracing expected 2 arguments, got 1'], 'int', (3, 1), ['TypeError', 'call_tracing() argument 2 must be tuple, not list'], ['TypeError', 'call_tracing expected 2 arguments, got 3'], ['TypeError', 'sys.call_tracing() takes no keyword arguments'], ['TypeError', 'sys.call_tracing() takes no keyword arguments']],
    "vars(sys)['call_tracing'](...)": [['TypeError', 'call_tracing expected 2 arguments, got 0'], ['TypeError', 'call_tracing expected 2 arguments, got 1'], 'int', (3, 1), ['TypeError', 'call_tracing() argument 2 must be tuple, not list'], ['TypeError', 'call_tracing expected 2 arguments, got 3'], ['TypeError', 'sys.call_tracing() takes no keyword arguments'], ['TypeError', 'sys.call_tracing() takes no keyword arguments']],
    'sys.getrefcount(...)': [['TypeError', 'sys.getrefcount() takes exactly one argument (0 given)'], 'int', ['TypeError', 'sys.getrefcount() takes exactly one argument (2 given)'], ['TypeError', 'sys.getrefcount() takes no keyword arguments'], ['TypeError', 'sys.getrefcount() takes no keyword arguments'], ['TypeError', 'sys.getrefcount() takes no keyword arguments']],
    "vars(sys)['getrefcount'](...)": [['TypeError', 'sys.getrefcount() takes exactly one argument (0 given)'], 'int', ['TypeError', 'sys.getrefcount() takes exactly one argument (2 given)'], ['TypeError', 'sys.getrefcount() takes no keyword arguments'], ['TypeError', 'sys.getrefcount() takes no keyword arguments'], ['TypeError', 'sys.getrefcount() takes no keyword arguments']],
    'sys.getsizeof(...)': [['TypeError', "getsizeof() missing required argument 'object' (pos 1)"], 'int', 'int', 'int', 'int', 'int', 'int', 'int', ['TypeError', 'no size'], ['TypeError', 'getsizeof() takes at most 2 arguments (3 given)'], ['TypeError', "getsizeof() missing required argument 'object' (pos 1)"], ['TypeError', "getsizeof() missing required argument 'object' (pos 1)"], ['TypeError', "getsizeof() got an unexpected keyword argument 'x'"], ['TypeError', "argument for getsizeof() given by name ('object') and position (1)"], ['TypeError', 'getsizeof() takes at most 2 arguments (3 given)'], ['TypeError', 'getsizeof() takes at most 2 keyword arguments (3 given)'], ['TypeError', "getsizeof() got an unexpected keyword argument 'x'"], ['TypeError', 'getsizeof() takes at most 2 arguments (3 given)']],
    "vars(sys)['getsizeof'](...)": [['TypeError', "getsizeof() missing required argument 'object' (pos 1)"], 'int', 'int', 'int', 'int', 'int', 'int', 'int', ['TypeError', 'no size'], ['TypeError', 'getsizeof() takes at most 2 arguments (3 given)'], ['TypeError', "getsizeof() missing required argument 'object' (pos 1)"], ['TypeError', "getsizeof() missing required argument 'object' (pos 1)"], ['TypeError', "getsizeof() got an unexpected keyword argument 'x'"], ['TypeError', "argument for getsizeof() given by name ('object') and position (1)"], ['TypeError', 'getsizeof() takes at most 2 arguments (3 given)'], ['TypeError', 'getsizeof() takes at most 2 keyword arguments (3 given)'], ['TypeError', "getsizeof() got an unexpected keyword argument 'x'"], ['TypeError', 'getsizeof() takes at most 2 arguments (3 given)']],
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

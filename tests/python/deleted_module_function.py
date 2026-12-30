"""A function deleted from a module is not there to call (#3567).

``del os.getcwd; os.getcwd()`` answered the directory: a call through a module
compiles to a send of the function's method, which a delete leaves in place,
though a read of the name already raised AttributeError.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import json
import math
import operator
import os
import shutil
import sys
import textwrap
import time
import warnings

r = {}


def outcome(f):
    """The type of f's answer, or its exception's type and message."""
    try:
        return type(f()).__name__
    except Exception as e:
        return [type(e).__name__, str(e)]


def check(label, f):
    try:
        r[label] = f()
    except Exception as e:
        r[label] = [type(e).__name__, str(e)]


def life(module, name, call, handle_call):
    """What call answers as the function is deleted, assigned, deleted again
    and put back; and what a function taken before the delete answers."""
    original = getattr(module, name)
    seen = []
    try:
        delattr(module, name)
        seen.append(outcome(call))
        seen.append(outcome(lambda: handle_call(original)))
        setattr(module, name, lambda *a, **k: ['assigned'])
        seen.append(outcome(call))
        delattr(module, name)
        seen.append(outcome(call))
    finally:
        setattr(module, name, original)
    seen.append(outcome(call))
    return seen


check('os.getcwd', lambda: life(os, 'getcwd', lambda: os.getcwd(), lambda f: f()))
check('os.listdir', lambda: life(
    os, 'listdir', lambda: os.listdir('/'), lambda f: f('/')))
check('os.getenv', lambda: life(
    os, 'getenv', lambda: os.getenv('NO_SUCH', 'd'), lambda f: f('NO_SUCH', 'd')))
check('math.sqrt', lambda: life(math, 'sqrt', lambda: math.sqrt(4), lambda f: f(4)))
check('time.time', lambda: life(time, 'time', lambda: time.time(), lambda f: f()))
check('sys.getsizeof', lambda: life(
    sys, 'getsizeof', lambda: sys.getsizeof(1), lambda f: f(1)))
check('sys.intern', lambda: life(
    sys, 'intern', lambda: sys.intern('a'), lambda f: f('a')))
check('json.dumps with a keyword', lambda: life(
    json, 'dumps', lambda: json.dumps([1], indent=1), lambda f: f([1], indent=1)))
check('operator.add', lambda: life(
    operator, 'add', lambda: operator.add(1, 2), lambda f: f(1, 2)))
check('shutil.which', lambda: life(
    shutil, 'which', lambda: shutil.which('sh'), lambda f: f('sh')))
check('textwrap.dedent', lambda: life(
    textwrap, 'dedent', lambda: textwrap.dedent('a'), lambda f: f('a')))


class Holder:
    module = os


def through_an_attribute():
    return life(os, 'getpid', lambda: Holder().module.getpid(), lambda f: f())


check('through an attribute', through_an_attribute)


def open_without_fspath():
    """open() does not look os.fspath up."""
    original = os.fspath
    del os.fspath
    try:
        with open(__file__) as f:
            return [f.readline() != '', outcome(lambda: os.fspath('a'))]
    finally:
        os.fspath = original


check('open() without os.fspath', open_without_fspath)


def abspath_without_getcwd():
    """posixpath.abspath() does look os.getcwd up."""
    original = os.getcwd
    del os.getcwd
    try:
        return outcome(lambda: os.path.abspath('a'))
    finally:
        os.getcwd = original


check('abspath() without os.getcwd', abspath_without_getcwd)

me = sys.modules[__name__]


def mine(a, b=2):
    return a + b


def calls_mine():
    return mine(1)


def len(x):
    return 'mine'


def calls_len():
    return len('abc')


# The type alone: while this file is being imported, the message says that the
# module is partially initialized.
check('a function of this module', lambda: [
    x[0] if type(x) is list else x
    for x in life(me, 'mine', lambda: me.mine(1), lambda f: f(1))])
check('called by its bare name', lambda: life(
    me, 'mine', calls_mine, lambda f: f(1, b=3)))
check('the builtin of its name', lambda: life(
    me, 'len', calls_len, lambda f: f('abc')))


def by_the_module_getattr():
    global __getattr__
    original = me.mine
    del me.mine

    def __getattr__(name):
        if name == 'mine':
            return lambda *a, **k: ['from __getattr__', a, k]
        raise AttributeError(name)
    try:
        return me.mine(1, b=3)
    finally:
        del __getattr__
        me.mine = original


check("the module's __getattr__", by_the_module_getattr)


def through_the_dict(module, name, call, delete):
    """The same for a delete through vars(module)."""
    d = vars(module)
    original = d[name]
    try:
        delete(d)
        return [outcome(call), name in d, hasattr(module, name), name in dir(module),
                outcome(lambda: delete(d)), outcome(lambda: delattr(module, name))]
    finally:
        d[name] = original
        assert name in d and name in dir(module) and call() is not None


check('del vars(os)[name]', lambda: through_the_dict(
    os, 'getpid', lambda: os.getpid(), lambda d: d.__delitem__('getpid')))
check('vars(math).pop(name)', lambda: through_the_dict(
    math, 'cos', lambda: math.cos(0.0), lambda d: d.pop('cos')))
check('vars(textwrap).pop(name)', lambda: through_the_dict(
    textwrap, 'indent', lambda: textwrap.indent('a', ' '), lambda d: d.pop('indent')))
check('a value', lambda: through_the_dict(
    math, 'pi', lambda: math.pi, lambda d: d.__delitem__('pi')))


def never_read():
    """A function popped before anything read it."""
    popped = vars(math).pop('sin')
    try:
        return [outcome(lambda: math.sin(0.0)), popped(0.0)]
    finally:
        math.sin = popped


check('never read before', never_read)


def deleted_twice():
    original = math.tan
    del math.tan
    try:
        return outcome(lambda: delattr(math, 'tan'))
    finally:
        math.tan = original


check('deleted twice', deleted_twice)


def value_the_runtime_reads():
    """warn_explicit() goes on reading defaultaction after the name is gone."""
    original = warnings.defaultaction
    with warnings.catch_warnings(record=True) as log:
        warnings.resetwarnings()
        del warnings.defaultaction
        try:
            warnings.warn_explicit('one', UserWarning, 'f.py', 1)
            warnings.warn_explicit('two', UserWarning, 'f.py', 2)
        finally:
            warnings.defaultaction = original
        return [str(w.message) for w in log]


check('a value the runtime reads', value_the_runtime_reads)


EXPECTED = {
    'os.getcwd': [['AttributeError', "module 'os' has no attribute 'getcwd'"], 'str', 'list', ['AttributeError', "module 'os' has no attribute 'getcwd'"], 'str'],
    'os.listdir': [['AttributeError', "module 'os' has no attribute 'listdir'"], 'list', 'list', ['AttributeError', "module 'os' has no attribute 'listdir'"], 'list'],
    'os.getenv': [['AttributeError', "module 'os' has no attribute 'getenv'"], 'str', 'list', ['AttributeError', "module 'os' has no attribute 'getenv'"], 'str'],
    'math.sqrt': [['AttributeError', "module 'math' has no attribute 'sqrt'"], 'float', 'list', ['AttributeError', "module 'math' has no attribute 'sqrt'"], 'float'],
    'time.time': [['AttributeError', "module 'time' has no attribute 'time'"], 'float', 'list', ['AttributeError', "module 'time' has no attribute 'time'"], 'float'],
    'sys.getsizeof': [['AttributeError', "module 'sys' has no attribute 'getsizeof'"], 'int', 'list', ['AttributeError', "module 'sys' has no attribute 'getsizeof'"], 'int'],
    'sys.intern': [['AttributeError', "module 'sys' has no attribute 'intern'"], 'str', 'list', ['AttributeError', "module 'sys' has no attribute 'intern'"], 'str'],
    'json.dumps with a keyword': [['AttributeError', "module 'json' has no attribute 'dumps'"], 'str', 'list', ['AttributeError', "module 'json' has no attribute 'dumps'"], 'str'],
    'operator.add': [['AttributeError', "module 'operator' has no attribute 'add'"], 'int', 'list', ['AttributeError', "module 'operator' has no attribute 'add'"], 'int'],
    'shutil.which': [['AttributeError', "module 'shutil' has no attribute 'which'"], 'str', 'list', ['AttributeError', "module 'shutil' has no attribute 'which'"], 'str'],
    'textwrap.dedent': [['AttributeError', "module 'textwrap' has no attribute 'dedent'"], 'str', 'list', ['AttributeError', "module 'textwrap' has no attribute 'dedent'"], 'str'],
    'through an attribute': [['AttributeError', "module 'os' has no attribute 'getpid'"], 'int', 'list', ['AttributeError', "module 'os' has no attribute 'getpid'"], 'int'],
    'open() without os.fspath': [True, ['AttributeError', "module 'os' has no attribute 'fspath'"]],
    'abspath() without os.getcwd': ['AttributeError', "module 'os' has no attribute 'getcwd'"],
    'a function of this module': ['AttributeError', 'int', 'list', 'AttributeError', 'int'],
    'called by its bare name': [['NameError', "name 'mine' is not defined"], 'int', 'list', ['NameError', "name 'mine' is not defined"], 'int'],
    'the builtin of its name': ['int', 'str', 'list', 'int', 'str'],
    "the module's __getattr__": ['from __getattr__', (1,), {'b': 3}],
    'del vars(os)[name]': [['AttributeError', "module 'os' has no attribute 'getpid'"], False, False, False, ['KeyError', "'getpid'"], ['AttributeError', "'module' object has no attribute 'getpid'"]],
    'vars(math).pop(name)': [['AttributeError', "module 'math' has no attribute 'cos'"], False, False, False, ['KeyError', "'cos'"], ['AttributeError', "'module' object has no attribute 'cos'"]],
    'vars(textwrap).pop(name)': [['AttributeError', "module 'textwrap' has no attribute 'indent'"], False, False, False, ['KeyError', "'indent'"], ['AttributeError', "'module' object has no attribute 'indent'"]],
    'a value': [['AttributeError', "module 'math' has no attribute 'pi'"], False, False, False, ['KeyError', "'pi'"], ['AttributeError', "'module' object has no attribute 'pi'"]],
    'never read before': [['AttributeError', "module 'math' has no attribute 'sin'"], 0.0],
    'deleted twice': ['AttributeError', "'module' object has no attribute 'tan'"],
    'a value the runtime reads': ['one', 'two'],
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

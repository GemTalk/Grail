"""A module's ``def __getattr__'' (PEP 562) is no hook until it has run, as in
CPython (#4040).

Before this fixture a missing name read from a module above that def raised
NameError: name '__getattr__' is not defined.  CPython's asyncio/__init__.py
has that shape: its submodules import one another, through the package, while
it is still at its own imports.

The modules are written to a temporary directory, and EXPECTED is CPython
3.14's output, printed by ``--emit``; mismatches() is what
ModuleGetattrBeforeDefTestCase asserts is empty.
"""

import importlib
import os
import shutil
import sys
import tempfile

r = {}

FILES = {
    # Reads itself above and below its hook.
    'mgbd_self': '''
import sys
me = sys.modules[__name__]
SEEN = []


def look(name):
    try:
        return getattr(me, name)
    except Exception as e:
        return type(e).__name__


def answers():
    return [hasattr(me, 'missing'), getattr(me, 'missing', 'default'),
            look('missing'), hasattr(me, '__getattr__'), hasattr(me, '__path__')]


SEEN.append(answers())


def __getattr__(name):
    if name == 'missing':
        return 'from the hook'
    raise AttributeError(name)


SEEN.append(answers())
''',
    # A package whose submodules import each other above its hook.
    'mgbd_pkg/__init__': '''
from .a import *


def __getattr__(name):
    if name == 'lazy':
        return 'lazy value'
    raise AttributeError('no ' + name)
''',
    'mgbd_pkg/a': '''
from . import b
A = 1
''',
    'mgbd_pkg/b': '''
from . import a
import mgbd_pkg
HALF = hasattr(mgbd_pkg, 'lazy')
SAME = a is __import__('sys').modules['mgbd_pkg.a']


def missing():
    try:
        from . import nothing
    except ImportError as e:
        return type(e).__name__


MISSING = missing()
''',
    # The hook is data first, then a def replaces it.
    'mgbd_data': '''
import sys
me = sys.modules[__name__]
__getattr__ = lambda name: 'data ' + name
FIRST = me.x


def other():
    return me.x


SECOND = other()
globals()['__getattr__'] = lambda name: 'stored ' + name
THIRD = me.x
''',
    # No hook runs: the def is in a branch that is not taken.
    'mgbd_never': '''
if not __name__:
    def __getattr__(name):
        return 'never'
''',
}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


def load(name):
    return importlib.import_module(name)


def outcome(thunk):
    try:
        return thunk()
    except Exception as e:
        return type(e).__name__


_dir = tempfile.mkdtemp()
sys.path.insert(0, _dir)
try:
    os.mkdir(os.path.join(_dir, 'mgbd_pkg'))
    for _name, _text in FILES.items():
        with open(os.path.join(_dir, _name + '.py'), 'w') as _f:
            _f.write(_text)
    importlib.invalidate_caches()

    t('a module that reads itself above the def', lambda: load('mgbd_self').SEEN[0])
    t('and below it', lambda: load('mgbd_self').SEEN[1])
    t('a package whose submodules import each other', lambda: (
        load('mgbd_pkg').A, load('mgbd_pkg').b.SAME, load('mgbd_pkg').b.HALF,
        load('mgbd_pkg').b.MISSING))
    t('its hook, once bound', lambda: (
        load('mgbd_pkg').lazy, outcome(lambda: load('mgbd_pkg').eager)))
    t('a hook that is data', lambda: (
        load('mgbd_data').FIRST, load('mgbd_data').SECOND, load('mgbd_data').THIRD))
    t('a def that never runs', lambda: (
        outcome(lambda: load('mgbd_never').x), hasattr(load('mgbd_never'), 'x')))
finally:
    sys.path.remove(_dir)
    shutil.rmtree(_dir)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'a def that never runs': "('AttributeError', False)",
    'a hook that is data': "('data x', 'data x', 'stored x')",
    'a module that reads itself above the def': "[False, 'default', 'AttributeError', False, False]",
    'a package whose submodules import each other': "(1, True, False, 'ImportError')",
    'and below it': "[True, 'from the hook', 'from the hook', True, False]",
    'its hook, once bound': "('lazy value', 'AttributeError')",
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

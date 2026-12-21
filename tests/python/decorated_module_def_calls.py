"""A decorated module-level function runs decorated however it is called.

``@deco def f`` at module level rebinds f to deco(f).  With Grail's direct
calls, ``mod.f(x)`` from another module compiled to a send of f's selector to
the module, which ran the undecorated def: a @contextmanager helper answered
a bare generator, and every wrapper was skipped -- only through the module
attribute, and only with positional arguments (#2870).

The checks import a throwaway module and call its decorated functions every
way a caller can: through the module with 0-3 positional arguments or a
keyword, after ``from ... import``, from inside the module, through getattr
and a local alias; with stacked decorators, a decorator that returns the
original function, lru_cache, a callable object, a recursive function, and a
later monkeypatch.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import os
import sys
import tempfile
import importlib

EXPECTED = {
    'zero_args': ('wrapped', 0),
    'one_positional': ('wrapped', 1),
    'two_positional': ('wrapped', 3),
    'three_positional': ('wrapped', 6),
    'keyword': ('wrapped', 1),
    'from_import': (('wrapped', 1), ('wrapped', 3)),
    'inside_the_module': ('wrapped', 2),
    'getattr': ('wrapped', 1),
    'local_alias': ('wrapped', 1),
    'contextmanager_type': '_GeneratorContextManager',
    'contextmanager_with': 50,
    'stacked': ('wrapped', ('inner', 1)),
    'returns_the_original': (2, 'yes'),
    'lru_cache': (16, 16, ['cached']),
    'callable_object': ('box', 7),
    'recursion_through_the_wrapper':
        ['countdown', 'countdown', 'countdown', 'countdown'],
    'monkeypatched_later': (('wrapped', 1), ('patched', 1)),
    'decorator_returns_a_non_callable':
        "TypeError: 'int' object is not callable",
    'undecorated': 1,
    'wrapped_name': ('one', 3),
}

_SOURCE = '''
import contextlib
import functools

CALLS = []

def deco(f):
    @functools.wraps(f)
    def wrapper(*a, **k):
        return ('wrapped', f(*a, **k))
    return wrapper

def inner_deco(f):
    @functools.wraps(f)
    def wrapper(*a, **k):
        return ('inner', f(*a, **k))
    return wrapper

def tag(f):
    f.tag = 'yes'
    return f

def counting(f):
    @functools.wraps(f)
    def wrapper(*a, **k):
        CALLS.append(f.__name__)
        return f(*a, **k)
    return wrapper

class Box:
    def __init__(self, f):
        self.f = f
    def __call__(self, *a):
        return ('box', self.f(*a))

@deco
def zero():
    return 0

@deco
def one(x):
    return x

@deco
def two(a, b):
    return a + b

@deco
def three(a, b, c):
    return a + b + c

@contextlib.contextmanager
def cm(x):
    yield x * 10

@deco
@inner_deco
def stacked(x):
    return x

@tag
def tagged(x):
    return x + 1

@functools.lru_cache(maxsize=None)
def cached(x):
    CALLS.append('cached')
    return x * x

@Box
def boxed(x):
    return x

@counting
def countdown(n):
    return 0 if n == 0 else countdown(n - 1)

@deco
def patched_later(x):
    return x

@(lambda f: 42)
def not_callable(x):
    return x

def undecorated(x):
    return x

def inside():
    return one(2)
'''

_MODNAME = 'grail_decorated_defs_2870'
_ROOT = None


def _mod():
    global _ROOT
    if _MODNAME in sys.modules:
        return sys.modules[_MODNAME]
    _ROOT = tempfile.mkdtemp()
    with open(os.path.join(_ROOT, _MODNAME + '.py'), 'w') as f:
        f.write(_SOURCE)
    sys.path.insert(0, _ROOT)
    try:
        return importlib.import_module(_MODNAME)
    finally:
        sys.path.remove(_ROOT)


def _from_import():
    ns = {}
    exec('from %s import one, two\nr = (one(1), two(1, 2))' % _MODNAME, ns)
    return ns['r']


def _with_cm():
    with _mod().cm(5) as v:
        return v


def _cached():
    m = _mod()
    m.cached.cache_clear()
    del m.CALLS[:]
    return m.cached(4), m.cached(4), list(m.CALLS)


def _countdown():
    m = _mod()
    del m.CALLS[:]
    m.countdown(3)
    return list(m.CALLS)


def _patched_later():
    m = _mod()
    original = m.patched_later
    before = m.patched_later(1)
    m.patched_later = lambda x: ('patched', x)
    try:
        return before, m.patched_later(1)
    finally:
        m.patched_later = original


def _not_callable():
    m = _mod()
    try:
        return m.not_callable(1)
    except TypeError as exc:
        return 'TypeError: %s' % exc


CHECKS = [
    ('zero_args', lambda: _mod().zero()),
    ('one_positional', lambda: _mod().one(1)),
    ('two_positional', lambda: _mod().two(1, 2)),
    ('three_positional', lambda: _mod().three(1, 2, 3)),
    ('keyword', lambda: _mod().one(x=1)),
    ('from_import', _from_import),
    ('inside_the_module', lambda: _mod().inside()),
    ('getattr', lambda: getattr(_mod(), 'one')(1)),
    ('local_alias', lambda: (lambda f: f(1))(_mod().one)),
    ('contextmanager_type', lambda: type(_mod().cm(1)).__name__),
    ('contextmanager_with', _with_cm),
    ('stacked', lambda: _mod().stacked(1)),
    ('returns_the_original', lambda: (_mod().tagged(1), _mod().tagged.tag)),
    ('lru_cache', _cached),
    ('callable_object', lambda: _mod().boxed(7)),
    ('recursion_through_the_wrapper', _countdown),
    ('monkeypatched_later', _patched_later),
    ('decorator_returns_a_non_callable', _not_callable),
    ('undecorated', lambda: _mod().undecorated(1)),
    ('wrapped_name', lambda: (_mod().one.__name__, _mod().one.__wrapped__(3))),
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
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

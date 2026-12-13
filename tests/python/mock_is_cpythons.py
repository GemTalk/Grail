"""Fixture: ``mock`` is CPython's unittest.mock, and what it needs from Grail.

Grail ran a mock of its own, a subset of unittest.mock: no spec, magic methods
that read back as methods rather than recording child mocks, and its own
module arrangement.  It now runs CPython 3.14's mock.py unchanged, which took
two runtime fixes, checked first:

* an instance of a Python class over a kernel base (``class T(tuple)``) is
  callable when its class defines or assigns ``__call__`` -- such an instance
  is no PythonInstance, so it never reached the __call__ dispatch, and
  ``mock.call`` is a tuple subclass with __call__;
* iter() accepts an iterator whose ``__next__`` is a descriptor stored on the
  class, as CPython's tp_iternext slot does -- a MagicMock's magic methods
  are descriptors on its private class.

Then the mock behaviour test_types' test_duck_gen leans on: a spec'd MagicMock
reports the spec as its __class__, refuses names the spec lacks, and records
its magic methods as child mocks.

Every EXPECTED check holds under CPython 3.14, which is what makes it
evidence.
"""

import collections.abc
import sys
from unittest import mock

r = {}


def _try(thunk):
    try:
        return ('ok', thunk())
    except BaseException as e:
        return (type(e).__name__, str(e))


class CallableTuple(tuple):
    def __call__(self, *args, **kwargs):
        return ('tuple', args, kwargs)


class CallableList(list):
    __call__ = lambda self, *args: ('list', args)


class PlainTuple(tuple):
    pass


r['a tuple subclass with __call__ is callable'] = _try(
    lambda: CallableTuple((1,))(2, x=3))
r['a list subclass with an assigned __call__ is callable'] = _try(
    lambda: CallableList()(5))
r['a tuple subclass without __call__ is not'] = _try(lambda: PlainTuple()())


class Next:
    """A descriptor answering the bound __next__, the shape MagicMock's
    MagicProxy has."""
    def __get__(self, it, owner):
        def step():
            it.n += 1
            if it.n > 2:
                raise StopIteration
            return it.n
        return step


class ClassAttrIterator:
    __next__ = Next()

    def __init__(self):
        self.n = 0

    def __iter__(self):
        return self


class Answers:
    def __iter__(self):
        return ClassAttrIterator()


r['iter() takes a descriptor __next__'] = _try(lambda: list(Answers()))


class GenLike:
    def send(self, value): pass
    def throw(self, *args): pass
    def close(self): pass
    def __iter__(self): pass
    def __next__(self): pass


def _spec():
    gen = mock.MagicMock(GenLike)
    gen.__iter__ = lambda g: g
    try:
        gen.gi_running
        missing = 'no AttributeError'
    except AttributeError:
        missing = 'AttributeError'
    next(gen)
    gen.__next__.assert_called_once_with()
    return (gen.__class__ is GenLike, isinstance(gen, GenLike),
            isinstance(gen, collections.abc.Generator), iter(gen) is gen, missing)


r['a spec sets __class__ and refuses missing names'] = _try(_spec)


def _magic():
    m = mock.MagicMock()
    m.__enter__.return_value = 'entered'
    m.__getitem__.side_effect = lambda k: k * 2
    with m as v:
        pass
    return (v, m[21], m.__getitem__.call_args == mock.call(21), len(m), list(m))


r['magic methods are configurable child mocks'] = _try(_magic)


def _calls():
    m = mock.Mock()
    m(1, x=2)
    m.child.method('a')
    return (m.call_args == mock.call(1, x=2),
            m.mock_calls == [mock.call(1, x=2), mock.call.child.method('a')],
            repr(mock.call(1, x=2)))


r['calls are recorded and compared'] = _try(_calls)


class Widget:
    def label(self):
        return 'W'

    def describe(self):
        return self.label()


def _wraps():
    w = Widget()
    with mock.patch.object(w, 'label', wraps=w.label) as spy:
        got = w.describe()
    return (spy.call_count, got, w.describe())


r['patch.object with wraps= spies and restores'] = _try(_wraps)
r['mock is unittest.mock'] = _try(
    lambda: sys.modules['mock'] is sys.modules['unittest.mock']
    if 'mock' in sys.modules else 'mock not imported')

EXPECTED = {
    'a tuple subclass with __call__ is callable': ('ok', ('tuple', (2,), {'x': 3})),
    'a list subclass with an assigned __call__ is callable': ('ok', ('list', (5,))),
    'a tuple subclass without __call__ is not': (
        'TypeError', "'PlainTuple' object is not callable"),
    'iter() takes a descriptor __next__': ('ok', [1, 2]),
    'a spec sets __class__ and refuses missing names': (
        'ok', (True, True, True, True, 'AttributeError')),
    'magic methods are configurable child mocks': (
        'ok', ('entered', 42, True, 0, [])),
    'calls are recorded and compared': ('ok', (True, True, 'call(1, x=2)')),
    'patch.object with wraps= spies and restores': ('ok', (1, 'W', 'W')),
}

# CPython has no top-level ``mock`` (that name is the PyPI backport), so this
# one is Grail's own arrangement: it answers whether ``import mock`` and
# ``unittest.mock`` are one module where Grail provides both.
KNOWN_DIVERGENCES = {
    'mock is unittest.mock': ('ok', True),
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS,
    sorted(r) == sorted(list(EXPECTED) + list(KNOWN_DIVERGENCES)))


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for key, value in r.items():
            print('    %r: %r,' % (key, value))
        raise SystemExit
    for key in EXPECTED:
        actual = r[key]
        ok = actual == EXPECTED[key]
        print('%-5s %-55s -> %s' % ('OK' if ok else 'FAIL', key,
                                    'as expected' if ok else repr(actual)))
    for key, expected in KNOWN_DIVERGENCES.items():
        actual = r[key]
        print('%-5s %-55s -> %r' % ('OK' if actual == expected else 'XFAIL',
                                    key, actual))
    print(SUMMARY)

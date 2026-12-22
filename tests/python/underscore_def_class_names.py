"""A ``def _`` and a ``class _`` are named ``_``.

Grail renames every ``_`` (it is no Smalltalk identifier) to ``___unused___``,
or after a second ``def _`` or ``class _`` in a scope to a numbered
``___unusedN___``, and that spelling was what the function or class showed
Python: its ``__name__``, its ``__qualname__``, its code object's ``co_name``
and ``co_qualname``, and the qualname of everything defined inside it
(#2854).

Several ``_`` are defined in one module on purpose, so the numbered spellings
are covered as well as the first one.  A ``def _`` or ``class _`` in a class
body binds no attribute ``_`` (#2613), so none is defined in one here.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import asyncio
import functools
import sys


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


RESULTS = {}


# -- module-level defs ---------------------------------------------------------

def _():
    def inner():
        pass
    return inner


first_def = _
RESULTS['def: __name__, __qualname__'] = observe(lambda: (first_def.__name__, first_def.__qualname__))
RESULTS['def: co_name, co_qualname'] = observe(
    lambda: (first_def.__code__.co_name, first_def.__code__.co_qualname))
RESULTS['def: a nested def\'s qualname'] = observe(lambda: first_def().__qualname__)
RESULTS['def: repr'] = observe(lambda: repr(first_def).split(' at ')[0])


def _(a):
    return a


RESULTS['second def: __name__, __qualname__'] = observe(lambda: (_.__name__, _.__qualname__))
RESULTS['second def: co_name'] = observe(lambda: _.__code__.co_name)
RESULTS['arity message'] = observe(lambda: _(1, 2))


def _():
    yield 1


RESULTS['generator: __name__, __qualname__'] = observe(lambda: (_().__name__, _().__qualname__))
RESULTS['generator: gi_code.co_name'] = observe(lambda: _().gi_code.co_name)


async def _():
    return 1


def coro_names():
    c = _()
    try:
        return c.__name__, c.__qualname__, c.cr_code.co_name
    finally:
        c.close()


RESULTS['coroutine: __name__, __qualname__, co_name'] = observe(coro_names)


def _():
    raise ValueError('boom')


def traceback_names():
    try:
        _()
    except ValueError as e:
        tb = e.__traceback__
        names = []
        while tb is not None:
            names.append(tb.tb_frame.f_code.co_name)
            tb = tb.tb_next
        return names


RESULTS['traceback frame names'] = observe(traceback_names)


def outer():
    def _():
        def deeper():
            pass
        return deeper
    return _


RESULTS['nested def: __name__, __qualname__'] = observe(lambda: (outer().__name__, outer().__qualname__))
RESULTS['nested def: what it defines'] = observe(lambda: outer()().__qualname__)


def deco(f):
    seen.append((f.__name__, f.__qualname__))
    return f


seen = []


@deco
def _():
    pass


RESULTS['a decorator is handed a function named _'] = observe(lambda: seen[:])


def _():
    pass


@functools.wraps(_)
def wrapper():
    pass


RESULTS['functools.wraps copies _'] = observe(lambda: (wrapper.__name__, wrapper.__qualname__))


@functools.singledispatch
def fun(arg):
    return 'default'


@fun.register(int)
def _(arg):
    return 'int'


RESULTS['singledispatch: a registered _'] = observe(lambda: (fun.registry[int].__name__, fun(1)))


# -- classes -------------------------------------------------------------------

class _:
    def m(self):
        pass

    class Inner:
        pass


first_class = _
RESULTS['class: __name__, __qualname__'] = observe(lambda: (first_class.__name__, first_class.__qualname__))
RESULTS['class: repr'] = observe(lambda: repr(first_class).replace(__name__, 'M'))
RESULTS['class: a method\'s qualname'] = observe(lambda: first_class.m.__qualname__)
RESULTS['class: a nested class\'s qualname'] = observe(lambda: first_class.Inner.__qualname__)
RESULTS['class: an instance\'s type name'] = observe(lambda: type(first_class()).__name__)


class _:
    x: int = 1


RESULTS['second class: __name__, __qualname__'] = observe(lambda: (_.__name__, _.__qualname__))
RESULTS['second class: __annotate__ qualname'] = observe(lambda: _.__annotate__.__qualname__)


def make_class():
    class _:
        def m(self):
            pass
    return _


RESULTS['class in a def: __name__, __qualname__'] = observe(
    lambda: (make_class().__name__, make_class().__qualname__))
RESULTS['class in a def: a method\'s qualname'] = observe(lambda: make_class().m.__qualname__)


class _:
    __qualname__ = 'Spelled'


RESULTS['a body __qualname__ wins'] = observe(lambda: (_.__name__, _.__qualname__))


class _:
    pass


def rename():
    _.__name__ = 'Renamed'
    return _.__name__, _.__qualname__


RESULTS['assigning __name__ afterwards'] = observe(rename)

RESULTS['type(\'_\') for comparison'] = observe(lambda: (type('_', (), {}).__name__, type('_', (), {}).__qualname__))


EXPECTED = {
    'def: __name__, __qualname__': ('_', '_'),
    'def: co_name, co_qualname': ('_', '_'),
    "def: a nested def's qualname": '_.<locals>.inner',
    'def: repr': '<function _',
    'second def: __name__, __qualname__': ('_', '_'),
    'second def: co_name': '_',
    'arity message': 'raised TypeError: _() takes 1 positional argument but 2 were given',
    'generator: __name__, __qualname__': ('_', '_'),
    'generator: gi_code.co_name': '_',
    'coroutine: __name__, __qualname__, co_name': ('_', '_', '_'),
    'traceback frame names': ['traceback_names', '_'],
    'nested def: __name__, __qualname__': ('_', 'outer.<locals>._'),
    'nested def: what it defines': 'outer.<locals>._.<locals>.deeper',
    'a decorator is handed a function named _': [('_', '_')],
    'functools.wraps copies _': ('_', '_'),
    'singledispatch: a registered _': ('_', 'int'),
    'class: __name__, __qualname__': ('_', '_'),
    'class: repr': "<class 'M._'>",
    "class: a method's qualname": '_.m',
    "class: a nested class's qualname": '_.Inner',
    "class: an instance's type name": '_',
    'second class: __name__, __qualname__': ('_', '_'),
    'second class: __annotate__ qualname': '_.__annotate__',
    'class in a def: __name__, __qualname__': ('_', 'make_class.<locals>._'),
    "class in a def: a method's qualname": 'make_class.<locals>._.m',
    'a body __qualname__ wins': ('_', 'Spelled'),
    'assigning __name__ afterwards': ('Renamed', '_'),
    "type('_') for comparison": ('_', '_'),
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

"""Fixture: types.FunctionType over a def's code object.

``types.FunctionType(f.__code__, globals, name, argdefs, closure, kwdefaults)``
runs f's code under the globals it is given.  Grail has no bytecode to rebind,
so it calls f's own compiled body, and only where that computes what CPython
would:

* the def reads nothing but its arguments -- no global, builtin, free
  variable, nested scope or import -- so no globals can change what it does
  (test_types' test_function_type_defaults is such a def, nested in a
  method, as it is here);
* or the globals are the def's own, the usual way to copy a function, which
  Grail can do for a module-level def.

Everything else builds a function that refuses when called: the
KNOWN_DIVERGENCES below, where CPython runs the code under the new globals.

The arguments are bound as CPython binds them for the code, with the new
function's defaults and CPython's messages, and the function carries the
attributes func_new gives it.  Every EXPECTED check holds under CPython 3.14.
"""

import inspect
import sys
import types

r = {}

OFFSET = 100


def _try(thunk):
    try:
        return ('ok', thunk())
    except BaseException as e:
        return (type(e).__name__, str(e))


class Holder:
    """The nesting test_types uses: a def inside a method."""

    def arithmetic(self):
        def ex(a, /, b, *, c):
            """doc of ex"""
            return a + b + c
        return ex

    def collecting(self):
        def va(a, *rest, k=1, **kw):
            return (a, rest, k, kw)
        return va

    def global_reader(self):
        def reads_global(a):
            return a + OFFSET
        return reads_global

    def builtin_reader(self):
        def reads_builtin(a):
            return len(a)
        return reads_builtin

    def closure(self):
        x = 5

        def inner(a):
            return a + x
        return inner

    def suggesting(self):
        def named(first, /, color, *, width, height=2):
            return (first, color, width, height)
        return named


def add(a, b):
    return a + b


def offset_by(a, b=1):
    return a + b + OFFSET


ex = Holder().arithmetic()
code = ex.__code__
f = types.FunctionType(code, {}, 'func', (1, 2), None, {'c': 3})

r['nested def runs with the defaults given'] = _try(
    lambda: (f(), f.__defaults__, f.__kwdefaults__))
r['unnamed, with no defaults'] = _try(lambda: (
    lambda g: (g.__name__, g.__defaults__, g.__kwdefaults__))(
        types.FunctionType(code, {}, None, None, None, None)))
r['attributes are what func_new sets'] = _try(lambda: (
    f.__name__, f.__qualname__, f.__module__, f.__closure__, f.__doc__,
    f.__code__ is code, f.__annotations__, f.__dict__))
_g = {'__name__': 'elsewhere'}
r['__globals__ and __module__ come from the globals'] = _try(lambda: (
    lambda h: (h.__globals__ is _g, h.__module__))(types.FunctionType(code, _g)))


def _later_defaults():
    g = types.FunctionType(code, {}, 'g', (1, 2), None, {'c': 3})
    g.__defaults__ = (10, 20)
    g.__kwdefaults__ = {'c': 30}
    return g()


r['defaults assigned later apply'] = _try(_later_defaults)


def _binding_errors():
    g = types.FunctionType(code, {})
    calls = [
        lambda: g(),
        lambda: g(1),
        lambda: g(1, 2),
        lambda: g(1, 2, 3, c=4),
        lambda: g(a=1, b=2, c=3),
        lambda: g(1, b=2, c=3, d=4),
        lambda: g(1, 2, b=3, c=4),
        lambda: types.FunctionType(code, {}, None, (9,))(1),
        lambda: types.FunctionType(code, {}, None, (8, 9))(1, 2, 3),
        lambda: g(1, b=2, c=3),
    ]
    return [_try(call) for call in calls]


r['arguments bind with CPython messages'] = _try(_binding_errors)

named = Holder().suggesting()


def _keyword_suggestions():
    # Only parameters a keyword can bind are candidates ('frist' is not
    # offered 'first', which is positional-only), and only within about a
    # third of the characters ('w' is too far from 'width').
    g = types.FunctionType(named.__code__, {})
    calls = [
        lambda: g(1, colr=2, width=3),
        lambda: g(1, 2, widht=3),
        lambda: g(1, 2, width=3, Height=4),
        lambda: g(1, 2, width=3, frist=4),
        lambda: g(1, 2, width=3, zzz=4),
        lambda: g(1, 2, width=3, w=4),
    ]
    return [_try(call) for call in calls]


r['an unexpected keyword names the closest parameter'] = _try(
    _keyword_suggestions)

va = Holder().collecting()
r['varargs and keywords'] = _try(lambda: (
    lambda h: (h(), h(1, 2, 3, k=4, z=5), h(z=6)))(
        types.FunctionType(va.__code__, {}, None, (5,), None, {'k': 7})))
r['a module-level def reading only its arguments'] = _try(
    lambda: types.FunctionType(add.__code__, {})(1, 2))
r['a module-level def copied under its own globals'] = _try(
    lambda: types.FunctionType(offset_by.__code__, offset_by.__globals__,
                               'copy', (1000,))(1))


def _copy_of_copy():
    g = types.FunctionType(f.__code__, f.__globals__, f.__name__,
                           f.__defaults__, f.__closure__, f.__kwdefaults__)
    return (g(), g.__name__, g.__code__ is code)


r['a copy of the copy'] = _try(_copy_of_copy)

inner = Holder().closure()
r['closure must be a tuple for a closure'] = _try(
    lambda: types.FunctionType(inner.__code__, {}))
r['closure length is checked'] = _try(
    lambda: types.FunctionType(code, {}, None, None, inner.__closure__))
r['closure holds cells'] = _try(
    lambda: types.FunctionType(inner.__code__, {}, None, None, (1,)))
r['signature reads the code and the defaults'] = _try(
    lambda: str(inspect.signature(f)))
r['compile() code still runs'] = _try(lambda: (
    lambda g: (types.FunctionType(compile('y = 2', '<s>', 'exec'), g)(),
               g['y']))({}))

reads_global = Holder().global_reader()
reads_builtin = Holder().builtin_reader()
r['a nested def reading a global, under other globals'] = _try(
    lambda: types.FunctionType(reads_global.__code__, {'OFFSET': 1})(1))
r['a nested def reading a builtin, under other globals'] = _try(
    lambda: types.FunctionType(reads_builtin.__code__, {})('abc'))
r['a module def reading a global, under other globals'] = _try(
    lambda: types.FunctionType(offset_by.__code__, {'OFFSET': 1})(1, 1))
r['a closure run with its own cells'] = _try(
    lambda: types.FunctionType(inner.__code__, inner.__globals__, None, None,
                               inner.__closure__)(1))

EXPECTED = {
    'nested def runs with the defaults given': ('ok', (6, (1, 2), {'c': 3})),
    'unnamed, with no defaults': ('ok', ('ex', None, None)),
    'attributes are what func_new sets': ('ok', ('func', 'Holder.arithmetic.<locals>.ex', None, None, 'doc of ex', True, {}, {})),
    '__globals__ and __module__ come from the globals': ('ok', (True, 'elsewhere')),
    'defaults assigned later apply': ('ok', 60),
    'arguments bind with CPython messages': ('ok', [('TypeError', "Holder.arithmetic.<locals>.ex() missing 2 required positional arguments: 'a' and 'b'"), ('TypeError', "Holder.arithmetic.<locals>.ex() missing 1 required positional argument: 'b'"), ('TypeError', "Holder.arithmetic.<locals>.ex() missing 1 required keyword-only argument: 'c'"), ('TypeError', 'Holder.arithmetic.<locals>.ex() takes 2 positional arguments but 3 positional arguments (and 1 keyword-only argument) were given'), ('TypeError', "Holder.arithmetic.<locals>.ex() got some positional-only arguments passed as keyword arguments: 'a'"), ('TypeError', "Holder.arithmetic.<locals>.ex() got an unexpected keyword argument 'd'"), ('TypeError', "Holder.arithmetic.<locals>.ex() got multiple values for argument 'b'"), ('TypeError', "Holder.arithmetic.<locals>.ex() missing 1 required keyword-only argument: 'c'"), ('TypeError', 'Holder.arithmetic.<locals>.ex() takes from 0 to 2 positional arguments but 3 were given'), ('ok', 6)]),
    'an unexpected keyword names the closest parameter': ('ok', [('TypeError', "Holder.suggesting.<locals>.named() got an unexpected keyword argument 'colr'. Did you mean 'color'?"), ('TypeError', "Holder.suggesting.<locals>.named() got an unexpected keyword argument 'widht'. Did you mean 'width'?"), ('TypeError', "Holder.suggesting.<locals>.named() got an unexpected keyword argument 'Height'. Did you mean 'height'?"), ('TypeError', "Holder.suggesting.<locals>.named() got an unexpected keyword argument 'frist'"), ('TypeError', "Holder.suggesting.<locals>.named() got an unexpected keyword argument 'zzz'"), ('TypeError', "Holder.suggesting.<locals>.named() got an unexpected keyword argument 'w'")]),
    'varargs and keywords': ('ok',((5, (), 7, {}), (1, (2, 3), 4, {'z': 5}), (5, (), 7, {'z': 6}))),
    'a module-level def reading only its arguments': ('ok', 3),
    'a module-level def copied under its own globals': ('ok', 1101),
    'a copy of the copy': ('ok', (6, 'func', True)),
    'closure must be a tuple for a closure': ('TypeError', 'arg 5 (closure) must be tuple'),
    'closure length is checked': ('ValueError', 'ex requires closure of length 0, not 1'),
    'closure holds cells': ('TypeError', 'arg 5 (closure) expected cell, found int'),
    'signature reads the code and the defaults': ('ok', '(a=1, /, b=2, *, c=3)'),
    'compile() code still runs': ('ok', (None, 2)),
}

# CPython runs each of these under the globals (or cells) given, answering
# ('ok', 2), ('ok', 3), ('ok', 3) and ('ok', 6).  Grail would have to run the
# def's body against names it was not compiled to read, so it refuses -- these
# are its answers, not CPython's.
_REFUSAL = ('TypeError', "Grail cannot run the code of %s() under these "
            "globals: it can reuse a compiled def only under that def's own "
            "module globals, or for a def that reads nothing but its arguments")
KNOWN_DIVERGENCES = {
    'a nested def reading a global, under other globals': (
        _REFUSAL[0], _REFUSAL[1] % 'Holder.global_reader.<locals>.reads_global'),
    'a nested def reading a builtin, under other globals': (
        _REFUSAL[0], _REFUSAL[1] % 'Holder.builtin_reader.<locals>.reads_builtin'),
    'a module def reading a global, under other globals': (
        _REFUSAL[0], _REFUSAL[1] % 'offset_by'),
    'a closure run with its own cells': (
        _REFUSAL[0], _REFUSAL[1] % 'Holder.closure.<locals>.inner'),
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
# What the SUnit peer asserts for the divergences: under Grail, all of them.
REFUSED = '%d of %d refused as Grail refuses' % (
    sum(r.get(k) == v for k, v in KNOWN_DIVERGENCES.items()),
    len(KNOWN_DIVERGENCES))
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

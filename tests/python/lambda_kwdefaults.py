"""Fixture: a lambda's ``__kwdefaults__`` is a live mapping, as a def's is.

A lambda kept each keyword-only default in a temp of its own, which its body
read directly.  There was no mapping behind ``__kwdefaults__``, so it was None
for every lambda, and assigning or deleting it changed nothing a call did:
``f.__kwdefaults__ = {'k': 10}`` left ``f()`` answering the old default, and a
keyword-only parameter declared without one stayed required.  A lambda now
builds the same one-slot cell of keyword-only defaults a nested def builds,
each time the lambda expression runs, and binds from it.

Every EXPECTED value is what CPython 3.14 prints (``--emit``).
"""

import functools
import inspect
import sys

r = {}


def _try(thunk):
    try:
        return ('ok', thunk())
    except BaseException as e:
        return (type(e).__name__, str(e))


r['read'] = _try(lambda: (
    (lambda *, k=1: k).__kwdefaults__,
    (lambda *, k: k).__kwdefaults__,
    (lambda *, a, b=2, c=3: 0).__kwdefaults__,
    (lambda x=1, *, k=2: 0).__defaults__,
    (lambda x=1, *, k=2: 0).__kwdefaults__))


def _assign():
    f = lambda *, k=1: k
    f.__kwdefaults__ = {'k': 10}
    g = lambda *, k: k
    g.__kwdefaults__ = {'k': 5}
    return f(), f.__kwdefaults__, g(), g.__kwdefaults__
r['assigning changes what a call binds'] = _try(_assign)


def _delete_key():
    f = lambda *, k=1, j=2: (k, j)
    del f.__kwdefaults__['k']
    return f(k=7), f.__kwdefaults__, _try(f)
r['deleting a key makes that parameter required'] = _try(_delete_key)


def _delete_and_none():
    f = lambda *, k=1: k
    del f.__kwdefaults__
    g = lambda *, k=1: k
    g.__kwdefaults__ = None
    return f.__kwdefaults__, _try(f), g.__kwdefaults__, _try(g)
r['deleting it, or setting None, leaves none'] = _try(_delete_and_none)


def _mutate():
    f = lambda *, k=1: k
    d = f.__kwdefaults__
    d['k'] = 99
    return f(), f.__kwdefaults__ is d
r['the dict read back is the one calls bind from'] = _try(_mutate)


def _set_bad():
    f = lambda *, k=1: k
    f.__kwdefaults__ = 5
r['setting a non-dict is refused'] = _try(_set_bad)


def _per_function():
    fs = [lambda *, k=i: k for i in range(3)]
    before = [f.__kwdefaults__ for f in fs]
    fs[1].__kwdefaults__ = {'k': 10}
    return before, [f() for f in fs], [f.__kwdefaults__ for f in fs]
r['each lambda one expression makes has its own'] = _try(_per_function)


def _signature():
    f = lambda a, *, k=1, j: 0
    before = str(inspect.signature(f))
    f.__kwdefaults__ = {'k': 7}
    return before, str(inspect.signature(f))
r['the signature reports them'] = _try(_signature)


def _once():
    x = 1
    f = lambda *, k=x: k
    x = 2
    g = lambda *, acc=[]: (acc.append(1), len(acc))[1]
    return f(), g(), g(), g.__kwdefaults__
r['evaluated once, where the lambda is'] = _try(_once)

r['reserved Smalltalk names'] = _try(lambda: (
    (lambda *, self=1, super=2, nil=3: (self, super, nil))(nil=9),
    (lambda *, self=1, super=2, nil=3: 0).__kwdefaults__))
r['with positional parameters, *args and **kwargs'] = _try(lambda: (
    (lambda a, /, b=2, *, c=3, d: (a, b, c, d))(1, d=4),
    (lambda a, /, b=2, *, c=3, d: 0).__kwdefaults__,
    (lambda *a, k=1, **kw: (a, k, kw))(1, 2, z=3),
    (lambda *a, k=1, **kw: (a, k, kw))(k=5)))


def _qualified():
    return _try(lambda *, a, b, c=1: 0)
r['the binding errors'] = _try(lambda: (
    _qualified(),
    _try(lambda: (lambda *, k: k)(j=1)),
    _try(lambda: (lambda *, k=1: k)(1))))


def _generator():
    f = lambda *, k=1: (yield k)
    first = list(f())
    f.__kwdefaults__ = {'k': 3}
    return first, list(f()), f.__kwdefaults__
r['a generator lambda'] = _try(_generator)


def _kwonly_def(*, k=1):
    return lambda *, k=k + 1: k


def _nested_kwonly_def():
    def o(*, k=1):
        return lambda *, k=k + 1: k
    f = o()
    f.__kwdefaults__ = {'k': 50}
    return o.__kwdefaults__, f.__kwdefaults__, f(), o()()


def _three_deep():
    def a(*, x=1):
        def b(*, x=2):
            return lambda *, x=x * 10: x
        return b
    return a()()
r['inside functions with keyword-only defaults of their own'] = _try(lambda: (
    _kwonly_def().__kwdefaults__, _kwonly_def()(), _kwonly_def.__kwdefaults__,
    _nested_kwonly_def(),
    _three_deep()(), _three_deep().__kwdefaults__))


def _default_of_def(*, k=lambda *, j=1: j):
    return k


def _default_of_nested_def():
    def inner(*, k=lambda *, j=2: j):
        return k
    return inner


_lam_default = lambda *, a=(lambda *, b=1: b): a
r['as the keyword-only default of a def or a lambda'] = _try(lambda: (
    _default_of_def().__kwdefaults__, _default_of_def()(),
    _default_of_nested_def()().__kwdefaults__, _default_of_nested_def()()(j=5),
    _lam_default().__kwdefaults__, _lam_default()(),
    (lambda *, a=1: (lambda *, b=a + 1: b))().__kwdefaults__))


class _K:
    lam = lambda self, *, k=4: k
    fs = [lambda *, k=i: k for i in range(2)]


r['in a class body'] = _try(lambda: (
    _K().lam(), _K.lam.__kwdefaults__, _K().lam.__kwdefaults__,
    [f() for f in _K.fs], [f.__kwdefaults__ for f in _K.fs]))

_mods = []
for _i in range(3):
    _mods.append(lambda *, k=_i: k)
_mods[0].__kwdefaults__ = {'k': 10}
r['made in a module-level loop'] = _try(lambda: (
    [f() for f in _mods], [f.__kwdefaults__ for f in _mods]))

_g = {}
exec('f = lambda *, k=1: k', _g)
_e1 = _g['f']
exec('f = lambda *, k=1: k', _g)
_e2 = _g['f']
_e1.__kwdefaults__ = {'k': 9}
r['exec()d twice'] = _try(lambda: (_e1(), _e2(), _e1.__kwdefaults__, _e2.__kwdefaults__))


def _walrus():
    f = lambda *, k=(z := 5): (k, z)
    return f(), z, f.__kwdefaults__


def _closure():
    f = lambda *, k=1: (lambda: k)
    return f()(), f(k=2)()


_rec = lambda n, *, acc=1: acc if n == 0 else _rec(n - 1, acc=acc * n)
r['walrus default, closure over the parameter, recursion, partial'] = _try(lambda: (
    _walrus(), _closure(), _rec(5), _rec.__kwdefaults__,
    functools.partial(lambda *, k=1, j=2: (k, j), k=5)()))

EXPECTED = {
    'read': ('ok', ({'k': 1}, None, {'b': 2, 'c': 3}, (1,), {'k': 2})),
    'assigning changes what a call binds': ('ok', (10, {'k': 10}, 5, {'k': 5})),
    'deleting a key makes that parameter required': ('ok', ((7, 2), {'j': 2}, ('TypeError', "_delete_key.<locals>.<lambda>() missing 1 required keyword-only argument: 'k'"))),
    'deleting it, or setting None, leaves none': ('ok', (None, ('TypeError', "_delete_and_none.<locals>.<lambda>() missing 1 required keyword-only argument: 'k'"), None, ('TypeError', "_delete_and_none.<locals>.<lambda>() missing 1 required keyword-only argument: 'k'"))),
    'the dict read back is the one calls bind from': ('ok', (99, True)),
    'setting a non-dict is refused': ('TypeError', '__kwdefaults__ must be set to a dict object'),
    'each lambda one expression makes has its own': ('ok', ([{'k': 0}, {'k': 1}, {'k': 2}], [0, 10, 2], [{'k': 0}, {'k': 10}, {'k': 2}])),
    'the signature reports them': ('ok', ('(a, *, k=1, j)', '(a, *, k=7, j)')),
    'evaluated once, where the lambda is': ('ok', (1, 1, 2, {'acc': [1, 1]})),
    'reserved Smalltalk names': ('ok', ((1, 2, 9), {'self': 1, 'super': 2, 'nil': 3})),
    'with positional parameters, *args and **kwargs': ('ok', ((1, 2, 3, 4), {'c': 3}, ((1, 2), 1, {'z': 3}), ((), 5, {}))),
    'the binding errors': ('ok', (('TypeError', "_qualified.<locals>.<lambda>() missing 2 required keyword-only arguments: 'a' and 'b'"), ('TypeError', "<lambda>.<locals>.<lambda>.<locals>.<lambda>() got an unexpected keyword argument 'j'"), ('TypeError', '<lambda>.<locals>.<lambda>.<locals>.<lambda>() takes 0 positional arguments but 1 was given'))),
    'a generator lambda': ('ok', ([1], [3], {'k': 3})),
    'inside functions with keyword-only defaults of their own': ('ok', ({'k': 2}, 2, {'k': 1}, ({'k': 1}, {'k': 50}, 50, 2), 20, {'x': 20})),
    'as the keyword-only default of a def or a lambda': ('ok', ({'j': 1}, 1, {'j': 2}, 5, {'b': 1}, 1, {'b': 2})),
    'in a class body': ('ok', (4, {'k': 4}, {'k': 4}, [0, 1], [{'k': 0}, {'k': 1}])),
    'made in a module-level loop': ('ok', ([10, 1, 2], [{'k': 10}, {'k': 1}, {'k': 2}])),
    'exec()d twice': ('ok', (9, 1, {'k': 9}, {'k': 1})),
    'walrus default, closure over the parameter, recursion, partial': ('ok', (((5, 5), 5, {'k': 5}), (1, 2), 120, {'acc': 1}, (5, 2))),
}


def _signature_new_default():
    f = lambda a, *, k=1, j: 0
    f.__kwdefaults__ = {'k': 7, 'j': 8}
    return f(1), str(inspect.signature(f))
r['the signature of a parameter given its first default'] = _try(_signature_new_default)

# Grail's inspect.signature takes WHICH parameters have defaults from the
# def-time spec, so one that gains a default through __kwdefaults__ is still
# shown without it; the call binds it.  Defs share this, and so does
# __defaults__.  CPython answers ('ok', (0, '(a, *, k=7, j=8)')).  This is
# Grail's answer, not CPython's.
KNOWN_DIVERGENCES = {
    'the signature of a parameter given its first default': ('ok', (0, '(a, *, k=7, j)')),
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
# What the SUnit peer asserts for the divergence: Grail still answers it.
DIVERGING = '%d of %d diverging as Grail diverges' % (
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
        print('%-5s %-66s -> %s' % ('OK' if ok else 'FAIL', key,
                                    'as expected' if ok else repr(actual)))
    for key, expected in KNOWN_DIVERGENCES.items():
        actual = r[key]
        print('%-5s %-66s -> %r' % ('OK' if actual == expected else 'XFAIL',
                                    key, actual))
    print(SUMMARY)

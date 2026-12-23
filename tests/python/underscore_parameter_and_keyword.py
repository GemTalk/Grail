"""A parameter or keyword named ``_`` is ``_`` to Python (#3077, #2806).

Grail's parser spells ``_`` as ``___unused___``, because ``_`` alone is no
Smalltalk identifier.  That spelling leaked wherever a name becomes something
Python can see:

* a call's keyword ``_``: ``f(_=1)`` with ``def f(**k)`` answered
  ``{'___unused___': 1}``, and so did ``dict(_=1)`` and ``partial(f, _=1)``;
* a parameter ``_``: co_varnames, inspect.signature, __kwdefaults__,
  __annotations__, and every TypeError that names a parameter;
* and ``h(**{'_': 2})`` for ``def h(_)`` was refused as an unexpected keyword,
  since the callee looked its keyword up as ``___unused___``.

test_hashlib's test_clinic_signature_errors expects ``md5(_=None)`` to be
refused naming ``'_'``.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.  Every row runs on the arm the
session compiles with, so CI's text job checks the text arm.
"""

import functools
import hashlib
import inspect
import sys

r = {}


def outcome(f):
    try:
        return ('ok', f())
    except Exception as e:
        return (type(e).__name__, str(e).split('. Did you mean')[0])


def after_callee(o):
    """An outcome with the message's callee name dropped: CPython 3.14.8 and
    3.14.10 name hashlib's md5 differently, and a module-level function's
    name carries its module."""
    return (o[0], o[1].split('() ', 1)[-1])


def sig(f):
    return str(inspect.signature(f))


def kw(**k):
    return k


def h(_):
    return _


def h2(a, _=0):
    return (a, _)


def posonly(_, /, y=1):
    return (_, y)


def kwonly(*, _=3):
    return _


def kwonly_required(*, _):
    return _


def star(x, *_):
    return _


def starstar(a, **_):
    return _


def annotated(_: int, y: str = 'a') -> int:
    return _


def mixed(_, *args, k=1, **rest):
    return (_, args, k, rest)


def outer(_):
    def inner(y):
        return _ + y
    return inner


def deco(f):
    @functools.wraps(f)
    def wrapper(*a, **k):
        return f(*a, **k)
    return wrapper


@deco
def decorated(_, q=1):
    return (_, q)


def gen(_):
    yield _


lam = lambda _: _
lam2 = lambda x, _=2: (x, _)
lam3 = lambda *, _: _


class K:
    def __init__(self, _=0):
        self.v = _

    def m(self, _):
        return _

    def m2(self, _=5, *, z=1):
        return (_, z)

    @classmethod
    def c(cls, _):
        return _

    @staticmethod
    def s(_, x=0):
        return (_, x)


r['a **kwargs callee sees the key _'] = (kw(_=1), dict(_=1), functools.partial(kw, _=1)())
r['a dict unpacked into **kwargs'] = kw(**{'_': 2})
r['a parameter _ by position and by keyword'] = (h(5), h(_=6), h(**{'_': 7}))
r['a defaulted _'] = (h2(1), h2(1, 2), h2(1, _=3))
r['a positional-only _'] = (posonly(1), outcome(lambda: posonly(_=1)))
r['a keyword-only _'] = (kwonly(), kwonly(_=4), kwonly_required(_=5))
r['*_ and **_'] = (star(1, 2, 3), starstar(1, _=8, b=9))
r['mixed'] = mixed(1, 2, k=3, _x=4)
r['a closure over _'] = outer(10)(5)
r['decorated'] = (decorated(1), decorated(_=2, q=3))
r['a generator'] = list(gen(_=4))
r['lambdas'] = (lam(_=1), lam2(1, _=3), lam3(_=4))
r['methods'] = (K(_=4).v, K().m(_=6), K().m2(_=7, z=2), K.c(_=8), K.s(_=9), K().s(_=1, x=2))

r['signatures'] = (sig(h), sig(h2), sig(posonly), sig(kwonly), sig(kwonly_required),
                   sig(star), sig(starstar), sig(annotated), sig(mixed), sig(lam), sig(lam2),
                   sig(lam3), sig(K.m), sig(K.c), sig(K.s), sig(decorated))
r['signature bind'] = (dict(inspect.signature(h2).bind(1, _=2).arguments),
                       dict(inspect.signature(h).bind(_=3).arguments))
r['co_varnames'] = (h.__code__.co_varnames, h2.__code__.co_varnames,
                    kwonly.__code__.co_varnames, starstar.__code__.co_varnames,
                    mixed.__code__.co_varnames, lam2.__code__.co_varnames,
                    K.m.__code__.co_varnames)
r['co_cellvars and co_freevars'] = (outer.__code__.co_cellvars, outer(1).__code__.co_freevars)
r['__kwdefaults__'] = (kwonly.__kwdefaults__, K.m2.__kwdefaults__)
r['__annotations__'] = annotated.__annotations__


def setkw():
    def f(*, _=1):
        return _
    f.__kwdefaults__ = {'_': 9}
    return f()


r['an assigned __kwdefaults__ binds'] = setkw()

r['multiple values'] = outcome(lambda: h2(1, 2, _=3))
r['missing positional'] = outcome(lambda: h())
r['missing keyword-only'] = outcome(lambda: kwonly_required())
r['unexpected keyword'] = outcome(lambda: kwonly(__=1))
r['too many positional with a keyword-only'] = outcome(lambda: kwonly(1, _=2))
r['a repeated keyword in **'] = after_callee(outcome(lambda: kw(_=1, **{'_': 2})))
r['hashlib.md5(_=None)'] = after_callee(outcome(lambda: hashlib.md5(_=None)))


EXPECTED = {
    '*_ and **_': ((2, 3), {'_': 8, 'b': 9}),
    '__annotations__': {'_': int, 'y': str, 'return': int},
    '__kwdefaults__': ({'_': 3}, {'z': 1}),
    'a **kwargs callee sees the key _': ({'_': 1}, {'_': 1}, {'_': 1}),
    'a closure over _': 15,
    'a defaulted _': ((1, 0), (1, 2), (1, 3)),
    'a dict unpacked into **kwargs': {'_': 2},
    'a generator': [4],
    'a keyword-only _': (3, 4, 5),
    'a parameter _ by position and by keyword': (5, 6, 7),
    'a positional-only _': ((1, 1), ('TypeError', "posonly() got some positional-only arguments passed as keyword arguments: '_'")),
    'a repeated keyword in **': ('TypeError', "got multiple values for keyword argument '_'"),
    'an assigned __kwdefaults__ binds': 9,
    'co_cellvars and co_freevars': (('_',), ('_',)),
    'co_varnames': (('_',), ('a', '_'), ('_',), ('a', '_'), ('_', 'k', 'args', 'rest'), ('x', '_'), ('self', '_')),
    'decorated': ((1, 1), (2, 3)),
    'hashlib.md5(_=None)': ('TypeError', "got an unexpected keyword argument '_'"),
    'lambdas': (1, (1, 3), 4),
    'methods': (4, 6, (7, 2), 8, (9, 0), (1, 2)),
    'missing keyword-only': ('TypeError', "kwonly_required() missing 1 required keyword-only argument: '_'"),
    'missing positional': ('TypeError', "h() missing 1 required positional argument: '_'"),
    'mixed': (1, (2,), 3, {'_x': 4}),
    'multiple values': ('TypeError', "h2() got multiple values for argument '_'"),
    'signature bind': ({'a': 1, '_': 2}, {'_': 3}),
    'signatures': ('(_)', '(a, _=0)', '(_, /, y=1)', '(*, _=3)', '(*, _)', '(x, *_)', '(a, **_)', "(_: int, y: str = 'a') -> int", '(_, *args, k=1, **rest)', '(_)', '(x, _=2)', '(*, _)', '(self, _)', '(_)', '(_, x=0)', '(_, q=1)'),
    'too many positional with a keyword-only': ('TypeError', 'kwonly() takes 0 positional arguments but 1 positional argument (and 1 keyword-only argument) were given'),
    'unexpected keyword': ('TypeError', "kwonly() got an unexpected keyword argument '__'"),
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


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

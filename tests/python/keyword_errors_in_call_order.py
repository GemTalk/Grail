"""A call's keyword errors come first, in call order, as CPython reports them.

CPython binds a call's arguments in one pass (initialize_locals): it copies
the positional ones, then binds the keywords IN CALL ORDER, and only then
counts the positional ones.  So the first keyword at fault decides the
message -- one naming a parameter already bound positionally ("got multiple
values"), or one no parameter takes ("got an unexpected keyword argument",
or the positional-only message when one of those was passed by keyword) --
and a positional-count error is reported only when every keyword binds.

Grail raised them in fixed kinds instead: every duplicate in parameter
order, then too many positional, then the unknown keywords.  So
``f(1, 2, 3, c=4)`` for ``def f(a, b)`` said "takes 2 positional
arguments", and ``f(1, c=3, a=2)`` said "multiple values for argument 'a'",
where CPython names 'c' both times.  A def with no parameter at all, which
has no keyword entry of its own, said "takes no keyword arguments" for
``f0(x=1)``, a native method's words.  test_inspect's
TestGetcallargs*.test_errors compare the call's message with
inspect.getcallargs', which follows CPython.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import inspect
import sys

r = {}


def message(f):
    """The TypeError f raises, as its message; else its answer."""
    try:
        return ['returned', f()]
    except TypeError as e:
        return str(e)


def f(a, b):
    return (a, b)


def fd(a, b=1):
    return (a, b)


def f0():
    return 0


def po(a, b, /, c, d=4):
    return (a, b, c, d)


def ko(a, *, b, c=3):
    return (a, b, c)


def kw(a, b, **rest):
    return (a, b, rest)


def va(a, *args, b=2):
    return (a, args, b)


# --- a keyword at fault is reported before the positional count ------------

r['unexpected keyword before too many positional'] = message(
    lambda: f(2, 3, 4, c=5))
r['unexpected keyword before too many, with a default'] = message(
    lambda: fd(2, 3, 4, c=5))
r['unexpected keyword before too many, no parameters'] = message(
    lambda: f0(1, x=1))
r['positional-only by keyword before too many positional'] = message(
    lambda: po(1, 2, 3, 4, 5, a=1))
r['multiple values before too many positional'] = message(
    lambda: po(1, 2, 3, 4, 5, c=1))
r['unexpected keyword before the keyword-only count'] = message(
    lambda: ko(1, 2, z=1, b=3))

# --- the keywords in call order ---------------------------------------------

r['unexpected keyword before a later duplicate'] = message(
    lambda: f(1, c=3, a=2))
r['unexpected keyword before a later duplicate, with a default'] = message(
    lambda: fd(1, c=3, a=2))
r['duplicate before a later unexpected keyword'] = message(
    lambda: f(1, a=2, c=3))
r['duplicates: the first in call order'] = message(
    lambda: kw(1, 2, b=3, a=4))
r['duplicate before a later positional-only keyword'] = message(
    lambda: po(1, 2, 3, c=1, a=1))
r['positional-only keywords, every one, in parameter order'] = message(
    lambda: po(1, b=2, a=1, c=3))
r['*args: unexpected keyword before a later duplicate'] = message(
    lambda: va(1, z=4, a=1))

# --- unchanged: a positional count with every keyword bound -----------------

r['too many positional, keywords bound'] = message(lambda: kw(1, 2, 3, z=4))
r['too many positional, and a keyword-only one given'] = message(
    lambda: ko(1, 2, b=3))
r['every keyword binds'] = message(lambda: po(1, 2, d=5, c=3))


# --- methods, nested defs, lambdas, generators ------------------------------

class C:
    def m(self, a, b=2):
        return (a, b)

    @staticmethod
    def s(a, b):
        return (a, b)

    def g(self, a):
        yield a

    def h():
        return 0


def outer():
    def inner(a, b):
        return (a, b)
    return inner


r['method'] = message(lambda: C().m(1, 2, 3, z=1))
r['method, a duplicate after an unknown keyword'] = message(
    lambda: C().m(1, z=1, a=2))
r['staticmethod'] = message(lambda: C.s(1, 2, 3, z=1))
r['generator method'] = message(lambda: C().g(1, z=1, a=1))
r['nested def'] = message(lambda: outer()(1, 2, 3, z=1))

# A def with no parameter has no keyword entry of its own (it compiles to a
# unary method), so its keywords were refused like a native method's, or
# counted after the positional arguments.
r['no parameters, keyword only'] = message(lambda: f0(x=1))
r['no parameters, as a method, keyword only'] = message(lambda: C().h(x=1))
lam = lambda a, b=1: (a, b)  # noqa: E731 -- a lambda's own qualname
r['lambda'] = message(lambda: lam(1, z=2, a=1))

# --- a def too large to check inline ----------------------------------------

ns = {}
exec('def big(' + ', '.join('p%d' % i for i in range(1000)) + '): return p999',
     ns)
r['1000 parameters: unexpected keyword before too many'] = message(
    lambda: ns['big'](*range(1001), zz=1))
r['1000 parameters: a duplicate'] = message(
    lambda: ns['big'](*range(1000), p3=1))


# --- what test_inspect compares ---------------------------------------------

def getcallargs_agrees(fn, *args, **kwargs):
    return message(lambda: fn(*args, **kwargs)) == message(
        lambda: inspect.getcallargs(fn, *args, **kwargs))


r['getcallargs agrees: unexpected before too many'] = getcallargs_agrees(
    f, 2, 3, 4, c=5)
r['getcallargs agrees: unexpected before a duplicate'] = getcallargs_agrees(
    f, 1, c=3, a=2)


EXPECTED = {
    '*args: unexpected keyword before a later duplicate': "va() got an unexpected keyword argument 'z'",
    '1000 parameters: a duplicate': "big() got multiple values for argument 'p3'",
    '1000 parameters: unexpected keyword before too many': "big() got an unexpected keyword argument 'zz'",
    'duplicate before a later positional-only keyword': "po() got multiple values for argument 'c'",
    'duplicate before a later unexpected keyword': "f() got multiple values for argument 'a'",
    'duplicates: the first in call order': "kw() got multiple values for argument 'b'",
    'every keyword binds': ['returned', (1, 2, 3, 5)],
    'generator method': "C.g() got an unexpected keyword argument 'z'",
    'getcallargs agrees: unexpected before a duplicate': True,
    'getcallargs agrees: unexpected before too many': True,
    'lambda': "<lambda>() got an unexpected keyword argument 'z'",
    'method': "C.m() got an unexpected keyword argument 'z'",
    'method, a duplicate after an unknown keyword': "C.m() got an unexpected keyword argument 'z'",
    'multiple values before too many positional': "po() got multiple values for argument 'c'",
    'nested def': "outer.<locals>.inner() got an unexpected keyword argument 'z'",
    'no parameters, as a method, keyword only': "C.h() got an unexpected keyword argument 'x'",
    'no parameters, keyword only': "f0() got an unexpected keyword argument 'x'",
    'positional-only by keyword before too many positional': "po() got some positional-only arguments passed as keyword arguments: 'a'",
    'positional-only keywords, every one, in parameter order': "po() got some positional-only arguments passed as keyword arguments: 'a, b'",
    'staticmethod': "C.s() got an unexpected keyword argument 'z'",
    'too many positional, and a keyword-only one given': 'ko() takes 1 positional argument but 2 positional arguments (and 1 keyword-only argument) were given',
    'too many positional, keywords bound': 'kw() takes 2 positional arguments but 3 were given',
    'unexpected keyword before a later duplicate': "f() got an unexpected keyword argument 'c'",
    'unexpected keyword before a later duplicate, with a default': "fd() got an unexpected keyword argument 'c'",
    'unexpected keyword before the keyword-only count': "ko() got an unexpected keyword argument 'z'",
    'unexpected keyword before too many positional': "f() got an unexpected keyword argument 'c'",
    'unexpected keyword before too many, no parameters': "f0() got an unexpected keyword argument 'x'",
    'unexpected keyword before too many, with a default': "fd() got an unexpected keyword argument 'c'",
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

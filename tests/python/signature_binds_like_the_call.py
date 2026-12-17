"""inspect.signature says what a call of the object takes, so bind() and an
autospec refuse what the call would.

Two things went wrong.  signature() of a bound method followed __wrapped__
before it looked at the receiver, so it answered the def under the decorator
whole, ``self'' first:

    class Service:
        @functools.lru_cache
        def fetch(self, key): ...

    inspect.signature(Service().fetch)            # (self, key)
    with mock.patch.object(service, 'fetch', autospec=True):
        service.fetch('k')        # TypeError: missing a required argument: 'key'

And a def with no parameters read as one nothing is known about, whose
signature binds anything, so an autospec of ``def ping()'' took any arguments.
A builtin's __call__ is the other half of that: its calls were bound to
nothing, so assert_called_with passed whatever it was given.

Every expectation was measured against CPython 3.14.
"""

import contextlib
import functools
import inspect
import sys
import types
from annotationlib import Format
from inspect import signature
from unittest import mock

RESULTS = {}


def check(name, fn, want):
    try:
        got = fn()
    except Exception as e:
        got = type(e).__name__ + ': ' + str(e)[:150]
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def wraps(f):
    @functools.wraps(f)
    def wrapper(*args, **kwargs):
        return f(*args, **kwargs)
    return wrapper


def bare(f):
    def wrapper(*args, **kwargs):
        return f(*args, **kwargs)
    return wrapper


def signed(f):
    @functools.wraps(f)
    def wrapper(*args, **kwargs):
        return f(*args, **kwargs)
    wrapper.__signature__ = inspect.Signature([
        inspect.Parameter('me', inspect.Parameter.POSITIONAL_OR_KEYWORD),
        inspect.Parameter('own', inspect.Parameter.POSITIONAL_OR_KEYWORD)])
    return wrapper


class Call:
    def __call__(self, a, b=2):
        return a, b


class C:
    def m0(self): pass
    def m0r(self) -> int: pass
    def m1(self, x): pass
    def m2(self, x: int, /, y=2, *, k: str = 'k') -> bool: pass
    def mk(self, x: int, y=2, *, k: str = 'k') -> bool: pass
    def mv(*args): pass
    def mkw(self, **kwargs): pass
    def none_at_all(): pass
    def key_only(*, k): pass

    @wraps
    def w0(self): pass
    @wraps
    def w1(self, x): pass
    @wraps
    @wraps
    def ww(self, x, y=1) -> int: pass
    @wraps
    def wv(*args, k=1): pass
    @bare
    def b1(self, x): pass
    @signed
    def sg(self, x): pass
    @functools.lru_cache
    def c0(self): pass
    @functools.lru_cache(maxsize=None)
    def c2(self, x, y=1): pass
    @contextlib.contextmanager
    def cm(self, x): yield

    @classmethod
    def k0(cls): pass
    @classmethod
    def k1(cls, x): pass
    @classmethod
    @wraps
    def kw0(cls): pass
    @classmethod
    @wraps
    def kw1(cls, x): pass
    @classmethod
    @functools.lru_cache
    def kc(cls, x): pass

    @staticmethod
    def s0(): pass
    @staticmethod
    def s1(x): pass
    @staticmethod
    @wraps
    def sw0(): pass
    @staticmethod
    @wraps
    def sw1(x): pass
    @staticmethod
    @functools.lru_cache
    def sc(x): pass

    pm = functools.partialmethod(m1, 1)
    pm2 = functools.partialmethod(m1)
    pk = functools.partialmethod(mk, 1, k='z')
    pc = functools.partialmethod(classmethod(lambda cls, x, y: None), 1)
    ps = functools.partialmethod(staticmethod(lambda x, y: None), 1)
    pa = functools.partialmethod(lambda *args: None, 1)
    lam = lambda self: None

    def __call__(self): pass


C.late = wraps(lambda self, x: None)
o = C()
o.own = wraps(lambda x: None)
o.bound_here = types.MethodType(wraps(lambda a, b: None), 5)


class D(C):
    @wraps
    def w1(self, x, y): pass


# ---- what signature() answers ----------------------------------------------
#
# name: (read off an instance, read off the class)

METHODS = {
    'm0': ('()', '(self)'),
    'm0r': ('() -> int', '(self) -> int'),
    'm1': ('(x)', '(self, x)'),
    'm2': ("(x: int, /, y=2, *, k: str = 'k') -> bool",
           "(self, x: int, /, y=2, *, k: str = 'k') -> bool"),
    'mv': ('(*args)', '(*args)'),
    'mkw': ('(**kwargs)', '(self, **kwargs)'),
    'none_at_all': ('ValueError: invalid method signature', '()'),
    'key_only': ('ValueError: invalid method signature', '(*, k)'),
    'w0': ('()', '(self)'),
    'w1': ('(x)', '(self, x)'),
    'ww': ('(x, y=1) -> int', '(self, x, y=1) -> int'),
    'wv': ('(*args, k=1)', '(*args, k=1)'),
    'b1': ('(*args, **kwargs)', '(*args, **kwargs)'),
    'sg': ('(own)', '(me, own)'),
    'c0': ('()', '(self)'),
    'c2': ('(x, y=1)', '(self, x, y=1)'),
    'cm': ('(x)', '(self, x)'),
    'k0': ('()', '()'),
    'k1': ('(x)', '(x)'),
    'kw0': ('()', '()'),
    'kw1': ('(x)', '(x)'),
    'kc': ('(x)', '(x)'),
    's0': ('()', '()'),
    's1': ('(x)', '(x)'),
    'sw0': ('()', '()'),
    'sw1': ('(x)', '(x)'),
    'sc': ('(x)', '(x)'),
    'pm': ('()', '(self)'),
    'pm2': ('(x)', '(self, x)'),
    'pk': ("(y=2, *, k: str = 'z') -> bool", "(self, y=2, *, k: str = 'z') -> bool"),
    'pc': ('(y)', '(y)'),
    'ps': ('(y)', '(y)'),
    'pa': ('(*args)', '(*args)'),
    'lam': ('()', '(self)'),
    'late': ('(x)', '(self, x)'),
}

for name, (on_instance, on_class) in METHODS.items():
    check('o.' + name, lambda: str(signature(getattr(o, name))), on_instance)
    check('C.' + name, lambda: str(signature(getattr(C, name))), on_class)
check('inherited', lambda: (str(signature(D().c2)), str(signature(D.kw1)), str(signature(D().w1))),
      ('(x, y=1)', '(x)', '(x, y)'))
check('super', lambda: str(signature(super(D, D()).w1)), '(x)')
check('on the instance', lambda: str(signature(o.own)), '(x)')
check('a MethodType', lambda: str(signature(o.bound_here)), '(b)')
check('a MethodType of an instance', lambda: str(signature(types.MethodType(Call(), 1))), '(b=2)')
check('a wrapped bound method', lambda: str(signature(wraps(o.m1))), '(x)')
check('a wrapped bound w1', lambda: str(signature(wraps(o.w1))), '(x)')
check('wrapped is not followed',
      lambda: (str(signature(o.w1, follow_wrapped=False)), str(signature(o.m1, follow_wrapped=False))),
      ('(*args, **kwargs)', '(x)'))


# ---- functions, classes and callables ---------------------------------------

def f0(): pass
def f0r() -> int: pass
def f1(x): pass
async def a0(): pass
def g0(): yield


@wraps
def w0(): pass


@functools.lru_cache
def c0(): pass


def nested():
    def n0(): pass
    return n0


class NoInit: pass
class Inherits(NoInit): pass
class Init0:
    def __init__(self): pass
class Init1:
    @wraps
    def __init__(self, x): pass
class InitStar:
    def __init__(*args): pass
class New0:
    def __new__(cls): return object.__new__(cls)
class Call0:
    def __call__(self): pass
class CallW:
    @wraps
    def __call__(self, x): pass


TAKE_NOTHING = dict(
    f0=f0, a0=a0, g0=g0, w0=w0, c0=c0, nested=nested(), a_lambda=lambda: 1,
    partial=functools.partial(f1, 1), partial0=functools.partial(f0),
    NoInit=NoInit, Inherits=Inherits, Init0=Init0, New0=New0, an_object=object,
    an_instance=o, Call0=Call0(), m0=o.m0, w0_method=o.w0, c0_method=o.c0,
    k0=C.k0, kw0=o.kw0, s0=o.s0, sw0=C.sw0, lam=o.lam, pm=o.pm,
    made=types.FunctionType(f0.__code__, globals()))

for name, f in TAKE_NOTHING.items():
    sig = signature(f)
    check(name + ' is empty', lambda: (str(sig), dict(sig.parameters), sig == inspect.Signature()),
          ('()', {}, True))
    check(name + ' binds nothing', lambda: (sig.bind().args, sig.bind_partial().kwargs), ((), {}))
    check(name + ' refuses an argument', lambda: sig.bind(1),
          'TypeError: too many positional arguments')
    check(name + ' refuses a keyword', lambda: sig.bind(z=1),
          "TypeError: got an unexpected keyword argument 'z'")
    check(name + ' bind_partial refuses', lambda: sig.bind_partial(1),
          'TypeError: too many positional arguments')

check('a return annotation', lambda: (str(signature(f0r)), signature(f0r).return_annotation),
      ('() -> int', int))
check('a decorated __init__', lambda: str(signature(Init1)), '(x)')
check('a wrapped class', lambda: str(signature(wraps(Init1))), '(x)')
check('an __init__ of *args', lambda: str(signature(InitStar)), '(*args)')
# A class is not unwrapped: classmethod's ``__wrapped__'' is its instances'.
check('classmethod', lambda: (str(signature(classmethod)), str(signature(staticmethod))),
      ('(function, /)', '(function, /)'))
check('a class that names one', lambda: str(signature(functools.update_wrapper(
      type('Made', (Init1,), {}), f0, updated=()))), '(x)')
check('MethodType', lambda: (len(signature(types.MethodType).parameters),
                             len(signature(types.MethodType).bind(1, 2).args)), (2, 2))
check('a decorated __call__',
      lambda: (str(signature(CallW())), str(signature(CallW(), follow_wrapped=False))),
      ('(x)', '(*args, **kwargs)'))
check('replaced by none', lambda: signature(f1).replace(parameters=[]).bind(1),
      'TypeError: too many positional arguments')


class Annotated:
    @wraps
    def m(self, x: 'int') -> 'str': pass
    def n(self, x: 'int') -> 'str': pass
    def later(self, x: Undefined) -> Undefined: pass


check('eval_str', lambda: (str(signature(Annotated().m, eval_str=True)),
                           str(signature(Annotated().n, eval_str=True))),
      ('(x: int) -> str', '(x: int) -> str'))
check('annotation_format',
      lambda: str(signature(Annotated().later, annotation_format=Format.STRING)),
      "(x: 'Undefined') -> 'Undefined'")


# ---- builtins -----------------------------------------------------------------

BUILTINS = (sorted, len, print, max, getattr, dict.pop, {}.pop, [].append, str.join, ''.join)

for f in BUILTINS:
    where = f.__qualname__ + (' bound' if type(f).__name__ == 'builtin_function_or_method' else '')
    check('__call__ of ' + where, lambda: str(signature(f.__call__)), '(*args, **kwargs)')
check('its arguments are kept', lambda: (signature(sorted.__call__).bind(1, k=2).args,
                                         signature(sorted.__call__).bind(1, k=2).kwargs),
      ((1,), {'k': 2}))


# ---- mock: an autospec refuses what the call would --------------------------------

TOO_MANY = 'TypeError: too many positional arguments'
NO_X = "TypeError: missing a required argument: 'x'"
NONE = ('ok', TOO_MANY, TOO_MANY)        # called with 0, 1 and 2 arguments
ONE = (NO_X, 'ok', TOO_MANY)
ANY = ('ok', 'ok', 'ok')                 # an lru_cache object is no function to mock


def call(f, *args):
    try:
        f(*args)
    except TypeError as e:
        return 'TypeError: ' + str(e)
    return 'ok'


def autospec(target, name):
    with mock.patch.object(target, name, autospec=True) as m:
        got = tuple(call(getattr(target, name), *range(n)) for n in range(3))
        calls = m.call_count
    return got, calls


for name, want in dict(m0=NONE, m1=ONE, w0=NONE, w1=ONE, c0=NONE, cm=ONE, k0=NONE, k1=ONE,
                       kw0=NONE, kw1=ONE, s0=NONE, s1=ONE, sw0=NONE, sw1=ONE,
                       lam=NONE, late=ONE).items():
    check('autospec of o.' + name, lambda: autospec(o, name), (want, 1))
for name, want in dict(k0=NONE, k1=ONE, kw1=ONE, s0=NONE, sw1=ONE).items():
    check('autospec of C.' + name, lambda: autospec(C, name), (want, 1))
check('autospec of a cached staticmethod', lambda: autospec(o, 'sc'), (ANY, 3))
check('autospec of a function', lambda: autospec(sys.modules[__name__], 'f0'), (NONE, 1))


def whole_class():
    with mock.patch.object(sys.modules[__name__], 'C', autospec=True) as K:
        one = K()
        return [(name, tuple(call(getattr(one, name), *range(n)) for n in range(3)))
                for name in ('m0', 'm1', 'w1', 'c0', 'k0', 'kw1', 's0', 'sw1')]


check('autospec of a class', whole_class,
      [('m0', NONE), ('m1', ONE), ('w1', ONE), ('c0', ANY), ('k0', NONE),
       ('kw1', ONE), ('s0', NONE), ('sw1', ONE)])


def asserts(f):
    m = mock.create_autospec(f)
    m(1, 2)
    m.assert_called_once_with(1, 2)
    try:
        m.assert_called_with(1, 3)
    except AssertionError:
        return 'told apart'
    return 'any call passes'


for f in BUILTINS + (int, dict, range):
    where = f.__qualname__ + (' bound' if type(f).__name__ == 'builtin_function_or_method' else '')
    check('asserts on ' + where, lambda: asserts(f), 'told apart')


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)

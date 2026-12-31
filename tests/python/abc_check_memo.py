"""isinstance and issubclass against an ABC, asked again after things change.

Grail remembers the answers for the session, as CPython's C ABCMeta does: a
True stays, and a False goes when any ABC registers a class.
"""
import typing
from abc import ABC, ABCMeta, abstractmethod, get_cache_token
from collections.abc import Hashable, Iterable, Mapping, MutableMapping, Sequence, Sized

RESULTS = []


def check(name, got, want):
    RESULTS.append((name, got, want))


def twice(f):
    return f(), f()


class A(ABC):
    pass


class X:
    pass


class Y(X):
    pass


check('not registered', twice(lambda: (isinstance(X(), A), issubclass(X, A))), ((False, False),) * 2)
A.register(X)
check('registered later', twice(lambda: (isinstance(X(), A), issubclass(X, A))), ((True, True),) * 2)
check('and its subclass', twice(lambda: (isinstance(Y(), A), issubclass(Y, A))), ((True, True),) * 2)


class B(ABC):
    pass


class Z:
    pass


check('another ABC', twice(lambda: isinstance(Z(), B)), (False, False))
B.register(int)
check('a registration elsewhere', twice(lambda: isinstance(Z(), B)), (False, False))
check('int and its kin', twice(lambda: [isinstance(v, B) for v in (1, 2 ** 80, True, 1.0, '1', None)]),
      ([True, True, True, False, False, False],) * 2)
B.register(str)
check('str of every width', twice(lambda: [isinstance(v, B) for v in ('a', '\xe9', '\u0416', '\U0001f600', b'a')]),
      ([True, True, True, True, False],) * 2)
B.register(float)
check('float', twice(lambda: [isinstance(v, B) for v in (1.5, 1e300, 5e-324, float('nan'))]),
      ([True] * 4,) * 2)

# A child ABC, and a registration on it that reaches its parent.
class Parent(ABC):
    pass


class Child(Parent):
    pass


class W:
    pass


check('parent before', twice(lambda: isinstance(W(), Parent)), (False, False))
Child.register(W)
check('parent after the child registers', twice(lambda: isinstance(W(), Parent)), (True, True))

# __subclasshook__: its answers are kept too, until a registration.
calls = []


class Hooked(ABC):
    wanted = 'ping'

    @classmethod
    def __subclasshook__(cls, sub):
        if cls is not Hooked:
            return NotImplemented
        calls.append(sub.__name__)
        return any(cls.wanted in vars(k) for k in sub.__mro__)


class Ping:
    def ping(self):
        pass


class Pong:
    def pong(self):
        pass


check('hook', [(isinstance(Ping(), Hooked), isinstance(Pong(), Hooked)) for _ in range(3)], [(True, False)] * 3)
check('the hook ran once for each', list(calls), ['Ping', 'Pong'])
Hooked.wanted = 'pong'
check('a changed hook is not asked again', (isinstance(Ping(), Hooked), isinstance(Pong(), Hooked)), (True, False))
Hashable.register(type('Unrelated', (), {'__hash__': None}))
check('after a registration the False is', (isinstance(Ping(), Hooked), isinstance(Pong(), Hooked)), (True, True))


# A class whose instances say what they are.
class Claims:
    def __init__(self, cls):
        self.cls = cls

    @property
    def __class__(self):
        return self.cls


check('__class__ property', twice(lambda: [isinstance(Claims(c), Mapping) for c in (dict, list, dict)]),
      ([True, False, True],) * 2)


class Reads:
    def __init__(self, cls):
        object.__setattr__(self, 'cls', cls)

    def __getattribute__(self, name):
        if name == '__class__':
            return object.__getattribute__(self, 'cls')
        return object.__getattribute__(self, name)


check('__getattribute__', twice(lambda: [isinstance(Reads(c), Sequence) for c in (list, dict, tuple)]),
      ([True, False, True],) * 2)

# A metaclass with a check of its own runs it every time.
log = []


class Meta(ABCMeta):
    def __instancecheck__(cls, obj):
        log.append('instance')
        return super().__instancecheck__(obj)


class Own(metaclass=Meta):
    pass


check('own __instancecheck__', [isinstance(3, Own) for _ in range(3)] + [len(log)], [False] * 3 + [3])


class Meta2(ABCMeta):
    def __subclasscheck__(cls, sub):
        log.append('sub')
        return len(log) % 2 == 0


class Own2(metaclass=Meta2):
    pass


log.clear()
check('own __subclasscheck__', [issubclass(X, Own2) for _ in range(4)], [False, True, False, True])
check('which isinstance asks', [isinstance(X(), Own2) for _ in range(4)][-1] in (True, False) and len(log) > 4, True)


class Meta3(ABCMeta):
    pass


class Late(metaclass=Meta3):
    pass


check('before a check is assigned', twice(lambda: isinstance(X(), Late)), (False, False))
Meta3.__instancecheck__ = lambda cls, obj: True
check('after', twice(lambda: isinstance(X(), Late)), (True, True))
del Meta3.__instancecheck__
check('deleted again', twice(lambda: isinstance(X(), Late)), (False, False))

# type's own check does not ask the ABC.
check("type's check", [isinstance({}, Mapping), type.__instancecheck__(Mapping, {}),
                       type.__subclasscheck__(Mapping, dict), issubclass(dict, Mapping)],
      [True, False, False, True])


@typing.runtime_checkable
class Proto(typing.Protocol):
    def ping(self): ...


check('a protocol', twice(lambda: (isinstance(Ping(), Proto), isinstance(Pong(), Proto))), ((True, False),) * 2)
p = Pong()
before = isinstance(p, Proto)
p.ping = lambda: None
check('a protocol looks at the instance', (before, isinstance(p, Proto)), (False, True))


class HasLen:
    def __len__(self):
        return 0


check('structural ABCs', twice(lambda: (isinstance(HasLen(), Sized), isinstance(HasLen(), Iterable))), ((True, False),) * 2)
check('tuples and unions', twice(lambda: (isinstance({}, (Sequence, Mapping)), isinstance([], Sequence | Mapping),
                                          isinstance(5, (Sequence, Mapping)))), ((True, True, False),) * 2)


def refused(f):
    try:
        return f()
    except TypeError as e:
        return str(e)


check('issubclass of an instance', twice(lambda: refused(lambda: issubclass(5, Mapping))),
      ('issubclass() arg 1 must be a class',) * 2)
check('a class is an instance of its metaclass only', twice(lambda: (isinstance(dict, Mapping), isinstance(X, Hashable))),
      ((False, True),) * 2)

token = get_cache_token()


class More:
    pass


check('MutableMapping before', isinstance(More(), Mapping), False)
MutableMapping.register(More)
check('Mapping after MutableMapping registers', isinstance(More(), Mapping), True)
check('the token moved', get_cache_token() != token, True)


def mismatches():
    return ['%s: got %r, want %r' % r for r in RESULTS if r[1] != r[2]]


if __name__ == '__main__':
    for name, got, want in RESULTS:
        ok = got == want
        print('OK  ' if ok else 'FAIL', name, '' if ok else (got, want))

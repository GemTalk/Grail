"""A class's __setattr__, read through the class, is object's slot wrapper (#3169).

CPython searches a class's MRO before its metaclass, so ``C.__setattr__'' for a
class that defines none is ``object.__setattr__'': a wrapper_descriptor whose
signature is (self, name, value, /).  Grail answered object class's helper
for the unbound call bound to C, a builtin_function_or_method, because that
helper's selector spells like the varargs form of __setattr__.

Called on a CLASS, object's __setattr__ refuses it, as CPython's hackcheck
does, whether it is called directly or read into a variable first.  CPython's
object.__delattr__ refuses a class too, but in Grail type.__delattr__ is still
the same handle as object.__delattr__, so it cannot refuse yet (#3169); the
rows here check only that type.__delattr__ deletes from a class.

EXPECTED is CPython 3.14's output, printed by ``--emit''; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import dataclasses
import enum
import inspect
import sys

r = {}


def err(thunk):
    try:
        return thunk()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class P:
    pass


class Sub(P):
    pass


class M(type):
    pass


class Q(metaclass=M):
    pass


class Color(enum.Enum):
    RED = 1


@dataclasses.dataclass
class D:
    x: int = 0


p = P()

# Read through every kind of class: object's slot wrapper, the same object.
for label, owner in [('object', object), ('P', P), ('Sub', Sub), ('Q', Q),
                     ('int', int), ('bool', bool), ('str', str), ('list', list),
                     ('dict', dict), ('tuple', tuple), ('float', float),
                     ('bytes', bytes), ('frozenset', frozenset),
                     ('NoneType', type(None)), ('ValueError', ValueError),
                     ('Color', Color), ('D', D)]:
    # A Python class over a built-in reads object's slots as other handles
    # (#3230), which affects Color: its read is checked by type alone.
    if label != 'Color':
        r['%s.__setattr__ is object.__setattr__' % label] = err(
            lambda owner=owner: owner.__setattr__ is object.__setattr__)
    r['type(%s.__setattr__)' % label] = err(
        lambda owner=owner: type(owner.__setattr__).__name__)

r['vars(object)[__setattr__] is object.__setattr__'] = err(
    lambda: vars(object)['__setattr__'] is object.__setattr__)
r['repr(P.__setattr__)'] = err(lambda: repr(P.__setattr__))
r['P.__setattr__.__objclass__ is object'] = err(lambda: P.__setattr__.__objclass__ is object)
r['P.__setattr__.__name__'] = err(lambda: P.__setattr__.__name__)
r['P.__setattr__.__qualname__'] = err(lambda: P.__setattr__.__qualname__)
r['signature(P.__setattr__)'] = err(lambda: str(inspect.signature(P.__setattr__)))
r['signature(int.__setattr__)'] = err(lambda: str(inspect.signature(int.__setattr__)))
r['hasattr(P.__setattr__, __get__)'] = err(lambda: hasattr(P.__setattr__, '__get__'))
r['P.__setattr__.__get__(p).__self__ is p'] = err(lambda: P.__setattr__.__get__(p).__self__ is p)
r['__setattr__ in vars(P)'] = err(lambda: '__setattr__' in vars(P))
r['P.__delattr__ is object.__delattr__'] = err(lambda: P.__delattr__ is object.__delattr__)


# A class that defines its own __setattr__ keeps it, and so do its subclasses.
class T:
    def __setattr__(self, name, value):
        object.__setattr__(self, name, value * 2)


class U(T):
    pass


r['type(T.__setattr__)'] = err(lambda: type(T.__setattr__).__name__)
r['T.__setattr__ is vars(T)[__setattr__]'] = err(lambda: T.__setattr__ is vars(T)['__setattr__'])
r['U.__setattr__ is T.__setattr__'] = err(lambda: U.__setattr__ is T.__setattr__)


def t_store():
    t = T()
    t.a = 2
    return t.a


r['T().a = 2 stores 4'] = err(t_store)

# Calls through the read.
s = object.__setattr__
r['s(p, "a", 1)'] = err(lambda: s(p, 'a', 1))
r['p.a'] = err(lambda: p.a)
r['s(P, "b", 2)'] = err(lambda: s(P, 'b', 2))
r['hasattr(P, "b")'] = err(lambda: hasattr(P, 'b'))
r['object.__setattr__(P, "b", 2)'] = err(lambda: object.__setattr__(P, 'b', 2))
r['P.__setattr__(P, "b", 2)'] = err(lambda: P.__setattr__(P, 'b', 2))
r['P.__setattr__(p, "c", 3)'] = err(lambda: P.__setattr__(p, 'c', 3))
r['p.c'] = err(lambda: p.c)
r['s(p, 1, 2)'] = err(lambda: s(p, 1, 2))
r['object.__setattr__.__get__(p)("d", 4)'] = err(lambda: object.__setattr__.__get__(p)('d', 4))
r['p.d'] = err(lambda: p.d)
r['int.__setattr__(p, "e", 5)'] = err(lambda: int.__setattr__(p, 'e', 5))
r['p.e'] = err(lambda: p.e)


# object's __setattr__ read into a variable steps around a class's own.
class F:
    def __setattr__(self, name, value):
        raise AttributeError('frozen')


f = F()
r['s(f, "x", 1)'] = err(lambda: s(f, 'x', 1))
r['f.x'] = err(lambda: f.x)
r['f.y = 2'] = err(lambda: setattr(f, 'y', 2))


@dataclasses.dataclass(frozen=True)
class Frozen:
    x: int = 0


r['Frozen(1).x'] = err(lambda: Frozen(1).x)
r['Frozen(1).x = 2'] = err(lambda: setattr(Frozen(1), 'x', 2))


# A metaclass stores through type's __setattr__; object's refuses a class.
class Upper(type):
    def __setattr__(cls, name, value):
        type.__setattr__(cls, name, value.upper())


class R(metaclass=Upper):
    pass


def r_store():
    R.x = 'a'
    return R.x


r['metaclass storing through type.__setattr__'] = err(r_store)


class Bypass(type):
    def __setattr__(cls, name, value):
        object.__setattr__(cls, name, value)


class R2(metaclass=Bypass):
    pass


def r2_store():
    R2.x = 1


r['metaclass storing through object.__setattr__'] = err(r2_store)

_object_setattr = object.__setattr__


class BypassRead(type):
    def __setattr__(cls, name, value):
        _object_setattr(cls, name, value)


class R3(metaclass=BypassRead):
    pass


def r3_store():
    R3.x = 1


r['metaclass storing through object.__setattr__ read first'] = err(r3_store)

# type.__delattr__ is how a metaclass deletes from a class.
fd = object.__delattr__
P.k = 1
r['type.__delattr__(P, "k")'] = err(lambda: type.__delattr__(P, 'k'))
r['hasattr(P, "k") after type.__delattr__'] = err(lambda: hasattr(P, 'k'))
p.g = 6
r['fd(p, "g")'] = err(lambda: fd(p, 'g'))
r['hasattr(p, "g")'] = err(lambda: hasattr(p, 'g'))

EXPECTED = {
    'object.__setattr__ is object.__setattr__': True,
    'type(object.__setattr__)': 'wrapper_descriptor',
    'P.__setattr__ is object.__setattr__': True,
    'type(P.__setattr__)': 'wrapper_descriptor',
    'Sub.__setattr__ is object.__setattr__': True,
    'type(Sub.__setattr__)': 'wrapper_descriptor',
    'Q.__setattr__ is object.__setattr__': True,
    'type(Q.__setattr__)': 'wrapper_descriptor',
    'int.__setattr__ is object.__setattr__': True,
    'type(int.__setattr__)': 'wrapper_descriptor',
    'bool.__setattr__ is object.__setattr__': True,
    'type(bool.__setattr__)': 'wrapper_descriptor',
    'str.__setattr__ is object.__setattr__': True,
    'type(str.__setattr__)': 'wrapper_descriptor',
    'list.__setattr__ is object.__setattr__': True,
    'type(list.__setattr__)': 'wrapper_descriptor',
    'dict.__setattr__ is object.__setattr__': True,
    'type(dict.__setattr__)': 'wrapper_descriptor',
    'tuple.__setattr__ is object.__setattr__': True,
    'type(tuple.__setattr__)': 'wrapper_descriptor',
    'float.__setattr__ is object.__setattr__': True,
    'type(float.__setattr__)': 'wrapper_descriptor',
    'bytes.__setattr__ is object.__setattr__': True,
    'type(bytes.__setattr__)': 'wrapper_descriptor',
    'frozenset.__setattr__ is object.__setattr__': True,
    'type(frozenset.__setattr__)': 'wrapper_descriptor',
    'NoneType.__setattr__ is object.__setattr__': True,
    'type(NoneType.__setattr__)': 'wrapper_descriptor',
    'ValueError.__setattr__ is object.__setattr__': True,
    'type(ValueError.__setattr__)': 'wrapper_descriptor',
    'type(Color.__setattr__)': 'wrapper_descriptor',
    'D.__setattr__ is object.__setattr__': True,
    'type(D.__setattr__)': 'wrapper_descriptor',
    'vars(object)[__setattr__] is object.__setattr__': True,
    'repr(P.__setattr__)': "<slot wrapper '__setattr__' of 'object' objects>",
    'P.__setattr__.__objclass__ is object': True,
    'P.__setattr__.__name__': '__setattr__',
    'P.__setattr__.__qualname__': 'object.__setattr__',
    'signature(P.__setattr__)': '(self, name, value, /)',
    'signature(int.__setattr__)': '(self, name, value, /)',
    'hasattr(P.__setattr__, __get__)': True,
    'P.__setattr__.__get__(p).__self__ is p': True,
    '__setattr__ in vars(P)': False,
    'P.__delattr__ is object.__delattr__': True,
    'type(T.__setattr__)': 'function',
    'T.__setattr__ is vars(T)[__setattr__]': True,
    'U.__setattr__ is T.__setattr__': True,
    'T().a = 2 stores 4': 4,
    's(p, "a", 1)': None,
    'p.a': 1,
    's(P, "b", 2)': "TypeError: can't apply this __setattr__ to type object",
    'hasattr(P, "b")': False,
    'object.__setattr__(P, "b", 2)': "TypeError: can't apply this __setattr__ to type object",
    'P.__setattr__(P, "b", 2)': "TypeError: can't apply this __setattr__ to type object",
    'P.__setattr__(p, "c", 3)': None,
    'p.c': 3,
    's(p, 1, 2)': "TypeError: attribute name must be string, not 'int'",
    'object.__setattr__.__get__(p)("d", 4)': None,
    'p.d': 4,
    'int.__setattr__(p, "e", 5)': None,
    'p.e': 5,
    's(f, "x", 1)': None,
    'f.x': 1,
    'f.y = 2': 'AttributeError: frozen',
    'Frozen(1).x': 1,
    'Frozen(1).x = 2': "FrozenInstanceError: cannot assign to field 'x'",
    'metaclass storing through type.__setattr__': 'A',
    'metaclass storing through object.__setattr__': "TypeError: can't apply this __setattr__ to Bypass object",
    'metaclass storing through object.__setattr__ read first': "TypeError: can't apply this __setattr__ to BypassRead object",
    'type.__delattr__(P, "k")': None,
    'hasattr(P, "k") after type.__delattr__': False,
    'fd(p, "g")': None,
    'hasattr(p, "g")': False,
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in r.items()}


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k, v in RESULTS.items():
            print('%-4s %s' % ('OK' if v is True else 'FAIL', k), '' if v is True else v)

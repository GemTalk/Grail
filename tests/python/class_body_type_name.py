"""A class body's ``__name__`` and ``__qualname__`` do not rename the class.

CPython's class reads both from type's data descriptors, which win over the
class's own namespace.  So ``class A: __name__ = 42`` leaves ``A.__name__``
'A', and the 42 is an ordinary class attribute that an instance and
``A.__dict__`` see.  A body's ``__qualname__`` must be a str, and type.__new__
takes it out of the namespace to make it the class's qualified name.
``type(name, bases, ns)`` treats its namespace the same way.

Grail compiled a body's ``__name__`` to an accessor pair that answered for
the class, so ``A.__name__`` was 42, a subclass's was 42 too, and ``A.__name__
= 'Y'`` rewrote ``A.__dict__['__name__']``.  pydoc reads the class's name to
document an instance, and failed (test_pydoc test_non_str_name, #2838).

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import enum
import pydoc
import sys

r = {}


def err(thunk):
    try:
        return thunk()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class A:
    __name__ = 42
    __qualname__ = 'Q'


r['A.__name__'] = A.__name__
r['A().__name__'] = A().__name__
r["type.__dict__['__name__'].__get__(A)"] = type.__dict__['__name__'].__get__(A)
r["A.__dict__['__name__']"] = A.__dict__['__name__']
r["'__qualname__' in A.__dict__"] = '__qualname__' in A.__dict__
r['A.__qualname__'] = A.__qualname__
r['repr(A)'] = repr(A).replace(__name__, 'M')
r["hasattr(A(), '__qualname__')"] = hasattr(A(), '__qualname__')


class B(A):
    pass


r['B.__name__'] = B.__name__
r['B().__name__'] = B().__name__
r['B.__qualname__'] = B.__qualname__


class C:
    __name__ = 'X'


C.__name__ = 'Y'
r['C.__name__ after assignment'] = C.__name__
r["C.__dict__['__name__'] after assignment"] = C.__dict__['__name__']
r['C().__name__ after assignment'] = C().__name__


class D:
    pass


D.__name__ = 'E'
r['D.__name__ assigned without a body binding'] = D.__name__
r["'__name__' in D.__dict__"] = '__name__' in D.__dict__


class Reads:
    before = __name__
    __name__ = 42
    after = __name__


r['body read before the binding'] = Reads.before.replace(__name__, 'M')
r['body read after the binding'] = Reads.after


class Chain:
    __name__ = y = 5


r['__name__ = y = 5'] = (Chain.__name__, Chain.y, Chain().__name__)


class Chain2:
    y = __name__ = 6


r['y = __name__ = 6'] = (Chain2.__name__, Chain2.y, Chain2().__name__)


class Cond:
    if True:
        __name__ = 7


r['a conditional binding'] = (Cond.__name__, Cond().__name__)


def make():
    class N:
        __qualname__ = 'Z.N'
    return N


N = make()
r['a function-local class with __qualname__'] = (N.__qualname__, N.__name__, '__qualname__' in N.__dict__)


class Outer:
    class Inner:
        __qualname__ = 'Elsewhere'
        q = __qualname__


r['a nested class with __qualname__'] = (Outer.Inner.__qualname__, Outer.Inner.q)


def bad_qualname():
    class Bad:
        __qualname__ = 42
    return Bad


r['__qualname__ = 42'] = err(bad_qualname)

def type_with_both_names():
    T = type('T', (), {'__name__': 42, '__qualname__': 'TQ'})
    return (T.__name__, T.__qualname__, T().__name__, '__qualname__' in T.__dict__)


r["type() with '__name__' and '__qualname__'"] = err(type_with_both_names)
r["type() with '__qualname__': 5"] = err(lambda: type('T2', (), {'__qualname__': 5}))


ns = {'__name__': 'modname'}
exec("class A:\n    b = __name__\n    __name__ = 42\n    a = __name__\n"
     "    __qualname__ = 'QQ'\n    q = __qualname__\n", ns)
XA = ns['A']
r['a class body run by exec'] = (XA.__name__, XA().__name__, XA.b, XA.a, XA.__qualname__, XA.q,
                                 '__qualname__' in XA.__dict__)


def make_local():
    class L:
        __name__ = 'l'
        z = __name__
    return L


L = make_local()
r['a function-local class with __name__'] = (L.__name__, L.z, L().__name__)

class Meta(type):
    def __new__(m, name, bases, ns):
        r['what the metaclass namespace holds'] = sorted(k for k in ns if k in ('__name__', '__qualname__'))
        return super().__new__(m, name, bases, ns)


class WithMeta(metaclass=Meta):
    __name__ = 'mm'
    __qualname__ = 'MQ'


r['with a metaclass'] = (WithMeta.__name__, WithMeta.__qualname__, WithMeta().__name__)


class NamedInt(int):
    __qualname__ = 'NamedInt'


class NEI(NamedInt, enum.Enum):
    __qualname__ = 'NEI'
    x = 1


r['an enum with __qualname__'] = (NEI.__qualname__, NEI.__name__, repr(NEI.x))


class S:
    __name__ = 'snm'


r["'__name__' in dir(S())"] = '__name__' in dir(S())
r["vars(S)['__name__']"] = vars(S)['__name__']


class P:
    __name__ = 42


r['pydoc of an instance whose class binds __name__ = 42'] = err(lambda: pydoc.render_doc(P()).splitlines()[0].replace(__name__, 'M'))

EXPECTED = {
    'A.__name__': 'A',
    'A().__name__': 42,
    "type.__dict__['__name__'].__get__(A)": 'A',
    "A.__dict__['__name__']": 42,
    "'__qualname__' in A.__dict__": False,
    'A.__qualname__': 'Q',
    'repr(A)': "<class 'M.Q'>",
    "hasattr(A(), '__qualname__')": False,
    'B.__name__': 'B',
    'B().__name__': 42,
    'B.__qualname__': 'B',
    'C.__name__ after assignment': 'Y',
    "C.__dict__['__name__'] after assignment": 'X',
    'C().__name__ after assignment': 'X',
    'D.__name__ assigned without a body binding': 'E',
    "'__name__' in D.__dict__": False,
    'body read before the binding': 'M',
    'body read after the binding': 42,
    '__name__ = y = 5': ('Chain', 5, 5),
    'y = __name__ = 6': ('Chain2', 6, 6),
    'a conditional binding': ('Cond', 7),
    'a function-local class with __qualname__': ('Z.N', 'N', False),
    'a nested class with __qualname__': ('Elsewhere', 'Elsewhere'),
    '__qualname__ = 42': 'TypeError: type __qualname__ must be a str, not int',
    "type() with '__name__' and '__qualname__'": ('T', 'TQ', 42, False),
    "type() with '__qualname__': 5": 'TypeError: type __qualname__ must be a str, not int',
    'a class body run by exec': ('A', 42, 'modname', 42, 'QQ', 'QQ', False),
    'a function-local class with __name__': ('L', 'l', 'l'),
    'what the metaclass namespace holds': ['__name__', '__qualname__'],
    'with a metaclass': ('WithMeta', 'MQ', 'mm'),
    'an enum with __qualname__': ('NEI', 'NEI', '<NEI.x: 1>'),
    "'__name__' in dir(S())": True,
    "vars(S)['__name__']": 'snm',
    'pydoc of an instance whose class binds __name__ = 42': 'Python Library Documentation: P in module M object',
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

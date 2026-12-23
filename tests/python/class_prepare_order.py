"""The names a ``__prepare__`` mapping already holds lead the class ``__dict__`` (#2841).

CPython's ``type.__new__`` copies the class namespace into the class dict in
its insertion order, so a name ``__prepare__`` put in the mapping before the
body ran comes first -- ahead of ``__module__`` and of everything the body
binds -- unless the body deletes it, and a name deleted and bound again goes
to the end, as in any dict.  Grail took the order from the body's statements,
which never bind such a name, so it came last: ``['keep', 'pre']`` where
CPython gives ``['pre', 'keep']``.

Checked here: a dict with entries; entries the body binds again, deletes, or
deletes and binds again; a mapping that already holds ``__module__``; bindings
in ``try`` / ``for`` / a nested class; a docstring; an empty body; a nested and
a function-local class; a metaclass whose ``__new__`` passes the namespace on;
a non-dict mapping (``collections.OrderedDict`` and a ``UserDict`` copied by the
metaclass); and ``locals()`` read inside the body, for a dict and a
``UserDict``.

Controls, already right and kept so: an enum's members and their order; a
class whose namespace starts empty; and that neither Grail's own record nor
an ``__annotations_cache__`` shows in ``__dict__`` (the metaclass path read
the class's annotations, which cached them there).

Not checked: a subclass that INHERITS such a metaclass, whose ``__prepare__``
Grail does not call (#2745), and ``type(name, bases, ns)``'s order.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import collections
import enum
import sys

SKIP = ('__dict__', '__weakref__', '__static_attributes__', '__doc__')


def own(cls):
    return [k for k in vars(cls) if k not in SKIP]


class M(type):
    @classmethod
    def __prepare__(m, name, bases, **kw):
        return {'pre': 1, 'pre2': 2}


class Entries(metaclass=M):
    keep = 1


class Defs(metaclass=M):
    def f(self):
        pass


class Rebound(metaclass=M):
    a = 1
    pre = 10
    del pre2
    b = 2


class DeletedAndBound(metaclass=M):
    del pre
    a = 1
    pre = 3


class DeletedFirst(metaclass=M):
    del pre
    pre = 3
    a = 1


class Forms(metaclass=M):
    a = 1

    class Inner:
        pass
    try:
        t = 1
    except Exception:
        pass
    for i in range(1):
        pass
    pre = 5


class Documented(metaclass=M):
    "doc"
    keep = 1


class Empty(metaclass=M):
    pass


class Outer:
    class Nested(metaclass=M):
        y = 2


def local_class():
    class Local(metaclass=M):
        z = 3
    return Local


class Seen(metaclass=M):
    x = 1
    seen = list(locals())


class ModFirst(type):
    @classmethod
    def __prepare__(m, name, bases, **kw):
        return {'__module__': 'elsewhere', 'pre': 1}


class HoldsModule(metaclass=ModFirst):
    keep = 1


class PassesOn(type):
    @classmethod
    def __prepare__(m, name, bases, **kw):
        return {'pre': 1}

    def __new__(m, name, bases, ns, **kw):
        return super().__new__(m, name, bases, ns)


class ViaNew(metaclass=PassesOn):
    keep = 1

    def f(self):
        pass


class Ordered(type):
    @classmethod
    def __prepare__(m, name, bases, **kw):
        return collections.OrderedDict(pre=1)


class FromOrderedDict(metaclass=Ordered):
    keep = 1
    seen = list(locals())


class UD(collections.UserDict):
    pass


class Copies(type):
    @classmethod
    def __prepare__(m, name, bases, **kw):
        return UD(pre=1)

    def __new__(m, name, bases, ns):
        return super().__new__(m, name, bases, dict(ns))


class FromUserDict(metaclass=Copies):
    keep = 1
    seen = list(locals())


class Plain(type):
    def __new__(m, name, bases, ns):
        return super().__new__(m, name, bases, ns)


class StartsEmpty(metaclass=Plain):
    keep = 1


class Color(enum.Enum):
    RED = 1
    GREEN = 2

    def m(self):
        pass


def _results():
    return {
        'entries': own(Entries),
        'defs': own(Defs),
        'rebound': (own(Rebound), Rebound.pre),
        'deleted and bound': own(DeletedAndBound),
        'deleted first': own(DeletedFirst),
        'forms': (own(Forms), Forms.pre),
        'documented': [k for k in vars(Documented) if k not in SKIP[:3]],
        'empty': own(Empty),
        'nested': own(Outer.Nested),
        'local': own(local_class()),
        'locals in body': Seen.seen,
        'locals then dict': own(Seen),
        'holds __module__': (own(HoldsModule), HoldsModule.__module__ == __name__),
        'via __new__': own(ViaNew),
        'OrderedDict': own(FromOrderedDict),
        'OrderedDict locals': FromOrderedDict.seen,
        'UserDict': own(FromUserDict),
        'UserDict locals': FromUserDict.seen,
        'starts empty': own(StartsEmpty),
        'enum members': list(Color.__members__),
        'enum member entries': [k for k in vars(Color) if k in ('RED', 'GREEN')],
        'no internal names': [k for k in vars(Entries) if k.startswith('___')]
                             + [k for k in vars(ViaNew) if k.startswith('___')],
        'no annotations cache': ['__annotations_cache__' in vars(c)
                                 for c in (Entries, ViaNew, StartsEmpty)],
    }


EXPECTED = {
    'entries': ['pre', 'pre2', '__module__', '__firstlineno__', 'keep'],
    'defs': ['pre', 'pre2', '__module__', '__firstlineno__', 'f'],
    'rebound': (['pre', '__module__', '__firstlineno__', 'a', 'b'], 10),
    'deleted and bound': ['pre2', '__module__', '__firstlineno__', 'a', 'pre'],
    'deleted first': ['pre2', '__module__', '__firstlineno__', 'pre', 'a'],
    'forms': (['pre', 'pre2', '__module__', '__firstlineno__', 'a', 'Inner', 't', 'i'], 5),
    'documented': ['pre', 'pre2', '__module__', '__firstlineno__', '__doc__', 'keep'],
    'empty': ['pre', 'pre2', '__module__', '__firstlineno__'],
    'nested': ['pre', 'pre2', '__module__', '__firstlineno__', 'y'],
    'local': ['pre', 'pre2', '__module__', '__firstlineno__', 'z'],
    'locals in body': ['pre', 'pre2', '__module__', '__qualname__', '__firstlineno__', 'x'],
    'locals then dict': ['pre', 'pre2', '__module__', '__firstlineno__', 'x', 'seen'],
    'holds __module__': (['__module__', 'pre', '__firstlineno__', 'keep'], True),
    'via __new__': ['pre', '__module__', '__firstlineno__', 'keep', 'f'],
    'OrderedDict': ['pre', '__module__', '__firstlineno__', 'keep', 'seen'],
    'OrderedDict locals': ['pre', '__module__', '__qualname__', '__firstlineno__', 'keep'],
    'UserDict': ['pre', '__module__', '__firstlineno__', 'keep', 'seen'],
    'UserDict locals': ['pre', '__module__', '__qualname__', '__firstlineno__', 'keep'],
    'starts empty': ['__module__', '__firstlineno__', 'keep'],
    'enum members': ['RED', 'GREEN'],
    'enum member entries': ['RED', 'GREEN'],
    'no internal names': [],
    'no annotations cache': [False, False, False],
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

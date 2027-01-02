"""The ``__class__`` cell of a lambda written in a class body (#3682).

A lambda that loads ``super`` or ``__class__`` in a class body closes over the
class's ``__class__`` cell, as a method does (PEP 3135).  Grail's lambda read
the right class and listed no free variable, so ``dataclass(slots=True)`` and
``inspect.getclosurevars`` could not find the cell.

Also here: a class-body lambda's cell over a variable of the enclosing function
held the first call's value, and ``f.__closure__`` was a new tuple at each read.

Every EXPECTED value is CPython 3.14.8's own answer (``--emit``).
"""

import dataclasses
import inspect
import sys

r = {}


def cells(f):
    "The free variables of f, and what its cells hold (a class by its name)."
    held = []
    for c in f.__closure__ or ():
        try:
            held.append(getattr(c.cell_contents, '__name__', c.cell_contents))
        except ValueError as e:
            held.append(str(e))
    return f.__code__.co_freevars, held


class Base:
    def m(self):
        return 'base'


class Sub(Base):
    calls_super = lambda self: super().m()
    reads_class = lambda self: __class__
    nested = lambda self: (lambda: __class__)
    nested_super = lambda self: (lambda s: super().m())
    early = cells(lambda: __class__)
    in_list = [lambda self: __class__]
    in_listcomp = [(lambda self: __class__) for i in range(2)]
    in_genexp = tuple((lambda self: __class__) for i in range(2))
    in_default = lambda self, x=lambda: __class__: x
    in_call = property(lambda self: super().m())
    uses_neither = lambda self: self

    def method(self, f=lambda: __class__):
        return __class__, f

    def kwonly(self, *, f=lambda: super):
        return f


s = Sub()
for name in ('calls_super', 'reads_class', 'nested', 'nested_super',
             'in_default', 'uses_neither'):
    r[name] = cells(getattr(Sub, name))
r['early'] = Sub.early
r['in_list'] = cells(Sub.in_list[0])
r['in_listcomp'] = cells(Sub.in_listcomp[1])
r['in_genexp'] = cells(Sub.in_genexp[1])
r['in_call'] = cells(Sub.in_call.fget)
r['the nested lambda'] = cells(s.nested()), s.nested()() is Sub
r['the nested lambda with super'] = cells(s.nested_super()), s.nested_super()(s)
r['the default'] = cells(s.in_default()), s.in_default()() is Sub
r["a method's default"] = cells(s.method()[1]), s.method()[1]() is Sub
r["a method's keyword default"] = cells(s.kwonly())
r['getclosurevars'] = sorted(inspect.getclosurevars(Sub.reads_class).nonlocals)

cell = Sub.method.__closure__[0]
r["it is the methods' cell"] = [f.__closure__[0] is cell for f in (
    Sub.calls_super, Sub.reads_class, Sub.in_list[0], Sub.in_listcomp[1],
    Sub.in_genexp[1], s.nested(), s.method()[1])]
r['one tuple'] = Sub.reads_class.__closure__ is Sub.reads_class.__closure__


class Written:
    f = lambda self: __class__

    def m(self):
        return __class__


Written.f.__closure__[0].cell_contents = Base
r['a write is seen'] = Written().f().__name__, Written().m().__name__


@dataclasses.dataclass(slots=True)
class Slotted:
    x: int = 1
    f = lambda self: __class__


@dataclasses.dataclass(slots=True)
class SlottedWithMethod:
    x: int = 1
    f = lambda self: __class__
    g = lambda self: super().__init__

    def m(self):
        return __class__


r['slots'] = Slotted().f() is Slotted, Slotted.f.__closure__[0].cell_contents is Slotted
o = SlottedWithMethod()
r['slots and a method'] = (o.f() is type(o), o.m() is type(o),
                           o.g().__self__ is o,
                           type(o).f.__closure__[0] is type(o).m.__closure__[0])


def make(n):
    class Local(Base):
        both = lambda self: (super().m(), n)
        only_n = lambda self: (n, late)
        only_class = lambda self: __class__
        default = lambda self, k=n: (k, n)
    late = n * 10
    n += 5
    return Local


one, two = make(1), make(2)
for name in ('both', 'only_n', 'only_class', 'default'):
    r['local ' + name] = [(cells(getattr(c, name)), name == 'only_class' or getattr(c(), name)())
                          for c in (one, two)]
r['local class'] = [c.only_class.__closure__[0].cell_contents is c and c().only_class() is c
                    for c in (one, two)]
r['local, one tuple'] = [c.both.__closure__ is c.both.__closure__ for c in (one, two)]

ns = {}
exec('class X:\n f = lambda self: __class__\n g = lambda self: super().__repr__\n', ns)
X = ns['X']
r['exec'] = cells(X.f), cells(X.g), X().f() is X


def outer():
    v = 1

    def inner():
        return v
    return inner


f = outer()
r['a def, one tuple'] = f.__closure__ is f.__closure__, type(f.__closure__).__name__

EXPECTED = {
    'calls_super': (('__class__',), ['Sub']),
    'reads_class': (('__class__',), ['Sub']),
    'nested': (('__class__',), ['Sub']),
    'nested_super': (('__class__',), ['Sub']),
    'in_default': ((), []),
    'uses_neither': ((), []),
    'early': (('__class__',), ['Cell is empty']),
    'in_list': (('__class__',), ['Sub']),
    'in_listcomp': (('__class__',), ['Sub']),
    'in_genexp': (('__class__',), ['Sub']),
    'in_call': (('__class__',), ['Sub']),
    'the nested lambda': ((('__class__',), ['Sub']), True),
    'the nested lambda with super': ((('__class__',), ['Sub']), 'base'),
    'the default': ((('__class__',), ['Sub']), True),
    "a method's default": ((('__class__',), ['Sub']), True),
    "a method's keyword default": (('__class__',), ['Sub']),
    'getclosurevars': ['__class__'],
    "it is the methods' cell": [True, True, True, True, True, True, True],
    'one tuple': True,
    'a write is seen': ('Base', 'Base'),
    'slots': (True, True),
    'slots and a method': (True, True, True, True),
    'local both': [((('__class__', 'n'), ['Local', 6]), ('base', 6)), ((('__class__', 'n'), ['Local', 7]), ('base', 7))],
    'local only_n': [((('late', 'n'), [10, 6]), (6, 10)), ((('late', 'n'), [20, 7]), (7, 20))],
    'local only_class': [((('__class__',), ['Local']), True), ((('__class__',), ['Local']), True)],
    'local default': [((('n',), [6]), (1, 6)), ((('n',), [7]), (2, 7))],
    'local class': [True, True],
    'local, one tuple': [True, True],
    'exec': ((('__class__',), ['X']), (('__class__',), ['X']), True),
    'a def, one tuple': (True, 'tuple'),
}


def mismatches():
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        for k, v in r.items():
            print('    %r: %r,' % (k, v))
        sys.exit(0)
    for k in EXPECTED:
        print('%-4s %r: %r' % ('OK' if r.get(k) == EXPECTED[k] else 'DIFF', k, r.get(k)))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-4s %s is not in EXPECTED' % ('DIFF', extra))

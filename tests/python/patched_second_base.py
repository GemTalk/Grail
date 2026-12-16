"""Fixture: a method a class copied from a SECOND base can still be replaced.

For ``class MI(Plain, S)`` Grail's superclass chain is MI, Plain, object, and
S's compiled methods are copied onto MI when MI is made.  A direct call ran
MI's copy whatever was assigned afterwards: ``S.m = f`` (a mixin patched in a
test), ``MI.m = f``, or ``o.m = f`` on one instance.  So did an attribute read,
because the copy was taken for a def of MI's own.

A copy belongs to the class it came from, and the MRO says when that is the
class to ask.

Every check holds under CPython 3.14.
"""

import functools
import itertools
from unittest import mock


r = {}
expected = {}


def check(name, thunk, want):
    expected[name] = want
    try:
        r[name] = thunk()
    except Exception as e:
        r[name] = '%s: %s' % (type(e).__name__, e)


class Plain:
    def __init__(self):
        self.a = 1


def mixin():
    """A fresh second base, so each group patches a class of its own."""
    class S:
        def none(self):
            return 'none'

        def one(self, x):
            return ('one', x)

        def opt(self, x=5):
            return ('opt', x)

        def star(self, *a, **k):
            return ('star', a, k)

        def inside(self):
            return (self.none(), self.one(1), self.opt(), self.opt(x=2))

        @classmethod
        def cm(cls, x):
            return ('cm', cls.__name__, x)

        @staticmethod
        def sm(x):
            return ('sm', x)

        @property
        def prop(self):
            return 'prop'
    return S


def calls(o):
    return (o.none(), o.one(1), o.one(x=2), o.opt(), o.opt(3), o.opt(x=4),
            o.star(1, b=2), o.inside())


ORIGINAL = ('none', ('one', 1), ('one', 2), ('opt', 5), ('opt', 3), ('opt', 4),
            ('star', (1,), {'b': 2}), ('none', ('one', 1), ('opt', 5), ('opt', 2)))
PATCHED = ('NONE', ('ONE', 1), ('ONE', 2), ('OPT', 6), ('OPT', 3), ('OPT', 4),
           ('STAR', (1,), {'b': 2}), ('NONE', ('ONE', 1), ('OPT', 6), ('OPT', 2)))

NEW = {
    'none': lambda self: 'NONE',
    'one': lambda self, x: ('ONE', x),
    'opt': lambda self, x=6: ('OPT', x),
    'star': lambda self, *a, **k: ('STAR', a, k),
}


def put(target, values):
    old = {k: vars(target).get(k) for k in values}
    for k, v in values.items():
        setattr(target, k, v)
    return old


# ---- the second base is patched, and put back

S = mixin()


class MI(Plain, S):
    pass


class Sub(MI):
    pass


Typed = type('Typed', (Plain, S), {})
ALL = (MI, Sub, Typed)

check('before', lambda: [calls(c()) for c in ALL], [ORIGINAL] * 3)
made = MI()
saved = put(S, NEW)
check('patched', lambda: [calls(c()) for c in ALL], [PATCHED] * 3)
check('patched, instance made before', lambda: calls(made), PATCHED)
check('patched, read from the class', lambda: (MI.one(made, 1), Sub.none(made)),
      (('ONE', 1), 'NONE'))


class Late(Plain, S):
    pass


check('class made while patched', lambda: calls(Late()), PATCHED)
put(S, saved)
check('restored', lambda: [calls(c()) for c in ALL + (Late,)], [ORIGINAL] * 4)
put(S, NEW)
check('patched again', lambda: [calls(c()) for c in ALL + (Late,)], [PATCHED] * 4)
put(S, saved)

S.cm = classmethod(lambda cls, x: ('CM', cls.__name__, x))
S.sm = staticmethod(lambda x: ('SM', x))
S.prop = property(lambda self: 'PROP')
check('classmethod', lambda: (MI.cm(1), Sub.cm(2), made.cm(3), Late.cm(4)),
      (('CM', 'MI', 1), ('CM', 'Sub', 2), ('CM', 'MI', 3), ('CM', 'Late', 4)))
check('staticmethod', lambda: (MI.sm(1), made.sm(2), Sub.sm(3)),
      (('SM', 1), ('SM', 2), ('SM', 3)))
check('property', lambda: (made.prop, Sub().prop, Late().prop), ('PROP',) * 3)


class Descriptor:
    def __get__(self, o, owner):
        return lambda x: ('got', type(o).__name__, x)


S.one = Descriptor()
check('a descriptor', lambda: (made.one(1), Sub().one(2), made.inside()[1]),
      (('got', 'MI', 1), ('got', 'Sub', 2), ('got', 'MI', 1)))
S.one = saved['one']
S.prop = property(lambda self: ('got', self._v),
                  lambda self, v: setattr(self, '_v', v))
check('property with a setter', lambda: (setattr(made, 'prop', 7), made.prop),
      (None, ('got', 7)))
Plain.prop = property(lambda self: 'nearer')
check('property of a nearer base', lambda: (made.prop, Sub().prop),
      ('nearer', 'nearer'))
del Plain.prop
check('and without it', lambda: made.prop, ('got', 7))


# ---- one instance is patched

S = mixin()


class MI(Plain, S):
    pass


class Sub(MI):
    pass


one, other, sub = MI(), MI(), Sub()
one.one = lambda x: ('mine', x)
one.none = lambda: 'mine'
sub.one = lambda x: ('subs', x)
check('instance', lambda: (one.one(1), one.one(x=2), one.none(), one.inside()[:2]),
      (('mine', 1), ('mine', 2), 'mine', ('mine', ('mine', 1))))
check('instance of a subclass', lambda: (sub.one(1), sub.inside()[:2]),
      (('subs', 1), ('none', ('subs', 1))))
check('the others keep the method', lambda: (other.one(1), Sub().one(1), other.inside()[:2]),
      (('one', 1), ('one', 1), ('none', ('one', 1))))
S.one = NEW['one']
check('instance over a patched base', lambda: (one.one(1), other.one(1), sub.one(1)),
      (('mine', 1), ('ONE', 1), ('subs', 1)))
del one.one
check('instance attribute deleted', lambda: one.one(1), ('ONE', 1))


# ---- the class itself is patched

S = mixin()


class MI(Plain, S):
    pass


class Sub(MI):
    pass


MI.one = NEW['one']
check('the class', lambda: (MI().one(1), Sub().one(1), MI().inside()[1], S().one(1)),
      (('ONE', 1), ('ONE', 1), ('ONE', 1), ('one', 1)))
del MI.one
check('the class, put back', lambda: (MI().one(1), Sub().one(1), 'one' in vars(MI)),
      (('one', 1), ('one', 1), False))
S.one = lambda self, x: ('later', x)
check('then the base', lambda: (MI().one(1), Sub().one(1)), (('later', 1), ('later', 1)))


# ---- which class the MRO asks

class Root:
    def m(self, x):
        return ('Root', x)

    def callm(self, x):
        return self.m(x)


class Left(Root):
    pass


class Right(Root):
    def m(self, x):
        return ('Right', x)


class Diamond(Left, Right):
    pass


def diamond():
    return (Diamond().m(1), Diamond().callm(2), Diamond().m(x=3))


Root.m = lambda self, x: ('ROOT', x)
check('a base after it is patched', lambda: (diamond(), Left().m(1)),
      ((('Right', 1), ('Right', 2), ('Right', 3)), ('ROOT', 1)))
Left.m = lambda self, x: ('LEFT', x)
check('a base before it is given one', diamond, (('LEFT', 1), ('LEFT', 2), ('LEFT', 3)))
del Left.m
check('and loses it', diamond, (('Right', 1), ('Right', 2), ('Right', 3)))
Right.m = lambda self, x: ('RIGHT', x)
check('its own base is patched', diamond, (('RIGHT', 1), ('RIGHT', 2), ('RIGHT', 3)))


class Bare:
    pass


class Full:
    val = 'Full'

    def m(self, x):
        return ('Full', x)

    def n(self):
        return 'Full'

    def __len__(self):
        return 3


class Both(Bare, Full):
    pass


Bare.m = lambda self, x: ('BARE', x)
Bare.n = 5
Bare.val = 'BARE'
Bare.__len__ = lambda self: 8
check('the primary base is given them later',
      lambda: (Both().m(1), Both().m(x=2), Both().n, Both.val, len(Both())),
      (('BARE', 1), ('BARE', 2), 5, 'BARE', 8))


class Own(Plain, Full):
    def m(self, x):
        return ('Own', x)


own = Own()
own.m = lambda x: ('mine', x)
Full.m = lambda self, x: ('FULL', x)
check('its own def wins', lambda: (own.m(1), Own().m(1)), (('mine', 1), ('Own', 1)))


class Third:
    def m(self, x):
        return ('Third', x)


class OwnLate(Plain, Full):
    def m(self, x):
        return ('OwnLate', x)


class ThirdFirst(Plain, Third, Full):
    pass


# Each is made after Full.m was patched, and has or finds an m nearer than it.
late = OwnLate()
late.m = lambda x: ('mine', x)
check('its own def, the base patched before', lambda: (late.m(1), OwnLate().m(1)),
      (('mine', 1), ('OwnLate', 1)))
late = ThirdFirst()
late.m = lambda x: ('mine', x)
check('a nearer second base, the farther one patched before',
      lambda: (late.m(1), ThirdFirst().m(1)), (('mine', 1), ('Third', 1)))


# One base, and the same rule: B's def is nearer than what A was given.
class A:
    def m(self, x):
        return ('A', x)

    def callm(self, x):
        return self.m(x)


class B(A):
    def m(self, x):
        return ('B', x)


A.m = lambda self, x: ('PATCHED', x)
b = B()
b.m = lambda x: ('mine', x)
check('a nearer def, one base', lambda: (b.m(1), B().m(1), B().callm(1), A().m(1)),
      (('mine', 1), ('B', 1), ('B', 1), ('PATCHED', 1)))


# ---- super()

S = mixin()


class Over(Plain, S):
    def one(self, x):
        return ('over', super().one(x))


class MI(Plain, S):
    pass


class OverCopy(MI):
    def one(self, x):
        return ('over', super().one(x))


S.one = NEW['one']
check('super', lambda: (Over().one(1), OverCopy().one(1)),
      (('over', ('ONE', 1)), ('over', ('ONE', 1))))
S.one = lambda self, x: ('again', x)
own = OverCopy()
own.one = lambda x: ('mine', x)
check('super, patched again', lambda: (own.one(1), OverCopy.one(own, 2), OverCopy().one(3)),
      (('mine', 1), ('over', ('again', 2)), ('over', ('again', 3))))


# ---- special methods

class Special:
    def __len__(self):
        return 3

    def __repr__(self):
        return 'old'

    def __eq__(self, o):
        return 'old'

    def __hash__(self):
        return 1

    def __getitem__(self, i):
        return ('old', i)

    def __add__(self, o):
        return ('old', o)

    def __call__(self, x):
        return ('old', x)

    def __iter__(self):
        return iter(['old'])

    def __bool__(self):
        return True

    def __enter__(self):
        return 'old'

    def __exit__(self, *a):
        return None

    def __init__(self, a=1):
        self.a = a


class Has(Bare, Special):
    pass


has = Has()
put(Special, {
    '__len__': lambda self: 7,
    '__repr__': lambda self: 'new',
    '__eq__': lambda self, o: 'new',
    '__hash__': lambda self: 22,
    '__getitem__': lambda self, i: ('new', i),
    '__add__': lambda self, o: ('new', o),
    '__call__': lambda self, x: ('new', x),
    '__iter__': lambda self: iter(['new']),
    '__bool__': lambda self: False,
    '__enter__': lambda self: 'new',
    '__init__': lambda self, a=4: setattr(self, 'a', a),
})


def entered(o):
    with o as e:
        return e


check('special methods',
      lambda: (repr(has), '%s' % has, has == 1, hash(has), has[1], has + 1, has(1),
               list(has), bool(has), entered(has)),
      ('new', 'new', 'new', 22, ('new', 1), ('new', 1), ('new', 1), ['new'], False, 'new'))
check('special methods by name', lambda: (has.__repr__(), has.__getitem__(1), has.__add__(1)),
      ('new', ('new', 1), ('new', 1)))
check('__init__', lambda: (Has().a, Has(9).a), (4, 9))
Special.__hash__ = None
check('__hash__ is None', lambda: hash(has), "TypeError: unhashable type: 'Has'")
Special.__hash__ = lambda self: 33
check('__hash__ again', lambda: hash(has), 33)


# ---- a decorated method, wrapped again

def tag(t):
    def deco(f):
        @functools.wraps(f)
        def wrapper(*a, **k):
            return (t, f(*a, **k))
        return wrapper
    return deco


class Deco:
    @tag('one')
    def m(self, x):
        return x

    def callm(self, x):
        return self.m(x)


class WithDeco(Plain, Deco):
    pass


check('decorated', lambda: (WithDeco().m(1), WithDeco().callm(1)), (('one', 1), ('one', 1)))
Deco.m = tag('two')(Deco.m)
check('wrapped again', lambda: (WithDeco().m(1), WithDeco().callm(1), Deco().m(1)),
      (('two', ('one', 1)),) * 3)


# ---- what a test does

S = mixin()


class MI(Plain, S):
    pass


held = MI()
captured = held.one
taken = S.one


def wrapped(self, x):
    return ('wrapped', taken(self, x))


S.one = wrapped
check('wraps the original', lambda: (held.one(1), captured(1), S().one(1)),
      (('wrapped', ('one', 1)), ('one', 1), ('wrapped', ('one', 1))))
S.one = taken
check('the original put back', lambda: (held.one(1), captured(1)), (('one', 1), ('one', 1)))

with mock.patch.object(S, 'one', return_value='base') as m:
    check('mock on the base', lambda: (held.one(1), held.inside()[1], m.call_count),
          ('base', 'base', 2))
with mock.patch.object(MI, 'one', return_value='class') as m:
    check('mock on the class', lambda: (held.one(1), S().one(1), m.call_count),
          ('class', ('one', 1), 1))
with mock.patch.object(held, 'one', wraps=held.one) as m:
    check('mock on an instance', lambda: (held.one(1), held.inside()[1], MI().one(2), m.call_count),
          (('one', 1), ('one', 1), ('one', 2), 2))
check('after the mocks', lambda: (calls(held), 'one' in vars(MI), 'one' in vars(held)),
      (ORIGINAL, False, False))


# ---- one base, patched in every order

def wrong_orders():
    """C(B(A)) and D(B), where A and D define m, after every sequence of up to
    three patches: what ``self.m()`` runs must be the instance's m, else that of
    the first class in the MRO that has one.  Answers the sequences that differ."""
    patches = ('A', 'B', 'del B', 'b', 'c', 'd')
    wrong = []
    for n in (1, 2, 3):
        for order in itertools.permutations(patches, n):
            class A:
                def m(self):
                    return 'A.m'

                def callm(self):
                    return self.m()

            class B(A):
                pass

            class C(B):
                pass

            class D(B):
                def m(self):
                    return 'D.m'

            classes = {'A': A, 'B': B, 'C': C, 'D': D}
            instances = {'b': B(), 'c': C(), 'd': D()}
            own = {'A': 'A.m', 'D': 'D.m'}
            patched = {}
            for p in order:
                if p == 'del B':
                    if own.pop('B', None):
                        del B.m
                elif p in classes:
                    classes[p].m = lambda self, p=p: 'patched ' + p
                    own[p] = 'patched ' + p
                else:
                    instances[p].m = lambda p=p: 'patched ' + p
                    patched[p] = 'patched ' + p
            for name, o in instances.items():
                inherited = next(own[c.__name__] for c in type(o).__mro__
                                 if c.__name__ in own)
                mine = patched.get(name, inherited)
                fresh = type(o)()
                if (o.callm(), fresh.callm()) != (mine, inherited):
                    wrong.append(' then '.join(order) + ': ' + name)
    return wrong


check('one base, every order', wrong_orders, [])


def mismatches():
    return ['%s: got %r, wanted %r' % (k, r[k], expected[k])
            for k in expected if r[k] != expected[k]]


if __name__ == '__main__':
    for k in expected:
        if r[k] == expected[k]:
            print('OK', k)
        else:
            print('FAIL', k, 'got', r[k], 'wanted', expected[k])

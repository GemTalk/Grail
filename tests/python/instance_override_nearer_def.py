"""One instance is given its own method; every other instance keeps its class's.

The method is decorated in a base class, so that class STORES it, and a nearer
class overrides it with a plain def.
"""
import abc
import functools
import unittest.mock

RESULTS = {}


def check(name, got, want):
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def mismatches():
    return sorted('%s -- %s' % (k, v) for k, v in RESULTS.items() if v is not True)


def raised(fn, *args):
    try:
        return fn(*args)
    except Exception as e:
        return type(e).__name__


def passes_on(f):
    @functools.wraps(f)
    def wrapper(*args, **kwargs):
        return f(*args, **kwargs)
    return wrapper


def mine(x):
    return 'mine'


# --- the def is in the parent of the instance's class ---------------------------
class Shape(abc.ABC):
    @abc.abstractmethod
    def area(self, x):
        raise NotImplementedError

    def twice(self, x):
        return self.area(x) * 2


class Square(Shape):
    def area(self, x):
        return 'square'


class Tile(Square):
    pass


one = Tile()
one.area = mine
check('abstract_own', (one.area(1), one.twice(1)), ('mine', 'minemine'))
check('abstract_other', raised(lambda: Tile().area(1)), 'square')
check('abstract_other_self_send', raised(lambda: Tile().twice(1)), 'squaresquare')
check('abstract_parent', raised(lambda: Square().twice(1)), 'squaresquare')
del one.area
check('abstract_own_deleted', raised(lambda: one.twice(1)), 'squaresquare')


# --- two defs on the way, the nearer calling super() ----------------------------
class Base:
    @passes_on
    def run(self, x):
        return 'base'

    def go(self, x):
        return self.run(x)


class Middle(Base):
    def run(self, x):
        return 'middle+' + super().run(x)


class Near(Middle):
    def run(self, x):
        return 'near+' + super().run(x)


class Leaf(Near):
    pass


class Below(Leaf):
    pass


WANT = 'near+middle+base'
for cls in (Leaf, Below, Near, Middle):
    one = cls()
    with unittest.mock.patch.object(one, 'run', return_value='mock'):
        check('super_mocked_' + cls.__name__, one.go(1), 'mock')
        check('super_others_of_' + cls.__name__,
              [raised(c().go, 1) for c in (Leaf, Below, Near, Middle, Base)],
              [WANT, WANT, WANT, 'middle+base', 'base'])
    check('super_after_' + cls.__name__, raised(one.go, 1),
          'middle+base' if cls is Middle else WANT)


# --- the nearer class stores its own too ----------------------------------------
class Stored(Middle):
    @passes_on
    def run(self, x):
        return 'stored+' + super().run(x)


class StoredLeaf(Stored):
    pass


one = StoredLeaf()
one.run = mine
check('stored_nearer', raised(StoredLeaf().go, 1), 'stored+middle+base')


# --- with a second base ---------------------------------------------------------
class Mixin:
    @passes_on
    def run(self, x):
        return 'mixin'


class Both(Near, Mixin):
    pass


class MixinFirst(Mixin, Near):
    pass


class Off(Mixin):
    def run(self, x):
        return 'off+' + super().run(x)


class BothOff(Middle, Off):
    pass


class OffFirst(Off, Middle):
    pass


for cls, want in ((Both, 'near+middle+base'), (MixinFirst, 'mixin'),
                  (BothOff, 'middle+base'), (OffFirst, 'off+mixin')):
    check('two_bases_before_' + cls.__name__, raised(cls().go, 1), want)
    one = cls()
    one.run = mine
    check('two_bases_own_' + cls.__name__, one.go(1), 'mine')
    check('two_bases_other_' + cls.__name__, raised(cls().go, 1), want)


# --- a method assigned to a class is still found, below the nearest def ---------
class Top:
    def run(self, x):
        return 'top'

    def go(self, x):
        return self.run(x)


class Under(Top):
    pass


class UnderDef(Under):
    def run(self, x):
        return 'underdef'


class Bottom(UnderDef):
    pass


one = Bottom()
one.run = mine
Top.run = lambda self, x: 'assigned'
check('assigned_to_the_top', [raised(c().go, 1) for c in (Top, Under, UnderDef, Bottom)],
      ['assigned', 'assigned', 'underdef', 'underdef'])
UnderDef.run = lambda self, x: 'nearer'
check('assigned_nearer', [raised(c().go, 1) for c in (Top, Under, UnderDef, Bottom)],
      ['assigned', 'assigned', 'nearer', 'nearer'])

if __name__ == '__main__':
    for k, v in RESULTS.items():
        print('%-4s %s%s' % ('OK' if v is True else 'FAIL', k, '' if v is True else ': ' + v))

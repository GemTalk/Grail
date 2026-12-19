"""Fixture: what a SECOND base holds as a value is inherited in MRO order.

For ``class D(B, C)`` Grail's superclass chain is D, B, object.  C's compiled
methods and class-body attributes are copied onto D when D is made.  What C
keeps as a value is not: an attribute set after C's class statement, as a class
decorator sets one, and the whole namespace of a class ``type()`` built.

Such a value was found from D itself, for most kinds of value, and only after
D's own chain had been searched.  A subclass of D found none of them, and a
base named FIRST lost to one named later.

Every check holds under CPython 3.14.
"""

import collections.abc
import dataclasses
import inspect
import unittest


r = {}
expected = {}


def check(name, thunk, want):
    expected[name] = want
    try:
        r[name] = thunk()
    except Exception as e:
        r[name] = '%s: %s' % (type(e).__name__, e)


def plain(self):
    return 'plain'


def default(self, a=5):
    return a


class Desc:
    def __get__(self, obj, owner):
        return (obj is not None, owner.__name__)


def put(self, value):
    vars(self)['stored'] = value


def added(cls):
    """A class decorator that gives its class attributes."""
    cls.plain = plain
    cls.default = default
    cls.lam = lambda self: 'lam'
    cls.value = 3
    cls.prop = property(lambda self: 'prop', put)
    cls.desc = Desc()
    cls.cm = classmethod(lambda cls: cls.__name__)
    cls.sm = staticmethod(lambda a: a)
    return cls


NAMES = ('plain', 'default', 'lam', 'value', 'prop', 'desc', 'cm', 'sm')


class First:
    pass


class FirstWithMethod:
    def own(self):
        return 'own'


@added
class Decorated:
    pass


Built = type('Built', (), {k: vars(Decorated)[k] for k in NAMES})


class Grand(Built):
    pass


def everything(cls):
    """Each kind of value, through an instance and through the class."""
    def thunk():
        o = cls()
        o.prop = 'set'
        return (o.plain(), o.default(), o.default(1), o.default(a=2), o.lam(), o.value,
                o.prop, vars(o), o.desc, o.cm(), o.sm(1),
                cls.plain(o), cls.lam(o), cls.value, cls.desc, cls.cm(), cls.sm(2),
                [n for n in NAMES if not hasattr(cls, n)],
                [n for n in NAMES if n not in dir(o)])
    n = cls.__name__
    return thunk, ('plain', 5, 1, 2, 'lam', 3, 'prop', {'stored': 'set'}, (True, n), n, 1,
                   'plain', 'lam', 3, (False, n), n, 2, [], [])


for tag, base in (('decorated', Decorated), ('built', Built), ('grand', Grand)):
    class Two(First, base):
        pass

    class Sub(Two):
        pass

    class SubSub(Sub):
        pass

    class AfterMethod(FirstWithMethod, base):
        pass

    class Nested(FirstWithMethod, Two):
        pass

    class SubNested(Nested):
        pass

    class OfDict(dict, base):
        pass

    class SubOfDict(OfDict):
        pass

    class OfAbc(collections.abc.Sized, base):
        def __len__(self):
            return 2

    class SubOfAbc(OfAbc):
        pass

    BuiltTwo = type('BuiltTwo', (First, base), {})

    class SubBuiltTwo(BuiltTwo):
        pass

    for cls in (Two, Sub, SubSub, AfterMethod, Nested, SubNested, OfDict, SubOfDict,
                OfAbc, SubOfAbc, BuiltTwo, SubBuiltTwo):
        check('%s_%s' % (tag, cls.__name__), *everything(cls))


# Set after the subclasses exist, changed, and deleted.
class Late:
    body = 'body'
    bodyOnly = 'never stored again'


class TwoLate(First, Late):
    pass


class SubLate(TwoLate):
    pass


def late():
    out = []
    for value in ('one', 'two'):
        Late.late = value
        Late.body = value
        Late.method = lambda self, value=value: value
        out.append((TwoLate.late, SubLate.late, SubLate().late, SubLate.body,
                    TwoLate().method(), SubLate().method()))
    out.append((TwoLate.bodyOnly, SubLate().bodyOnly))
    TwoLate.late = 'own'
    out.append((TwoLate.late, SubLate.late, Late.late))
    del TwoLate.late
    out.append((TwoLate.late, SubLate.late))
    del Late.late
    out.append((hasattr(TwoLate, 'late'), hasattr(SubLate(), 'late')))
    return out


check('late', late, [('one',) * 6, ('two',) * 6, ('never stored again',) * 2,
                     ('own', 'own', 'two'), ('two', 'two'), (False, False)])


# The MRO decides, and not which base Grail's superclass chain goes through:
# that is the deepest one, wherever the class statement names it.
class Root:
    pass


class Deeper(Root):
    pass


class Deep(Deeper):
    pass


class Light:
    pass


Deep.who = 'deep'
Deeper.f = lambda self: 'deeper'
Light.who = 'light'
Light.f = lambda self: 'light'


class LightFirst(Light, Deep):
    pass


class DeepFirst(Deep, Light):
    pass


class SubLightFirst(LightFirst):
    pass


class SubDeepFirst(DeepFirst):
    pass


check('order', lambda: [(c.who, c().who, c().f()) for c in
                        (LightFirst, SubLightFirst, DeepFirst, SubDeepFirst)],
      [('light', 'light', 'light')] * 2 + [('deep', 'deep', 'deeper')] * 2)

Top = type('Top', (), {'w': 'top', 'only': 'top only'})
Left = type('Left', (Top,), {})
Right = type('Right', (Top,), {'w': 'right'})


class Diamond(Left, Right):
    pass


class SubDiamond(Diamond):
    pass


check('diamond', lambda: (Diamond.w, SubDiamond.w, SubDiamond().w, SubDiamond.only),
      ('right', 'right', 'right', 'top only'))


# A nearer class still wins, whatever it supplies.
Values = type('Values', (), {'a': 1, 'b': 2, 'c': lambda self: 'c', 'd': 4, 'e': 5})


class TwoValues(First, Values):
    e = 'nearer'


class Nearer(TwoValues):
    a = None
    c = 'a value'

    def __init__(self):
        self.d = 'instance'

    @property
    def b(self):
        return 'property'


check('nearer', lambda: (Nearer().a, Nearer.a, Nearer().b, Nearer().c, Nearer.c, Nearer().d,
                         Nearer.d, Nearer.e),
      (None, None, 'property', 'a value', 'a value', 'instance', 4, 'nearer'))


class Methods(First, Built):
    def lam(self):
        return 'methods+' + super().lam()


class SubMethods(Methods):
    def plain(self):
        return 'sub+' + super().plain()


check('super', lambda: (Methods().lam(), SubMethods().lam(), SubMethods().plain(),
                        Methods().plain()),
      ('methods+lam', 'methods+lam', 'sub+plain', 'plain'))


class Hook(First, Built):
    def __getattr__(self, name):
        return 'hook ' + name


class SubHook(Hook):
    pass


check('getattr_hook', lambda: (SubHook().value, SubHook().lam(), SubHook().missing),
      (3, 'lam', 'hook missing'))


# @dataclass keeps its record of the fields on the class.
@dataclasses.dataclass
class Data:
    a: int = 1


class TwoData(First, Data):
    pass


class SubData(TwoData):
    pass


@dataclasses.dataclass
class More(TwoData):
    b: int = 2


def matched(o):
    match o:
        case SubData(a):
            return a


check('dataclass', lambda: (
    dataclasses.is_dataclass(TwoData), dataclasses.is_dataclass(SubData()),
    [f.name for f in dataclasses.fields(SubData)], dataclasses.replace(SubData(1), a=4).a,
    dataclasses.asdict(SubData(3)), SubData.__match_args__, matched(SubData(6)),
    [f.name for f in dataclasses.fields(More)], (More(7).a, More(7).b)),
    (True, True, ['a'], 4, {'a': 3}, ('a',), 6, ['a', 'b'], (7, 2)))

check('getmembers', lambda: [n for n, v in inspect.getmembers(SubDiamond())
                             if not n.startswith('_')], ['only', 'w'])


# A DUNDER is inherited the same way.  test_hmac's shape: a decorated mixin
# that shares bases with the next one, so the class that names both has the
# second on its superclass chain and the mixin off it.
class Creator:
    pass


class Digester:
    pass


@unittest.skipIf(True, 'mixin skips')
class SkipMixin(Creator, Digester):
    pass


class Ctor(Creator):
    pass


class Ext(Ctor, Digester):
    pass


class Skipped(SkipMixin, Ext, unittest.TestCase):
    def test_it(self):
        pass


class SkippedSub(Skipped):
    pass


def skipped_count(cls):
    result = unittest.TestResult()
    unittest.defaultTestLoader.loadTestsFromTestCase(cls).run(result)
    return (result.testsRun, len(result.skipped))


check('dunder_skip', lambda: (
    getattr(Skipped, '__unittest_skip__', None), Skipped.__unittest_skip_why__,
    getattr(SkippedSub, '__unittest_skip__', None), skipped_count(Skipped)),
    (True, 'mixin skips', True, (1, 1)))


class Later(Creator, Digester):
    pass


class Named(Later, Ext):
    """Named's own."""


class NamedSub(Named):
    pass


Later.__later__ = 'later'
Ext.__later__ = 'ext'
Ext.__ext_only__ = 'ext only'
Later.__doc__ = 'Later doc'
Later.__module__ = 'elsewhere'

check('dunder_after', lambda: (
    Named.__later__, Named().__later__, NamedSub.__later__, NamedSub().__ext_only__,
    getattr(Named, '__missing_dunder__', 'absent')),
    ('later', 'later', 'later', 'ext only', 'absent'))

# ...but not the ones CPython keeps per class.
check('dunder_per_class', lambda: (
    Named.__doc__, NamedSub.__doc__, NamedSub.__module__ == __name__,
    Later.__module__),
    ("Named's own.", None, True, 'elsewhere'))


def mismatches():
    return ['%s: got %r, wanted %r' % (k, r[k], expected[k])
            for k in expected if r[k] != expected[k]]


if __name__ == '__main__':
    for k in expected:
        if r[k] == expected[k]:
            print('OK', k)
        else:
            print('FAIL', k, 'got', r[k], 'wanted', expected[k])

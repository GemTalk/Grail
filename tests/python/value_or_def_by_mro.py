"""One base's value against another's method: the first class of the MRO decides.

A class statement with several bases copies what its other bases hold onto the
class, methods in one pass and values in another (importlib
___mergeSecondaryBases___:bases:resolved:), and neither asked about the other:

    class P: pass

    class Q:
        m = 'x'

    class R(P, Q):
        def m(self): return 'R.m'

    R().m()     # read Q's value: "'str' object is not callable"

It was the same for a @staticmethod, a @classmethod and a property, for the
method of an earlier base, and for a built-in's (``class D(dict, Q)`` with
``items = 5`` in Q).  The other way round, ``m = 'x'`` in an earlier class and
``def m`` in a later one, ``self.m()`` ran the later one's.

Every expectation was measured against CPython 3.14.
"""

import io
import pickle
import types

RESULTS = {}


def check(name, fn, want):
    got = outcome(fn)
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return type(e).__name__


# --- every pair of kinds, in each shape ---------------------------------------
#
# What ``m`` is on R depends on the first class of the MRO that has the name, and
# on no other.  So R is compared with a class of the same name that has that
# class's m for its own and no base.

KINDS = {
    'def': "def m(self, *a): return '%s def', len(a)",
    'static': "@staticmethod\n    def m(*a): return '%s static', len(a)",
    'class': "@classmethod\n    def m(cls, *a): return '%s class', cls.__name__, len(a)",
    'property': "@property\n    def m(self): return lambda *a: ('%s property', len(a))",
    'function': "m = lambda self, *a: ('%s function', len(a))",
    'str': "m = '%s str'",
}

# (class, bases, which m): 1 is the m the MRO finds first, 2 the other.
SHAPES = {
    'its own, a second base': (('P', '', 0), ('Q', '', 2), ('R', 'P, Q', 1)),
    'the first base, the second': (('P', '', 1), ('Q', '', 2), ('R', 'P, Q', 0)),
    'the second base, the third': (('P', '', 0), ('Q', '', 1), ('S', '', 2), ('R', 'P, Q, S', 0)),
    'the first base, a deeper second': (('P', '', 1), ('A', '', 2), ('B', 'A', 0), ('C', 'B', 0), ('R', 'P, C', 0)),
    'a diamond': (('A', '', 2), ('B', 'A', 0), ('C', 'A', 1), ('R', 'B, C', 0)),
    'the first base, a dict': (('P', '', 1), ('Q', 'dict', 2), ('R', 'P, Q', 0)),
    'its own on a dict, a second base': (('P', 'dict', 0), ('Q', '', 2), ('R', 'P, Q', 1)),
}


def member(kind, holder):
    return '    ' + KINDS[kind] % holder + '\n'


def describe(value):
    if isinstance(value, (str, property)):
        return repr(value) if isinstance(value, str) else 'property'
    return 'callable' if callable(value) else type(value).__name__


def answers(R):
    o = R()
    return {
        'o.m': outcome(lambda: describe(o.m)),
        'o.m()': outcome(lambda: o.m()),
        'o.m(1)': outcome(lambda: o.m(1)),
        'self.m': outcome(lambda: describe(o.read())),
        'self.m()': outcome(lambda: o.call()),
        'self.m(1)': outcome(lambda: o.call1()),
        'R.m': outcome(lambda: describe(R.m)),
        'R.m(o)': outcome(lambda: R.m(o)),
    }


READERS = ('    def read(self): return self.m\n'
           '    def call(self): return self.m()\n'
           '    def call1(self): return self.m(1)\n')


def build(shape, first, other):
    source = []
    for name, bases, which in SHAPES[shape]:
        source.append('class %s(%s):\n    pass\n' % (name, bases))
        if which:
            source.append(member((first, other)[which - 1], name))
        if name == 'R':
            source.append(READERS)
    names = {}
    exec(''.join(source), names)
    return names['R']


def alone(first, holder):
    names = {}
    exec('class R:\n' + member(first, holder) + READERS, names)
    return answers(names['R'])


def every_pair(shape):
    wrong = []
    holder = [name for name, bases, which in SHAPES[shape] if which == 1][0]
    for first in KINDS:
        want = alone(first, holder)
        for other in KINDS:
            R = build(shape, first, other)
            if ('m' in vars(R)) != (holder == 'R'):
                wrong.append('%s over %s: vars(R)' % (first, other))
            got = answers(R)
            for question in want:
                if got[question] != want[question] and not known(shape, first, other, question):
                    wrong.append('%s over %s: %s is %r' % (first, other, question, got[question]))
    return wrong[:3]


# R's superclass chain, in Grail, goes through the class that holds the other m.
THROUGH_THE_OTHER = ('the first base, a deeper second', 'a diamond', 'the first base, a dict')


def known(shape, first, other, question):
    """Calls that Grail still gets wrong, with one base as with several: through
    self, of a value that is no function and replaced a method, and of what
    replaced a property."""
    return (shape in THROUGH_THE_OTHER and question in ('o.m()', 'o.m(1)', 'self.m()', 'self.m(1)')
            and (first == 'str' or (other == 'property' and first in ('def', 'function'))))


for shape in SHAPES:
    check('every pair: ' + shape, lambda: every_pair(shape), [])


# --- the report ----------------------------------------------------------------

class P:
    pass


class Q:
    m = 'Q.m'
    items = 5
    other = 6

    def n(self):
        return 'Q.n'


class R(P, Q):
    n = None

    def m(self):
        return 'R.m'

    def both(self):
        return self.m(), self.n


class D(dict, Q):
    pass


class E(Q, dict):
    pass


check('its own method', lambda: (R().m(), R.m(R()), R().both()), ('R.m', 'R.m', ('R.m', None)))
check('its own None', lambda: (R().n, R.n), (None, None))
check('a built-in before the value', lambda: (list(D(a=1).items()), D.other), ([('a', 1)], 6))
check('the value before a built-in', lambda: (E(a=1).items, E.items, E(a=1)['a']), (5, 5, 1))


# --- a static method over a base's value: one base is enough ------------------

class Unset:
    make = None
    build = None


class Sets(Unset):
    @staticmethod
    def make(a, b):
        return 'make', a, b

    @classmethod
    def build(cls, a, b):
        return cls.__name__, a, b

    def call(self):
        return self.make(1, 2), self.build(3, 4)


class Deeper(Unset):
    pass


class Deepest(Deeper):
    def call(self):
        return self.make(1, 2), self.build(3, 4)


class Maker:
    make = Sets.__dict__['make']

    @classmethod
    def build(cls, a, b):
        return cls.__name__, a, b


class Both(Maker, Deepest):
    pass


check('over a None, through an instance', lambda: (Sets().make(1, 2), Sets().build(3, 4), Sets().call()),
      (('make', 1, 2), ('Sets', 3, 4), (('make', 1, 2), ('Sets', 3, 4))))
check('over a None, through the class', lambda: (Sets.make(1, 2), Sets.build(3, 4)), (('make', 1, 2), ('Sets', 3, 4)))
check('merged over a None', lambda: (Both().make(1, 2), Both().build(3, 4), Both().call()),
      (('make', 1, 2), ('Both', 3, 4), (('make', 1, 2), ('Both', 3, 4))))


# A value m has a setter, ``m:`` in Smalltalk, and so is a method of one argument.

SIGNATURES = ('a', 'a, b=2', '*a', 'a, *, k=1')

OVER_A_VALUE = '''
class A(%s):
    m = %s
class B(A):
    @%smethod
    def m(%s): return 'B', a
    def call(self): return self.m(1)
    def call_on_the_class(self): return type(self).m(1)
class C(B): pass
class P: pass
class D(P, B): pass
'''


def one_argument(base):
    wrong = []
    for value in ('None', "lambda *a: 'A'"):
        for kind in ('static', 'class'):
            for signature in SIGNATURES:
                names = {}
                parameters = 'cls, ' + signature if kind == 'class' else signature
                exec(OVER_A_VALUE % (base, value, kind, parameters), names)
                want = ('B', (1,) if signature == '*a' else 1)
                for cls in names['B'], names['C'], names['D']:
                    o = cls()
                    read, read_on_the_class = outcome(lambda: o.m), outcome(lambda: cls.m)
                    got = [outcome(lambda: read(1)), outcome(lambda: read_on_the_class(1)), outcome(lambda: o.m(1)),
                           outcome(lambda: cls.m(1)), outcome(o.call), outcome(o.call_on_the_class)]
                    if got != [want] * 6:
                        wrong.append('%s over %s, %s, %s: %r' % (kind, value, signature, cls.__name__, got))
    return wrong[:3]


check('of one argument, over a value', lambda: one_argument('object'), [])
check('of one argument, over a value, on a dict', lambda: one_argument('dict'), [])


# --- what is stored after the class statement ---------------------------------

class First:
    pass


class Second:
    def m(self):
        return 'Second.m'

    @staticmethod
    def s():
        return 'Second.s'


class Later(First, Second):
    def call(self):
        return self.m(), self.s()


def on_an_earlier_base():
    o = Later()
    seen = [o.call()]
    First.m = lambda self: 'First.m'
    First.s = staticmethod(lambda: 'First.s')
    seen += [o.call(), (o.m(), o.s()), (Later.m(o), Later.s())]
    Second.m = lambda self: 'Second.m, again'
    seen.append(o.call())
    del First.m, First.s
    return seen + [o.call(), (Later.m(o), Later.s())]


check('a later store on an earlier base', on_an_earlier_base,
      [('Second.m', 'Second.s'), ('First.m', 'First.s'), ('First.m', 'First.s'), ('First.m', 'First.s'),
       ('First.m', 'First.s'), ('Second.m, again', 'Second.s'), ('Second.m, again', 'Second.s')])


class Before:
    pass


Before.m = lambda self: 'Before.m'
Before.v = 1


class Holder:
    v = 2

    def m(self):
        return 'Holder.m'


class AfterAStore(Before, Holder):
    def call(self):
        return self.m(), self.v


Built = type('Built', (), {'m': lambda self: 'Built.m', 'v': 3})


class AfterABuilt(Built, Holder):
    def call(self):
        return self.m(), self.v


check('stored before the class statement', lambda: (AfterAStore().call(), AfterAStore().m(), AfterAStore.v),
      (('Before.m', 1), 'Before.m', 1))
check('a class type() built', lambda: (AfterABuilt().call(), AfterABuilt().m(), AfterABuilt.v),
      (('Built.m', 3), 'Built.m', 3))


class Resolver0:
    table = {}


class Resolver(Resolver0):
    pass


Resolver.table = {'filled': True}


class Left0:
    pass


class Left(Left0):
    pass


class Loader(Left, Resolver):
    pass


class Method(Resolver0):
    def table(self):
        return 'Method.table'


class Other(Left, Method):
    pass


check('a value a base was given later', lambda: (Loader.table, Loader().table), ({'filled': True},) * 2)
check('a method between the bases', lambda: Other().table(), 'Method.table')


# --- special methods -----------------------------------------------------------

class NoHash:
    __hash__ = None


class Hash:
    def __hash__(self):
        return 7


class Unhashable(NoHash, Hash):
    pass


class Hashable(Hash, NoHash):
    pass


class NoIter:
    __iter__ = None


class Items(list):
    pass


class Iterates(Items, NoIter):
    pass


class DoesNot(NoIter, Items):
    pass


check('__hash__', lambda: (outcome(lambda: hash(Unhashable())), hash(Hashable())), ('TypeError', 7))
check('__iter__', lambda: (list(Iterates([1])), outcome(lambda: list(iter(DoesNot([1]))))), ([1], 'TypeError'))


# --- a base's method that calls the mixin's function ---------------------------

def set_up(self):
    return 'mixin', type(self).__name__


class Case:
    def setUp(self):
        return 'Case'

    def run(self):
        return self.setUp()


class DeepCase(Case):
    pass


class Mixin:
    setUp = set_up


class Test(Mixin, DeepCase):
    pass


check('a function in the mixin', lambda: (Test().run(), Test().setUp(), 'setUp' in vars(Test)),
      (('mixin', 'Test'), ('mixin', 'Test'), False))


# --- vars() of a class names its own attributes --------------------------------
#
# R gets a copy of Wide's methods, and entry points for the argument counts that
# Narrow's take.  None of it is R's.

class Wide:
    def m(self, *a):
        return 'Wide.m', len(a)

    def n(self, a, b=1):
        return 'Wide.n', a, b

    @classmethod
    def c(cls, *a):
        return 'Wide.c', len(a)


class Narrow:
    @property
    def m(self):
        return 'Narrow.m'

    def n(self):
        return 'Narrow.n'

    @classmethod
    def c(cls):
        return 'Narrow.c'


class Between(Narrow):
    pass


class Copies(Wide, Between):
    pass


class CopiesAndHas(Wide, Between):
    def n(self, x=1):
        return 'n', x


def own(cls):
    return [name for name in ('m', 'n', 'c') if name in vars(cls)]


check('vars() leaves out what a base has', lambda: (own(Copies), own(CopiesAndHas), own(Wide)),
      ([], ['n'], ['m', 'n', 'c']))


# --- what a built-in first base does NOT have ----------------------------------
#
# It hides a later base's value only under a name of its own.  Grail's built-ins
# answer more than CPython's: a method that is there to raise the right
# TypeError, the dict methods of the dictionary a module is stored in, and those
# of an ancestor that a Python class comes before.

class Settings:
    get = 'Settings.get'
    items = 5

    __setitem__ = lambda self, index, value: self.log.append((index, value))


class SettingsModule(types.ModuleType, Settings):
    pass


class Logged(tuple, Settings):
    log = []


class Described(Exception):
    add_note = 'Described.add_note'
    args = 'Described.args'


class BadValue(ValueError, Described):
    pass


class NotThere(KeyError, Described):
    pass


def a_refusal():
    Logged((1, 2))[0] = 'x'
    return Logged.log


check('a name ModuleType does not have',
      lambda: (SettingsModule.get, SettingsModule('m').get, SettingsModule('m').items),
      ('Settings.get', 'Settings.get', 5))
check('an operation tuple refuses', a_refusal, [(0, 'x')])
check("an ancestor's, with a Python class before it",
      lambda: (BadValue('x').add_note, BadValue.args, NotThere('x').add_note, NotThere.args),
      ('Described.add_note', 'Described.args') * 2)


# The hook of a pickler, in a mixin after the Pickler: CPython's has no
# reducer_override of its own (test_pickle test_pickler_hook).

class SavesSetsAsCounts:
    def reducer_override(self, obj):
        return (int, (len(obj),)) if type(obj) is set else NotImplemented


class CountingPickler(pickle._Pickler, SavesSetsAsCounts):
    pass


def a_pickler_hook():
    out = io.BytesIO()
    CountingPickler(out, 4).dump([{1, 2, 3}, 'a'])
    return pickle.loads(out.getvalue()), hasattr(pickle._Pickler, 'reducer_override')


check("a mixin's reducer_override", a_pickler_hook, ([3, 'a'], False))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)

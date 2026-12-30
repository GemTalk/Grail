"""What replaces a property is what its name reads, stores to and deletes.

CPython looks a name up once, along the MRO, and takes the first class that has
it.  So after

    mock.patch.object(Account, 'balance', 5)

``account.balance`` is 5, and it is in a subclass that says ``balance = 5``, or
has a method of that name.  Grail compiles a property to methods, and went on
running those whatever had been put in front of them: the read gave the
property's value, and no error said the patch had been ignored.  The same went
for a method, a cached_property or a __slots__ name in a subclass, for ``del
C.p``, and for a method overridden with fewer arguments, whose two versions
together look like a property's getter and setter.

Every expectation was measured against CPython 3.14.
"""

import abc
import enum
import functools
from unittest import mock

RESULTS = {}


def check(name, fn, want):
    try:
        got = fn()
    except Exception as e:
        got = type(e).__name__ + ': ' + str(e)[:150]
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:250])


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)[:150]


def classes():
    class Base:
        def __init__(self):
            self._p = 'getter'

        @property
        def p(self):
            return self._p

        @p.setter
        def p(self, value):
            self._p = 'set ' + str(value)

        @p.deleter
        def p(self):
            self._p = 'deleted'

        @property
        def read_only(self):
            return 'read-only'

        def read(self):
            return self.p

        def store(self, value):
            self.p = value

        def call(self, *args):
            return self.p(*args)

    class Sub(Base):
        def up(self):
            return super().p

    return Base, Sub


def function(self, *args):
    return 'function', args


class NonData:
    def __get__(self, obj, owner=None):
        return 'non-data', obj is None


class Data:
    def __get__(self, obj, owner=None):
        return 'data', obj is None

    def __set__(self, obj, value):
        obj.__dict__['from_data'] = value


# What each value, put in place of the property, reads as through an instance;
# and whether a store goes into the instance (None) or somewhere else.
VALUES = [
    ('an int', 5, 5, None),
    ('None', None, None, None),
    ('False', False, False, None),
    ('a str', 'text', 'text', None),
    ('a list', [1], [1], None),
    ('a class', dict, dict, None),
    ('a builtin', len, len, None),
    ('a non-data descriptor', NonData(), ('non-data', False), None),
    ('a data descriptor', Data(), ('data', False), {'from_data': 7}),
    ('a property', property(lambda self: 'new'), 'new',
     "AttributeError: property '<lambda>' of "),
]


# -- a value over the class's own property, over an inherited one, and over the
#    property a base of the instance's class declares

def replaced(where, value, reads, stored):
    Base, Sub = classes()
    target, cls = {'own': (Base, Base), 'inherited': (Sub, Sub),
                   'base': (Base, Sub)}[where]
    old = cls()
    target.p = value
    seen = [old.p, old.read(), getattr(old, 'p'), cls().p, hasattr(old, 'p')]
    bad = [v for v in seen[:4] if v != reads]
    got = outcome(lambda: setattr(old, 'p', 7))
    if got is not None:
        got = got[:39]
    elif vars(old).get('p') != 7:
        got = {k: v for k, v in vars(old).items() if k != '_p'}
    else:
        bad += [v for v in (old.p, old.read()) if v != 7]
        del old.p
        bad += [v for v in (old.p, old.read()) if v != reads]
        bad += [k for k in vars(old) if k != '_p']
    if old._p != 'getter':
        bad.append("ran the old property's " + old._p)
    return bad, got


for where in ('own', 'inherited', 'base'):
    for label, value, reads, stored in VALUES:
        check('%s: %s' % (where, label),
              lambda: replaced(where, value, reads, stored), ([], stored))


# -- a function put there is a method

def replaced_by_a_function(where, value):
    Base, Sub = classes()
    target, cls = {'own': (Base, Base), 'inherited': (Sub, Sub),
                   'base': (Base, Sub)}[where]
    obj = cls()
    target.p = value
    return obj.p(), obj.p(1), obj.p(1, 2), obj.read()(), obj.call(), obj.call(1)


for where in ('own', 'inherited', 'base'):
    check(where + ': a function',
          lambda: replaced_by_a_function(where, function),
          (('function', ()), ('function', (1,)), ('function', (1, 2)),
           ('function', ()), ('function', ()), ('function', (1,))))
    check(where + ': a staticmethod',
          lambda: replaced_by_a_function(where, staticmethod(lambda *a: a)),
          ((), (1,), (1, 2), (), (), (1,)))
    check(where + ': a classmethod',
          lambda: replaced_by_a_function(
              where, classmethod(lambda c, *a: (c.__name__, a)))[:2],
          (('Base' if where == 'own' else 'Sub', ()),
           ('Base' if where == 'own' else 'Sub', (1,))))


# -- mock.patch, entered and left

def patched(value):
    Base, Sub = classes()
    base, sub = Base(), Sub()

    def reads():
        return [base.p, base.read(), base.read_only, sub.p, sub.read()]

    with mock.patch.object(Base, 'p', value), \
            mock.patch.object(Base, 'read_only', value):
        inside = reads()
    with mock.patch.object(Sub, 'p', value):
        below = reads()
    sub.p = 1
    return (inside, below, reads(), 'p' in vars(Sub),
            type(vars(Base)['p']).__name__)


GETTER = ['getter', 'getter', 'read-only', 'getter', 'getter']
check('patch.object with a number', lambda: patched(5),
      ([5] * 5, GETTER[:3] + [5, 5], GETTER[:3] + ['set 1', 'set 1'],
       False, 'property'))
check('patch.object with None', lambda: patched(None),
      ([None] * 5, GETTER[:3] + [None, None], GETTER[:3] + ['set 1', 'set 1'],
       False, 'property'))


def patched_with_each_kind():
    Base, _ = classes()
    obj = Base()
    got = []
    with mock.patch.object(Base, 'read_only') as m:
        m.return_value = 'called'
        got += [obj.read_only is m, obj.read_only()]
    with mock.patch.object(Base, 'read_only', function):
        got += [obj.read_only(3)]
    got += [obj.read_only]
    with mock.patch.object(Base, 'read_only', 5):
        got += [obj.read_only]
    with mock.patch.object(Base, 'read_only', new_callable=mock.PropertyMock,
                           return_value=9) as pm:
        got += [obj.read_only, pm.call_count]
        with mock.patch.object(Base, 'read_only', 6):
            got += [obj.read_only]
        got += [obj.read_only]
    with mock.patch.multiple(Base, p=3, read_only=4):
        got += [obj.p, obj.read_only]
    return got + [obj.p, obj.read_only]


check('patched with each kind in turn', patched_with_each_kind,
      [True, 'called', ('function', (3,)), 'read-only', 5, 9, 1, 6, 9, 3, 4,
       'getter', 'read-only'])


# -- replaced in a class statement, or by type()

def in_a_body():
    Base, _ = classes()

    class Number(Base):
        p = 5

    class Function(Base):
        p = function

    class Method(Base):
        def p(self, x=None):
            return 'method', x

        def up(self):
            return super().p

    class Plain(Base):
        def p(self):
            return 'plain'

        def read_only(self):
            return 'plain'

    class Nested(Base):
        class p:
            pass

    class Loop(Base):
        for p in range(3):
            pass

    class Class(Base):
        @classmethod
        def p(cls):
            return cls.__name__

    built = type('Built', (Base,), {'p': function, 'read_only': 6})
    return (Number().p, Number().read(), Function().p(1), Function().read()(),
            Method().p(), Method().p(2), Method().read()(), Method().up(),
            Plain().p(), Plain().call(), Plain().read()(), Plain().read_only(),
            Nested().p is Nested.p, Nested().read() is Nested.p, Loop().p,
            Class().p(), Class().read()(), built().p(), built().read_only)


check('replaced in a class body', in_a_body,
      (5, 5, ('function', (1,)), ('function', ()), ('method', None),
       ('method', 2), ('method', None), 'getter', 'plain', 'plain', 'plain',
       'plain', True, True, 2, 'Class', 'Class', ('function', ()), 6))


def decorated():
    Base, _ = classes()

    def deco(f):
        @functools.wraps(f)
        def wrapper(*args):
            return 'wrapped', f(*args)
        return wrapper

    class D(Base):
        @deco
        def p(self):
            return 'D.p'

        @functools.lru_cache
        def read_only(self):
            return 'cached'

    class Cached(Base):
        @functools.cached_property
        def p(self):
            return ['computed']

        @functools.cached_property
        def read_only(self):
            return ['computed']

    class Again(Cached):
        @property
        def p(self):
            return 'property again'

    c = Cached()
    first = c.p
    kept = first is c.p, first is c.read(), vars(c)['p'] is first
    del c.p
    return (D().p(), D().read()(), D().read_only(), first, kept,
            c.p is first, c.read_only, Again().p, Again().read_only)


check('a decorated method or a cached_property', decorated,
      (('wrapped', 'D.p'), ('wrapped', 'D.p'), 'cached', ['computed'],
       (True, True, True), False, ['computed'], 'property again',
       ['computed']))


def abstract():
    class Shape(abc.ABC):
        @property
        @abc.abstractmethod
        def area(self):
            return 1

        @property
        @abc.abstractmethod
        def name(self):
            return 'shape'

        def describe(self):
            return self.area

    class Attribute(Shape):
        area = 7
        name = 'attribute'

    class Method(Shape):
        name = 'method'

        def area(self):
            return 8

    class Property(Shape):
        name = 'property'

        @property
        def area(self):
            return super().area + 9

    return (Attribute().describe(), Method().describe()(),
            Property().describe())


check('an abstract property implemented three ways', abstract, (7, 8, 10))


class HasArea:
    @property
    def area(self):
        return 'HasArea'

    def describe(self):
        return self.area


class Slots(HasArea):
    __slots__ = ('area',)

    def __init__(self):
        self.area = 9


# An unset slot's error names the class in full, except in __main__.
MODULE = '' if __name__ == '__main__' else __name__ + '.'


def a_slot():
    s, t = Slots(), Slots()
    s.area = 10
    del t.area
    return (Slots().describe(), s.area, s.describe(), outcome(lambda: t.area),
            outcome(lambda: delattr(t, 'area')))


check('a __slots__ name over a property', a_slot,
      (9, 10, 10, f"AttributeError: '{MODULE}Slots' object has no attribute 'area'",
       'AttributeError: area'))


# A bare annotation names the attribute and gives it no value.
def annotation_only():
    Base, _ = classes()

    class Annotated(Base):
        p: int
        read_only: str

    a = Annotated()
    return (a.p, a.read(), a.read_only, 'p' in vars(Annotated),
            outcome(lambda: setattr(a, 'read_only', 1)))


check('a bare annotation replaces nothing', annotation_only,
      ('getter', 'getter', 'read-only', False,
       "AttributeError: property 'read_only' of "
       "'annotation_only.<locals>.Annotated' object has no setter"))


# -- stores and deletes past a property that has been replaced

def stores_and_deletes():
    Base, _ = classes()

    class Value(Base):
        p = 1

    class Method(Base):
        def p(self):
            return 'method'

    class Getter(Base):
        @property
        def p(self):
            return 'Getter.p'

    class Later(Base):
        pass

    Later.p = 1
    got = []
    for cls in (Value, Method, Getter, Later):
        obj = cls()
        steps = [outcome(lambda: setattr(obj, 'p', 3)), vars(obj).get('p'),
                 outcome(lambda: delattr(obj, 'p')), vars(obj).get('p'),
                 outcome(lambda: delattr(obj, 'p'))]
        got.append(([str(s).split(': ')[-1].replace(
            'stores_and_deletes.<locals>.', '') for s in steps], obj._p))
    return got


check('stores and deletes', stores_and_deletes,
      [(['None', '3', 'None', 'None', "'Value' object has no attribute 'p'"],
        'getter'),
       (['None', '3', 'None', 'None', "'Method' object has no attribute 'p'"],
        'getter'),
       (["property 'p' of 'Getter' object has no setter", 'None',
         "property 'p' of 'Getter' object has no deleter", 'None',
         "property 'p' of 'Getter' object has no deleter"], 'getter'),
       (['None', '3', 'None', 'None', "'Later' object has no attribute 'p'"],
        'getter')])


def past_a_called_property():
    class Base:
        p = property(lambda self: 'called form')

        def read(self):
            return self.p

    class Method(Base):
        def p(self):
            return 'method'

    class Value(Base):
        p = 7

    got = []
    for cls in (Method, Value):
        obj = cls()
        obj.p = 3
        got += [obj.p, obj.read(), vars(obj)]
    return got


check('a store past p = property(...)', past_a_called_property,
      [3, 3, {'p': 3}, 3, 3, {'p': 3}])


# -- del C.p

def deleted():
    Base, Sub = classes()

    class Over(Base):
        @property
        def p(self):
            return 'Over.p'

    del Over.p
    over = Over().p, 'p' in vars(Over)
    sub = Sub()
    del Base.p
    gone = (hasattr(Base, 'p'), hasattr(sub, 'p'), 'p' in vars(Base),
            'p' in dir(Base), outcome(lambda: sub.p))
    sub.p = 4
    stored = sub.p, sub.read(), vars(sub)['p'], sub._p
    del sub.p
    Base.p = 6
    return over, gone, stored, sub.p, outcome(lambda: delattr(Base, 'p')), \
        hasattr(sub, 'p')


check('del C.p', deleted,
      (('getter', False),
       (False, False, False, False,
        "AttributeError: 'Sub' object has no attribute 'p'"),
       (4, 4, 4, 'getter'), 6, None, False))


# -- several bases

class Values:
    p = 5


class Getters:
    @property
    def p(self):
        return 'Getters.p'

    @property
    def q(self):
        return 'Getters.q'

    @q.setter
    def q(self, value):
        self.got = value

    @q.deleter
    def q(self):
        self.got = 'deleted'

    def read(self):
        return self.p

    def read_q(self):
        return self.q


class Overrides(Getters):
    @property
    def q(self):
        return 'Overrides.q'


class ValueFirst(Values, Getters):
    pass


class GetterFirst(Getters, Values):
    pass


class Empty:
    pass


class Later(Empty, Overrides):
    pass


class Deeper(Later):
    pass


class Wider(Empty, Getters):
    def p(self, x):
        return 'Wider', x


class Narrower(Empty, Getters):
    def p(self):
        return 'Narrower'


def several_bases():
    got = [ValueFirst().p, ValueFirst().read(), GetterFirst().p,
           Later().p, Deeper().read_q(), Wider().p(1), Wider().read()(2),
           Narrower().p(), Narrower().read()()]
    with mock.patch.object(Values, 'p', 6):
        got += [ValueFirst().p, GetterFirst().p]
    with mock.patch.object(Getters, 'p', 7):
        got += [ValueFirst().p, GetterFirst().p, Later().p, Deeper().read()]
    with mock.patch.object(Empty, 'q', 8, create=True):
        got += [Later().q, Deeper().read_q()]
    return got + [ValueFirst().p, GetterFirst().p, Later().p, Deeper().q]


check('several bases', several_bases,
      [5, 5, 'Getters.p', 'Getters.p', 'Overrides.q', ('Wider', 1),
       ('Wider', 2), 'Narrower', 'Narrower', 6, 'Getters.p', 5, 7, 7, 7, 8, 8,
       5, 'Getters.p', 'Getters.p', 'Overrides.q'])


def stores_through_several_bases():
    class OfGetters(Empty, Getters):
        pass

    a, b, c = OfGetters(), Later(), Narrower()
    a.q = 1
    first = a.got
    del a.q
    c.p = 3
    return (first, a.got, outcome(lambda: setattr(b, 'q', 1)),
            outcome(lambda: delattr(b, 'q')), vars(b), c.p, c.read())


check('stores through several bases', stores_through_several_bases,
      (1, 'deleted',
       "AttributeError: property 'q' of 'Later' object has no setter",
       "AttributeError: property 'q' of 'Later' object has no deleter", {},
       3, 3))


# -- two defs of one name that take different numbers of arguments

class OneArgument:
    def m(self, x):
        return 'OneArgument', x

    def n(self):
        return 'OneArgument'


class NoArgument(OneArgument):
    def m(self):
        return 'NoArgument'

    def n(self, x):
        return 'NoArgument', x


def argument_counts():
    obj = NoArgument()
    got = [obj.m(), obj.n(2), callable(obj.m), callable(obj.n)]
    obj.m, obj.n = 3, 4
    got += [obj.m, obj.n, vars(obj)]
    del obj.m, obj.n
    return got[:-1] + [obj.m(), obj.n(5), vars(obj)]


check('an override with other arguments', argument_counts,
      ['NoArgument', ('NoArgument', 2), True, True, 3, 4, 'NoArgument',
       ('NoArgument', 5), {}])


def patched_override():
    Base, _ = classes()

    class Method(Base):
        def p(self):
            return 'method'

        def again(self):
            return self.p()

    class Below(Method):
        pass

    obj = Below()
    got = []
    for cls in (Method, Below):
        for value in (function, 5):
            with mock.patch.object(cls, 'p', value):
                got.append(obj.p if value == 5 else (obj.p(), obj.again()))
            got.append((obj.p(), obj.again(), obj.read()()))
    obj.p = lambda: 'its own'
    return got + [(obj.p(), obj.again(), obj.read()(), Below().again())]


check('a method over a property, patched', patched_override,
      [(('function', ()), ('function', ())), ('method',) * 3, 5,
       ('method',) * 3] * 2
      + [('its own', 'its own', 'its own', 'method')])


# -- other kinds of class

class AnError(Exception):
    @property
    def p(self):
        return 'getter'

    def read(self):
        return self.p


class AnInt(int):
    @property
    def p(self):
        return 'getter'

    def read(self):
        return self.p


class ADict(dict):
    @property
    def p(self):
        return 'getter'

    def read(self):
        return self.p


class ATuple(tuple):
    @property
    def p(self):
        return 'getter'

    def read(self):
        return self.p


class AStr(str):
    @property
    def p(self):
        return 'getter'

    def read(self):
        return self.p


def subclass_of(cls, *args):
    obj = cls(*args)
    with mock.patch.object(cls, 'p', 5):
        inside = obj.p, obj.read()
    return inside, obj.p, obj.read()


for cls, args in ((AnError, (1,)), (AnInt, (1,)), (ADict, ()),
                  (ATuple, ((1,),)), (AStr, ('a',))):
    check('a subclass of ' + cls.__base__.__name__,
          lambda: subclass_of(cls, *args), ((5, 5), 'getter', 'getter'))


class Meta(type):
    @property
    def p(cls):
        return 'Meta.p'

    def read(cls):
        return cls.p


class OfMeta(metaclass=Meta):
    @property
    def q(self):
        return 'q'

    @classmethod
    def read_q(cls):
        return cls.q


def on_a_metaclass():
    with mock.patch.object(Meta, 'p', 5), mock.patch.object(OfMeta, 'q', 6):
        inside = OfMeta.p, OfMeta.read(), OfMeta.read_q(), OfMeta().q
    return inside, OfMeta.p, OfMeta.read(), OfMeta().q


check('a property of a metaclass', on_a_metaclass,
      ((5, 5, 6, 6), 'Meta.p', 'Meta.p', 'q'))


class Chained:
    log = None

    @property
    def p(self):
        return 'Chained get'

    @p.setter
    def p(self, value):
        self.log = 'Chained set', value

    @p.deleter
    def p(self):
        self.log = 'Chained del'


# A property made from an inherited one compiles only the accessors it names.
def chains():
    class Getter(Chained):
        @Chained.p.getter
        def p(self):
            return 'Getter get'

    class Pair(Chained):
        @Chained.p.getter
        def p(self):
            return 'Pair get'

        @p.setter
        def p(self, value):
            self.log = 'Pair set', value

    class Below(Pair):
        pass

    class Own(Chained):
        @property
        def p(self):
            return 'Own get'

        @p.setter
        def p(self, value):
            self.log = 'Own set', value

        @p.deleter
        def p(self):
            self.log = 'Own del'

    return Getter, Pair, Below, Own


def use(obj):
    """What reading, storing to and deleting obj.p do."""
    got = [obj.p]
    for act in (lambda: setattr(obj, 'p', 1), lambda: delattr(obj, 'p')):
        obj.log = None
        act()
        got.append(obj.log)
    return got


def changed(how):
    found = []
    for cls in chains():
        mine = vars(cls).get('p')
        how(cls, mine)
        found.append((use(cls()), 'p' in vars(cls)))
    return found


def drop(cls, mine):
    if mine is not None:
        del cls.p


def drop_and_restore(cls, mine):
    if mine is not None:
        del cls.p
        cls.p = mine


def patch_and_restore(cls, mine):
    with mock.patch.object(cls, 'p', 5):
        assert (cls().p, cls.p) == (5, 5)


GETTER = ['Getter get', ('Chained set', 1), 'Chained del']
PAIR = ['Pair get', ('Pair set', 1), 'Chained del']
OWN = ['Own get', ('Own set', 1), 'Own del']
AS_WRITTEN = [(GETTER, True), (PAIR, True), (PAIR, False), (OWN, True)]
BASE = ['Chained get', ('Chained set', 1), 'Chained del']

check('accessors over an inherited property',
      lambda: changed(lambda cls, mine: None), AS_WRITTEN)
check('its property read off the class',
      lambda: [(type(cls.p).__name__, cls.p.fget.__qualname__.split('.')[-2],
                cls.p.fset.__qualname__.split('.')[-2],
                cls.p.fdel.__qualname__.split('.')[-2]) for cls in chains()],
      [('property', 'Getter', 'Chained', 'Chained'),
       ('property', 'Pair', 'Pair', 'Chained'),
       ('property', 'Pair', 'Pair', 'Chained'),
       ('property', 'Own', 'Own', 'Own')])
check('accessors, deleted', lambda: changed(drop),
      [(BASE, False)] * 4)
check('accessors, deleted and put back',
      lambda: changed(drop_and_restore), AS_WRITTEN)
check('accessors, patched', lambda: changed(patch_and_restore), AS_WRITTEN)


# An enum member named like an inherited property does not replace it: the
# class reads the member, and a member reads the property.
class Titled:
    @property
    def first(self):
        return 'the title of ' + self.name


class TitledEnum(enum.Enum):
    @property
    def first(self):
        return 'title of ' + self.name


class Mixed(Titled, enum.Enum):
    first = 1
    second = 2


class Plain(TitledEnum):
    first = 1
    second = 2


class Number(int, TitledEnum):
    first = 1
    second = 2


def members():
    return [(cls.first is cls(1), [m.first for m in cls],
             outcome(lambda: setattr(cls.second, 'first', 3))[:14])
            for cls in (Mixed, Plain, Number)]


check('an enum member named like a property', members,
      [(True, ['the title of first', 'the title of second'], 'AttributeError'),
       (True, ['title of first', 'title of second'], 'AttributeError'),
       (True, ['title of first', 'title of second'], 'AttributeError')])


def an_instance_of_itself():
    Base, _ = classes()
    obj = Base()
    Base.p = obj
    return obj.p is obj, Base().p is obj


check("a property replaced by its class's own instance",
      an_instance_of_itself, (True, True))


# ``p = property(...)'' compiles no methods: the class holds the object.
def call_form():
    class Call:
        p = property(lambda self: 'Call get')

    class Nearer(Call):
        pass

    def store(cls):
        obj = cls()
        obj.p = 3
        got = obj.p, vars(obj)
        del obj.p
        return got

    found = [outcome(lambda: store(Nearer))]
    with mock.patch.object(Nearer, 'p', 5):
        found.append(store(Nearer))
        found.append(outcome(lambda: store(Call)))
    with mock.patch.object(Call, 'p', 5):
        found.append((store(Call), store(Nearer), store(type('T', (Call,), {}))))
    with mock.patch.object(Nearer, 'p', property(
            lambda self: 'new', lambda self, v: None, lambda self: None)):
        found.append(store(Nearer))
    return found, Nearer().p


REFUSED = "AttributeError: property 'p' of '%s' object has no setter"
check('a call-form property, patched', call_form,
      ([REFUSED % 'call_form.<locals>.Nearer', (3, {}),
        REFUSED % 'call_form.<locals>.Call', ((3, {}),) * 3, ('new', {})],
       'Call get'))


class FullMeta(type):
    @property
    def p(cls):
        return 'FullMeta get'

    @p.setter
    def p(cls, value):
        cls.log = 'FullMeta set', value

    @p.deleter
    def p(cls):
        cls.log = 'FullMeta del'

    def read(cls):
        return cls.p


class OfFullMeta(metaclass=FullMeta):
    log = None


def a_metaclass_accessor():
    before = use(OfFullMeta)
    with mock.patch.object(FullMeta, 'p', 5):
        plain = use(OfFullMeta), OfFullMeta.read()
    with mock.patch.object(FullMeta, 'p', lambda cls: cls.__name__):
        function = OfFullMeta.p(), OfFullMeta.read()()
    with mock.patch.object(FullMeta, 'p', property(lambda cls: cls.__name__)):
        prop = OfFullMeta.p, OfFullMeta.read()
    return before, plain, function, prop, use(OfFullMeta), OfFullMeta.read()


FULL = ['FullMeta get', ('FullMeta set', 1), 'FullMeta del']
check('stores and deletes through a metaclass', a_metaclass_accessor,
      (FULL, ([5, None, None], 5), ('OfFullMeta', 'OfFullMeta'),
       ('OfFullMeta', 'OfFullMeta'), FULL, 'FullMeta get'))


# An instance's own value is reached once no property is in front of it.
def instance_values():
    Base, _ = classes()
    obj = Base()
    obj.__dict__['p'] = 'its own'
    got = [obj.p, obj.read()]
    with mock.patch.object(Base, 'p', 5):
        got += [obj.p, obj.read(), Base().p]
    return got + [obj.p, obj.read()]


check('an instance value behind the property', instance_values,
      ['getter', 'getter', 'its own', 'its own', 5, 'getter', 'getter'])


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)

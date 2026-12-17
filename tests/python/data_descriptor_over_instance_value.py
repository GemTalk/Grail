"""Fixture: a data descriptor is read ahead of what the object holds.

``obj.x'' looks at the type first.  When the type has a data descriptor for x --
an object with a __get__ and a __set__ or __delete__ -- its __get__ is called,
whatever obj.__dict__ has under the name.  Descriptors are very often written to
keep their value right there, under the attribute's own name, and in Grail such
a __get__ was never called: the read answered the stored value.  So did
``self.x'' in a method, every subclass, a mock.PropertyMock patched over an
attribute, and an inherited @property read through self.

The other half is what must NOT change: a descriptor with only a __get__, or
only a __set__, leaves the read to the object, and so does a plain value or a
def on a nearer class.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""
import abc
import copy
import dataclasses
import enum
import functools
import operator
import pickle
import types
from unittest import mock

r = {}


def record(check):
    try:
        r[check.__name__] = check()
    except Exception as e:
        r[check.__name__] = '%s: %s' % (type(e).__name__, e)


class Data:
    """Keeps its value in the object's __dict__, under the attribute's name."""

    def __init__(self, name='x', tag='get'):
        self.name = name
        self.tag = tag

    def __get__(self, obj, owner=None):
        return self if obj is None else (self.tag, obj.__dict__.get(self.name))

    def __set__(self, obj, value):
        obj.__dict__[self.name] = value


class DeleteOnly:
    def __get__(self, obj, owner=None):
        return 'asked'

    def __delete__(self, obj):
        pass


class SetOnly:
    def __set__(self, obj, value):
        obj.__dict__['x'] = value


class GetOnly:
    def __get__(self, obj, owner=None):
        return 'asked'


class Reads:
    """Reads self.x and never stores it."""

    def read(self):
        return self.x


class Stores:
    """Stores self.x itself, so Grail gives it a slot."""

    def __init__(self, x=1):
        self.x = x

    def read(self):
        return self.x

    def store(self, x):
        self.x = x


class StoresToo(Stores):
    def __init__(self, x=1):
        self.x = x

    def read_here(self):
        return self.x


class Mixin:
    pass


class WithMixin(Reads, Mixin):
    pass


class StoresWithMixin(Stores, Mixin):
    pass


def reads(obj):
    return [obj.x, obj.read(), getattr(obj, 'x'), operator.attrgetter('x')(obj),
            object.__getattribute__(obj, 'x')]


def every(answer):
    return [answer] * 5


def having(descriptor, *bases):
    return type('C', bases or (Reads,), {'x': descriptor})


@record
def each_kind_of_descriptor():
    out = []
    for kind in Data, DeleteOnly, SetOnly, GetOnly:
        obj = having(kind())()
        obj.__dict__['x'] = 5
        out.append(reads(obj))
    return out


@record
def in_a_class_body():
    class C:
        x = Data()
        y = Data('y')

        def __init__(self):
            self.x = 1
            self.z = 3

        def read(self):
            return self.x

        def others(self):
            return self.y, self.z
    obj = C()
    obj.y = 2
    return reads(obj), obj.others(), obj.__dict__


@record
def nothing_stored():
    return reads(having(Data())())


@record
def inherited():
    class A(Reads):
        x = Data()

    class B(A):
        pass

    class C(B):
        def again(self):
            return self.x
    obj = C()
    obj.x = 1
    return reads(obj), obj.again()


@record
def from_a_second_base():
    class HasIt:
        x = Data()

    class C(Reads, HasIt):
        pass

    class D(C):
        pass

    class S(Stores, HasIt):
        pass
    out = []
    for cls in C, D, S:
        obj = cls()
        obj.x = 1
        out.append(reads(obj))
    return out


@record
def over_what_a_base_stores():
    class C(Stores):
        x = Data()
    return reads(C()), reads(Stores())


@record
def a_nearer_class_decides():
    class Plain(having(Data())):
        x = 3

    class Def(having(Data())):
        def x(self):
            return 'def'

    class NotData(having(Data())):
        x = GetOnly()
    out = []
    for cls in Plain, Def, NotData:
        obj = cls()
        obj.x = 1
        out.append(reads(obj))
    return out


@record
def given_to_the_class_later():
    obj, sub = Stores(), StoresToo(2)
    before = obj.x, sub.x
    Stores.x = Data()
    try:
        during = reads(obj), reads(sub), sub.read_here(), reads(Stores(3))
        obj.store(5)
        sub.x = 6
        stored = obj.read(), sub.read_here(), obj.__dict__, sub.__dict__
    finally:
        del Stores.x
    return before, during, stored, (reads(obj), sub.read_here())


@record
def given_to_a_subclass_later():
    obj, sub = Stores(), StoresToo(2)
    StoresToo.x = Data()
    try:
        return reads(obj), reads(sub), sub.read_here()
    finally:
        del StoresToo.x


@record
def given_to_a_mixin_later():
    objects = WithMixin(), StoresWithMixin()
    for obj in objects:
        obj.x = 1
    before = [obj.x for obj in objects]
    Mixin.x = Data()
    try:
        # A class made after the store is not missed either.
        class Late(Reads, Mixin):
            pass
        late = Late()
        late.x = 2
        return before, [reads(obj) for obj in objects], reads(late)
    finally:
        del Mixin.x


@record
def over_a_class_attribute_later():
    class C(Reads):
        x = 0
    obj = C()
    obj.x = 1
    out = [obj.read()]
    for value in Data(), 7, Data(tag='again'):
        C.x = value
        out.append(reads(obj))
    del C.x
    return out + [obj.read()]


@record
def by_every_way_of_giving_it():
    class Replaced:
        def __set_name__(self, owner, name):
            setattr(owner, name, Data(name, 'set_name'))

    class A(Stores):
        x = Replaced()

    class Base:
        def __init_subclass__(cls):
            cls.x = Data(tag='init_subclass')

    class B(Reads, Base):
        pass

    def decorate(cls):
        cls.x = Data(tag='decorator')
        return cls

    @decorate
    class C(Reads):
        pass

    class Meta(type):
        def __new__(meta, name, bases, namespace):
            namespace['x'] = Data(tag='meta')
            return super().__new__(meta, name, bases, namespace)

    class D(Reads, metaclass=Meta):
        pass

    class E(Reads):
        if True:
            x = Data(tag='if')
    F = types.new_class('F', (Reads,), {}, lambda ns: ns.update(x=Data(tag='new_class')))
    out = []
    for cls in A, B, C, D, E, F:
        obj = cls()
        obj.x = 1
        out.append(set(reads(obj)))
    return out


@record
def by_a_change_of_bases():
    class Old:
        pass

    class New:
        x = Data()

    class C(Old):
        def __init__(self):
            self.x = 1

        def read(self):
            return self.x

    class D(C):
        pass
    c, d = C(), D()
    out = [(c.read(), d.read())]
    for bases in (New,), (Old,), (Old, New):
        C.__bases__ = bases
        out.append((c.x, c.read(), d.x, d.read()))
    return out


@record
def a_property_mock():
    obj = Stores(3)

    class C:
        x = 5

        def __init__(self):
            self.x = 6

        def read(self):
            return self.x
    other = C()
    with mock.patch.object(Stores, 'x', new_callable=mock.PropertyMock,
                           create=True, return_value='mocked') as x:
        out = [reads(obj)]
        obj.store(9)
        out.append(x.mock_calls[-1] == mock.call(9))
    with mock.patch.object(C, 'x', new_callable=mock.PropertyMock, return_value='mocked'):
        out.append(reads(other))
    return out, obj.read(), other.read()


@record
def a_property_is_one_too():
    class Base:
        @property
        def x(self):
            return 'property'

        @functools.cached_property
        def y(self):
            return 'cached'

    class Sub(Base):
        def read(self):
            return self.x

        def read_y(self):
            return self.y

    class Second(Reads, Base):
        pass

    class Called(Reads):
        x = property(lambda self: 'called')

    class Missing(ImportError):
        @property
        def name(self):
            return 'mine'

    class MissingToo(Missing):
        def read(self):
            return self.name
    out = []
    for cls in Sub, Second, Called:
        obj = cls()
        obj.__dict__.update(x='raw', y='raw')
        out.append(reads(obj))
    sub = Sub()
    sub.__dict__['y'] = 'raw'
    error = MissingToo('m', name='stored')
    return out, (sub.y, sub.read_y()), (error.name, error.read())


@record
def subclasses_of_builtins():
    # Not ModuleType: CPython 3.14 answers the stored value for a subclass of it
    # once ``obj.x'' has run a few times, though getattr(obj, 'x') still asks.
    out = []
    for base, args in (
            (list, ()), (dict, ()), (str, ('s',)), (int, (3,)), (float, (1.5,)),
            (tuple, ()), (set, ()), (bytes, (b'b',)), (Exception, ()), (OSError, ()),
            (types.SimpleNamespace, ())):
        class C(base):
            x = Data()

            def read(self):
                return self.x

        class Later(base):
            def __init__(self, *args):
                self.x = 1

            def read(self):
                return self.x
        obj, later = C(*args), Later(*args)
        obj.x = 1
        Later.x = Data()
        out.append((base.__name__, set(reads(obj)), set(reads(later))))
    return out


@record
def read_by_everything_that_reads():
    class C(having(Data())):
        def __format__(self, spec):
            return 'x is %s' % (self.x,)

        def add(self):
            def inner():
                return self.x
            return inner(), [self.x for _ in 'a'], (lambda: self.x)()

    class Counts(Reads):
        class Plus100(Data):
            def __get__(self, obj, owner=None):
                return obj.__dict__['x'] + 100
        x = Plus100()

        def add(self):
            self.x += 1
            return self.x
    obj = C()
    obj.x = 1
    match obj:
        case C(x=seen):
            pass
    count = Counts()
    count.x = 1
    added = count.add()
    count.x += 1
    return f'{obj} {obj.x}', obj.add(), seen, hasattr(obj, 'x'), added, count.__dict__


@record
def a_value_that_is_called():
    class Bound(Data):
        def __get__(self, obj, owner=None):
            return functools.partial(obj.__dict__['x'], 'bound')

    class C:
        x = Bound()

        def call(self):
            return self.x(2)
    obj = C()
    obj.x = lambda *args: args
    return obj.x(1), obj.call()


@record
def a_get_that_raises():
    class Raises(Data):
        def __get__(self, obj, owner=None):
            raise self.error
    out = []
    for error in AttributeError('no x'), ValueError('bad x'):
        descriptor = Raises()
        descriptor.error = error
        obj = having(descriptor)()
        obj.x = 1
        for read in (lambda: obj.x), obj.read:
            try:
                out.append(read())
            except (AttributeError, ValueError) as e:
                out.append(str(e))
    return out


@record
def asked_once_with_the_object_and_its_class():
    asked = []

    class Asks(Data):
        def __get__(self, obj, owner=None):
            asked.append((obj, owner))
    cls = having(Asks())
    obj = cls()
    obj.x = 1
    obj.x
    obj.read()
    return asked == [(obj, cls)] * 2


@record
def a_dataclass_with_a_descriptor_default():
    class Tens:
        def __set_name__(self, owner, name):
            self.name = name

        def __get__(self, obj, owner=None):
            return 1 if obj is None else obj.__dict__[self.name] * 10

        def __set__(self, obj, value):
            obj.__dict__[self.name] = value

    @dataclasses.dataclass
    class C:
        x: int = Tens()
    return C().x, C(4).x, dataclasses.asdict(C(4)), C(4) == C(4), copy.copy(C(5)).x


@record
def copied_and_pickled():
    obj = Stores(4)
    Stores.x = Data()
    try:
        return [(o.x, o.read(), o.__dict__) for o in (
            copy.copy(obj), copy.deepcopy(obj), pickle.loads(pickle.dumps(obj)))]
    finally:
        del Stores.x


@record
def in_an_enum_and_an_abstract_class():
    class E(enum.Enum):
        A = 1
        x = Data()

        def read(self):
            return self.x

    class Abstract(abc.ABC):
        @property
        @abc.abstractmethod
        def x(self):
            ...

    class C(Reads, Abstract):
        x = Data()
    obj = C()
    E.A.x = obj.x = 1
    return reads(E.A), [member.name for member in E], reads(obj)


@record
def names_that_are_not_identifiers():
    class C:
        __x = Data('_C__x')

        def __init__(self):
            self.__x = 1

        def read(self):
            return self.__x
    obj = C()
    out = [obj.read()]
    for name in "it's", 'a b', 'π':
        setattr(obj, name, 2)
        setattr(C, name, Data(name))
        out.append(getattr(obj, name))
    return out


def slotted():
    class C:
        __slots__ = ('x', 'y')

        def __init__(self):
            self.x = 1

        def read(self):
            return self.x
    return C


@record
def a_slots_own_descriptor():
    """It reaches the slot, whatever the class has under the name by now."""
    C = slotted()
    obj = C()
    with mock.patch.object(C, 'x', new_callable=mock.PropertyMock, return_value='mocked'):
        out = [reads(obj)]
    out.append(reads(obj))
    obj.x = 2
    out.append(reads(obj))

    class Alias(C):
        x = C.x
        z = C.y
    alias = Alias()
    alias.z = 3
    out.append((reads(alias), alias.y))
    return out


@record
def once_the_property_is_deleted():
    """The next class of the MRO answers, and then the object itself."""
    class A(Reads):
        @property
        def x(self):
            return 'A'

    class B(A):
        @property
        def x(self):
            return 'B'

    obj = B()
    obj.__dict__['x'] = 1
    out = [set(reads(obj))]
    del B.x
    out.append(set(reads(obj)))
    del A.x
    out.append(set(reads(obj)))
    obj.x = 2
    out.append(set(reads(obj)))
    del obj.x
    out.append(hasattr(obj, 'x'))
    return out


@record
def a_property_around_a_slot():
    out = []
    for cls in slotted(), type('S', (slotted(),), {}):
        member = cls.x
        cls.x = property(lambda self: ('around', member.__get__(self)),
                         lambda self, value: member.__set__(self, value * 2),
                         lambda self: member.__delete__(self))
        obj = cls()
        out.append(set(reads(obj)))
        obj.x = 5
        out.append(set(reads(obj)))
        del obj.x
        for missing in (lambda: obj.x), (lambda: member.__get__(obj)), (
                lambda: member.__delete__(obj)):
            try:
                missing()
            except AttributeError:
                out.append('empty')
    return out


GET = ('get', 1)

EXPECTED = {
    'each_kind_of_descriptor': [
        every(('get', 5)), every('asked'), every(5), every(5)],
    'in_a_class_body': (every(GET), (('get', 2), 3), {'x': 1, 'y': 2, 'z': 3}),
    'nothing_stored': every(('get', None)),
    'inherited': (every(GET), GET),
    'from_a_second_base': [every(GET)] * 3,
    'over_what_a_base_stores': (every(GET), every(1)),
    'a_nearer_class_decides': [every(1)] * 3,
    'given_to_the_class_later': (
        (1, 2),
        (every(GET), every(('get', 2)), ('get', 2), every(('get', 3))),
        (('get', 5), ('get', 6), {'x': 5}, {'x': 6}),
        (every(5), 6)),
    'given_to_a_subclass_later': (every(1), every(('get', 2)), ('get', 2)),
    'given_to_a_mixin_later': ([1, 1], [every(GET), every(GET)], every(('get', 2))),
    'over_a_class_attribute_later': [
        1, every(GET), every(1), every(('again', 1)), 1],
    'by_every_way_of_giving_it': [
        {(tag, 1)} for tag in (
            'set_name', 'init_subclass', 'decorator', 'meta', 'if', 'new_class')],
    'by_a_change_of_bases': [(1, 1), (GET,) * 4, (1,) * 4, (GET,) * 4],
    'a_property_mock': ([every('mocked'), True, every('mocked')], 3, 6),
    'a_property_is_one_too': (
        [every('property'), every('property'), every('called')],
        ('raw', 'raw'), ('mine', 'mine')),
    'subclasses_of_builtins': [
        (name, {GET}, {GET}) for name in (
            'list', 'dict', 'str', 'int', 'float', 'tuple', 'set', 'bytes',
            'Exception', 'OSError', 'SimpleNamespace')],
    'read_by_everything_that_reads': (
        "x is ('get', 1) ('get', 1)", (GET, [GET], GET), GET, True, 202, {'x': 203}),
    'a_value_that_is_called': (('bound', 1), ('bound', 2)),
    'a_get_that_raises': ['no x', 'no x', 'bad x', 'bad x'],
    'asked_once_with_the_object_and_its_class': True,
    'a_dataclass_with_a_descriptor_default': (10, 40, {'x': 40}, True, 50),
    'copied_and_pickled': [(('get', 4), ('get', 4), {'x': 4})] * 3,
    'in_an_enum_and_an_abstract_class': (every(GET), ['A'], every(GET)),
    'names_that_are_not_identifiers': [GET] + [('get', 2)] * 3,
    'a_slots_own_descriptor': [
        every('mocked'), every(1), every(2), (every(1), 3)],
    'once_the_property_is_deleted': [{'B'}, {'A'}, {1}, {2}, False],
    'a_property_around_a_slot': [
        {('around', 2)}, {('around', 10)}, 'empty', 'empty', 'empty'] * 2,
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        ok = r.get(key) == EXPECTED[key]
        print('%-50s %s' % (key, 'OK' if ok else 'FAIL'))
        if not ok:
            print('    got  %r' % (r.get(key),))
            print('    want %r' % (EXPECTED[key],))
    print(SUMMARY)

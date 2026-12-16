"""Fixture: ``self.p = v'' reaches the setter of a property the class INHERITS.

Grail gives each attribute a class's methods assign through ``self'' a slot,
and compiles those stores as one send that writes the slot.  It left out the
properties the same class body declares, but could not see an inherited one
while compiling: so in a subclass ``self.p = v'' wrote the slot, the setter
never ran, and ``self.read_only = v'' quietly replaced the property's value
instead of raising AttributeError.  ``setattr(self, 'p', v)'' and a store from
outside the class were right, so the two disagreed.

When the class is built its bases are there to ask.  The first class in the MRO
that holds the name decides, as in CPython: a property, or any other value with
a __set__ or a __delete__, takes the store, and anything else leaves it to the
instance.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import abc
import collections
import contextlib
import functools
import sys

r = {}


def outcome(thunk):
    try:
        return thunk()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


def attributes(obj):
    return sorted(obj.__dict__.items())


class Base:
    @property
    def p(self):
        return 'got', self._p

    @p.setter
    def p(self, value):
        self._p = value

    @p.deleter
    def p(self):
        self._p = 'deleted'

    @property
    def ro(self):
        return 1

    @functools.cached_property
    def cached(self):
        return 'computed'

    plain = 0

    def method(self):
        return 'method'

    @classmethod
    def for_class(cls):
        return 'for_class'


# --- Every way to store.

class Forms(Base):
    def assign(self):
        self.p = 1
        return self.p, attributes(self)

    def augmented(self):
        self._p = 1
        self.p += (2,)
        return self._p

    def annotated(self):
        self.p: int = 3
        return self._p

    def chained(self):
        self.p = self.q = 4
        return attributes(self)

    def unpacked(self):
        self.p, self.q = 5, 6
        return attributes(self)

    def starred(self):
        self.q, *self.p = 1, 2, 3
        return attributes(self)

    def loop(self):
        for self.p in (7, 8):
            pass
        return attributes(self)

    def with_as(self):
        with contextlib.nullcontext('entered') as self.p:
            return attributes(self)

    def delete(self):
        self.p = 1
        del self.p
        return attributes(self)


r['every_form_of_store'] = [
    (name, outcome(getattr(Forms(), name)))
    for name in ('assign', 'augmented', 'annotated', 'chained', 'unpacked',
                 'starred', 'loop', 'with_as', 'delete')]


# --- A property with no setter refuses.

class ReadOnly(Base):
    def assign(self):
        self.ro = 2

    def augmented(self):
        self.ro += 2

    def delete(self):
        del self.ro


r['a_read_only_property_refuses'] = [
    outcome(ReadOnly().assign), outcome(ReadOnly().augmented),
    outcome(ReadOnly().delete), ReadOnly().ro]


# --- What is not a data descriptor still leaves the store to the instance.

class NotProperties(Base):
    def store_cached(self):
        self.cached = 9
        return self.cached, attributes(self)

    def store_plain(self):
        self.plain = 10
        return self.plain, Base.plain, attributes(self)

    def store_method(self):
        self.method = 11
        return self.method, attributes(self)

    def store_for_class(self):
        self.for_class = 12
        return self.for_class, attributes(self)


r['anything_else_is_stored_on_the_instance'] = [
    NotProperties().store_cached(), NotProperties().cached,
    NotProperties().store_plain(), NotProperties().store_method(),
    NotProperties().store_for_class()]


# --- The class that stores need not be the one that is instantiated.

class Below(Forms):
    pass


class BelowAgain(Forms):
    def again(self):
        self.other = 1
        self.p = 21
        return self.p, attributes(self)


class Storing:
    def __init__(self):
        self.p = 'from Storing'


class Declaring(Storing):
    @property
    def p(self):
        return 'got', self._p

    @p.setter
    def p(self, value):
        self._p = value


class Borrowing(Storing):
    p = Base.p


class Calling(Storing):
    p = property(Base.p.fget, Base.p.fset)


class Shadowing(Storing):
    p = 'a class attribute'


r['a_store_in_one_class_and_the_property_in_another'] = [
    Below().assign(), BelowAgain().assign(), BelowAgain().again(),
    Declaring().p, Borrowing().p, Calling().p, Shadowing().p,
    attributes(Storing())]


# --- A class in between changes what the name is.

def stores(base):
    class Stores(base):
        def store(self):
            self.p = 1
            return self.p, attributes(self)
    return outcome(Stores().store)


class NowPlain(Base):
    p = 5


class NowMethod(Base):
    def p(self):
        return 'method'


class PropertyAgain(NowMethod):
    @property
    def p(self):
        return 'again'


class OtherGetter(Base):
    @Base.p.getter
    def p(self):
        return 'other', self._p


class OtherSetter(Base):
    @Base.p.setter
    def p(self, value):
        self._p = 'other', value


r['the_nearest_class_decides'] = [
    stores(NowPlain), stores(NowMethod), stores(PropertyAgain),
    stores(OtherGetter), stores(OtherSetter)]


# --- The property is in a later base.

class First:
    def first_stores(self):
        self.p = 'first'
        return self.p, attributes(self)


class Both(First, Base):
    def store(self):
        self.p = 1
        return self.p, attributes(self)

    def store_read_only(self):
        self.ro = 1


class BothOnly(First, Base):
    pass


class BelowBoth(BothOnly):
    def store(self):
        self.p = 2
        return self.p, attributes(self)


class PlainFirst:
    p = 5


class MethodFirst:
    def p(self):
        return 'method'


class PlainThenProperty(PlainFirst, Base):
    pass


class MethodThenProperty(MethodFirst, Base):
    pass


class NamedAsDictMethods:
    @property
    def keys(self):
        return 'property'

    @property
    def not_in_dict(self):
        return 'property'


class DictThenProperty(dict, NamedAsDictMethods):
    def store_keys(self):
        self.keys = 1
        return self.keys, attributes(self)

    def store_other(self):
        self.not_in_dict = 1


r['a_built_in_before_the_property'] = [
    outcome(DictThenProperty().store_keys),
    outcome(DictThenProperty().store_other), DictThenProperty().not_in_dict]


r['a_property_of_a_later_base'] = [
    Both().store(), Both().first_stores(), outcome(Both().store_read_only),
    BothOnly().first_stores(), BelowBoth().store(), BelowBoth().first_stores(),
    attributes(First()), First().first_stores(),
    stores(PlainThenProperty), stores(MethodThenProperty)]


# --- Any data descriptor, however the class came by it.

class Data:
    def __get__(self, obj, owner=None):
        return self if obj is None else ('data', obj.__dict__.get('_data'))

    def __set__(self, obj, value):
        obj.__dict__['_data'] = value


class NonData:
    def __get__(self, obj, owner=None):
        return self if obj is None else 'non-data'


class Descriptors:
    data = Data()
    non_data = NonData()
    called = property(lambda self: ('called', self._called),
                      lambda self, value: setattr(self, '_called', value))
    if True:
        @property
        def conditional(self):
            return 'conditional'


Descriptors.added = property(lambda self: 'added')


class StoresDescriptors(Descriptors):
    def store_data(self):
        self.data = 1
        return self.data, attributes(self)

    def store_non_data(self):
        self.non_data = 1
        return self.non_data, attributes(self)

    def store_called(self):
        self.called = 1
        return self.called, attributes(self)

    def store_conditional(self):
        self.conditional = 1

    def store_added(self):
        self.added = 1


r['other_descriptors'] = [
    outcome(getattr(StoresDescriptors(), name))
    for name in ('store_data', 'store_non_data', 'store_called',
                 'store_conditional', 'store_added')]


# --- An abstract property, and one whose name is private to its class.

class Abstract(abc.ABC):
    @property
    @abc.abstractmethod
    def p(self):
        ...


class FilledByValue(Abstract):
    p = None

    def __init__(self):
        self.p = 3


class FilledByProperty(Abstract):
    @property
    def p(self):
        return self._p

    @p.setter
    def p(self, value):
        self._p = value * 2


class StoresFilled(FilledByProperty):
    def __init__(self):
        self.p = 4


class Private:
    @property
    def __x(self):
        return 'private'

    def get(self):
        return self.__x


class OtherPrivate(Private):
    def store(self):
        self.__x = 1
        return self.__x, self.get()


r['abstract_and_private_properties'] = [
    FilledByValue().p, StoresFilled().p, OtherPrivate().store()]


# --- Built-in bases keep no slots; the rule is the same.

def over(base, *args):
    class StoresFirst(base):
        def store(self):
            self.p = 1
            return self.p

    class DeclaresLater(StoresFirst):
        p = Base.p

    class Declares(base):
        @property
        def p(self):
            return 'got', self._p

        @p.setter
        def p(self, value):
            self._p = value

        @property
        def ro(self):
            return 1

    class Stores(Declares):
        def store(self):
            self.p = 1
            return self.p, self._p

        def store_read_only(self):
            self.ro = 1

    return (outcome(DeclaresLater(*args).store), outcome(Stores(*args).store),
            outcome(Stores(*args).store_read_only).partition(':')[0])


r['built_in_bases'] = sorted(
    (base.__name__,) + over(base, *args)
    for base, *args in (
        (dict,), (list,), (str, 's'), (int, 3), (float, 1.0), (bytes, b'b'),
        (tuple,), (set,), (Exception, 'e'), (collections.OrderedDict,),
        (collections.UserDict,)))


# --- An exception's args is an attribute of its type.

class Args(Exception):
    def __init__(self, *args):
        self.args = [len(args), 'of them']


class ArgsGroup(ExceptionGroup):
    def store(self):
        self.args = 1, 2
        return self.args


r['the_args_of_an_exception'] = [
    Args(5, 6).args, str(Args(5, 6)), repr(Args(5, 6)), attributes(Args()),
    ArgsGroup('m', [ValueError()]).store()]


EXPECTED = {
    'every_form_of_store':
        [('assign', (('got', 1), [('_p', 1)])),
         ('augmented', ('got', 1, 2)),
         ('annotated', 3),
         ('chained', [('_p', 4), ('q', 4)]),
         ('unpacked', [('_p', 5), ('q', 6)]),
         ('starred', [('_p', [2, 3]), ('q', 1)]),
         ('loop', [('_p', 8)]),
         ('with_as', [('_p', 'entered')]),
         ('delete', [('_p', 'deleted')])],
    'a_read_only_property_refuses':
        ["AttributeError: property 'ro' of 'ReadOnly' object has no setter",
         "AttributeError: property 'ro' of 'ReadOnly' object has no setter",
         "AttributeError: property 'ro' of 'ReadOnly' object has no deleter",
         1],
    'anything_else_is_stored_on_the_instance':
        [(9, [('cached', 9)]),
         'computed',
         (10, 0, [('plain', 10)]),
         (11, [('method', 11)]),
         (12, [('for_class', 12)])],
    'a_store_in_one_class_and_the_property_in_another':
        [(('got', 1), [('_p', 1)]),
         (('got', 1), [('_p', 1)]),
         (('got', 21), [('_p', 21), ('other', 1)]),
         ('got', 'from Storing'),
         ('got', 'from Storing'),
         ('got', 'from Storing'),
         'from Storing',
         [('p', 'from Storing')]],
    'the_nearest_class_decides':
        [(1, [('p', 1)]),
         (1, [('p', 1)]),
         "AttributeError: property 'p' of 'stores.<locals>.Stores' object has no setter",
         (('other', 1), [('_p', 1)]),
         (('got', ('other', 1)), [('_p', ('other', 1))])],
    'a_property_of_a_later_base':
        [(('got', 1), [('_p', 1)]),
         (('got', 'first'), [('_p', 'first')]),
         "AttributeError: property 'ro' of 'Both' object has no setter",
         (('got', 'first'), [('_p', 'first')]),
         (('got', 2), [('_p', 2)]),
         (('got', 'first'), [('_p', 'first')]),
         [],
         ('first', [('p', 'first')]),
         (1, [('p', 1)]),
         (1, [('p', 1)])],
    'a_built_in_before_the_property':
        [(1, [('keys', 1)]),
         "AttributeError: property 'not_in_dict' of 'DictThenProperty' object has no "
         'setter',
         'property'],
    'other_descriptors':
        [(('data', 1), [('_data', 1)]),
         (1, [('non_data', 1)]),
         (('called', 1), [('_called', 1)]),
         "AttributeError: property 'conditional' of 'StoresDescriptors' object has no "
         'setter',
         "AttributeError: property '<lambda>' of 'StoresDescriptors' object has no setter"],
    'abstract_and_private_properties':
        [3, 8, (1, 'private')],
    'built_in_bases':
        [('Exception', ('got', 1), (('got', 1), 1), 'AttributeError'),
         ('OrderedDict', ('got', 1), (('got', 1), 1), 'AttributeError'),
         ('UserDict', ('got', 1), (('got', 1), 1), 'AttributeError'),
         ('bytes', ('got', 1), (('got', 1), 1), 'AttributeError'),
         ('dict', ('got', 1), (('got', 1), 1), 'AttributeError'),
         ('float', ('got', 1), (('got', 1), 1), 'AttributeError'),
         ('int', ('got', 1), (('got', 1), 1), 'AttributeError'),
         ('list', ('got', 1), (('got', 1), 1), 'AttributeError'),
         ('set', ('got', 1), (('got', 1), 1), 'AttributeError'),
         ('str', ('got', 1), (('got', 1), 1), 'AttributeError'),
         ('tuple', ('got', 1), (('got', 1), 1), 'AttributeError')],
    'the_args_of_an_exception':
        [(2, 'of them'), "(2, 'of them')", "Args(2, 'of them')", [], (1, 2)],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    if '--emit' in sys.argv:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for key in EXPECTED:
            actual = r.get(key, '<missing>')
            print('%-5s %-32s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
        print(SUMMARY)

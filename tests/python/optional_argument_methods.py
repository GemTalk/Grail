"""Fixture: a method whose arguments are all optional is a method, not a property.

Grail spells a call's argument count in the selector it sends, so a function
that takes no argument or one is reached through two, ``m`` and ``m:``.  A
property's getter and setter are spelled the same way, and every test for a
property asked only for that pair.  So on a class where Grail generates both
spellings for a function, reading ``obj.m`` RAN m and answered its result, and
``obj.m = v`` ran ``m(v)`` and dropped v.

Grail generates them for a function found in the namespace of ``type()`` (so
for every method of a ``dataclass(slots=True)``), and for a def that overrides
methods of both argument counts.

Every check holds under CPython 3.14.  ``calls`` proves that a read or a store
ran nothing.
"""

import dataclasses
import zlib


calls = []


def ran():
    r = calls[:]
    calls.clear()
    return r


class Source:
    def m(self, a=5):
        calls.append(a)
        return ('Source', a)

    def both(self, a=1, b=2):
        return (a, b)

    def opt_and_kw(self, a=1, *, k=2):
        return (a, k)

    def star(self, a=1, *rest):
        return (a, rest)

    def give(self, factory=list):
        return factory


@dataclasses.dataclass(slots=True)
class Slots:
    x: int = 1

    def m(self, a=5):
        calls.append(a)
        return ('Slots', a)

    def give(self, factory=list):
        return factory


Built = type('Built', (), dict(
    m=Source.m, both=Source.both, opt_and_kw=Source.opt_and_kw,
    star=Source.star, give=Source.give))


class NoArgs:
    def m(self):
        return 'NoArgs'

    @classmethod
    def cm(cls):
        calls.append('NoArgs.cm')
        return 'NoArgs'

    @staticmethod
    def sm():
        return 'NoArgs'


class OneArg(NoArgs):
    def m(self, a):
        return 'OneArg'

    @classmethod
    def cm(cls, a):
        return 'OneArg'

    @staticmethod
    def sm(a):
        return 'OneArg'


class Optional(OneArg):
    """Overrides both argument counts, so it has both spellings."""

    def m(self, a=6):
        calls.append(a)
        return ('Optional', a)

    @classmethod
    def cm(cls, a=6):
        calls.append(a)
        return ('Optional', a)

    @staticmethod
    def sm(a=6):
        calls.append(a)
        return ('Optional', a)

    def call_self(self):
        return self.m(), self.m(1), self.m(a=2), callable(self.m)

    def store_self(self, value):
        self.m = value
        return self.m


class Inherits(Optional):
    pass


class Plain:
    def other(self):
        return 'other'


class Merged(Plain, Optional):
    """Optional is a secondary base: Grail copies its methods here."""


class MergedDict(dict, Optional):
    pass


BuiltMerged = type('BuiltMerged', (Plain, Optional), {'m': Source.m})


class PopList(list):
    def pop(self, i=3):
        calls.append(i)
        return ('PopList', i)


class Conditional(Optional):
    if True:
        def m(self, a=1):
            return ('Conditional', a)

        cm = 'a value'


class Property:
    @property
    def m(self):
        return 'property'

    @property
    def rw(self):
        return calls[-1]

    @rw.setter
    def rw(self, value):
        calls.append(value)


class KeywordOverProperty(Property):
    """Only the no-argument spelling is generated; ``m:`` is the property's."""

    def m(self, *, k=1):
        calls.append(k)
        return ('KeywordOverProperty', k)


class PropertyOverMethod(Built):
    @property
    def m(self):
        return 'property'


class ValueOverMethod(Built):
    m = 'a value'


class MetaNoArgs(type):
    def m(cls):
        return 'MetaNoArgs'


class MetaOneArg(MetaNoArgs):
    def m(cls, a):
        return 'MetaOneArg'


class MetaOptional(MetaOneArg):
    def m(cls, a=6):
        calls.append(a)
        return ('MetaOptional', a)


class HasMeta(metaclass=MetaOptional):
    pass


r = {}
expected = {}


def check(name, thunk, want):
    calls.clear()
    try:
        got = thunk()
    except Exception as e:
        got = type(e).__name__ + ': ' + str(e)
    r[name] = got
    expected[name] = want


def read_then_call(cls, name='m'):
    """callable, what the read ran, then the call in each form."""
    def thunk():
        o = cls()
        is_callable = callable(getattr(o, name))
        during_read = ran()
        f = getattr(o, name)
        return (is_callable, during_read, f(), f(3), f(a=4),
                getattr(o, name)(), ran())
    return thunk


def reads_as(tag, default):
    return (True, [], (tag, default), (tag, 3), (tag, 4), (tag, default),
            [default, 3, 4, default])


def store_then_delete(cls, name='m'):
    """The value read back, what ran, and the method again after ``del``."""
    def thunk():
        o = cls()
        setattr(o, name, 'v')
        back = getattr(o, name)
        object.__setattr__(o, name, 'w')
        again = getattr(o, name)
        delattr(o, name)
        return back, again, callable(getattr(o, name)), ran()
    return thunk


STORED = ('v', 'w', True, [])

# Reading a method answers the method, and runs nothing.
check('slots_dataclass', read_then_call(Slots), reads_as('Slots', 5))
check('built_by_type', read_then_call(Built), reads_as('Source', 5))
check('override', read_then_call(Optional), reads_as('Optional', 6))
check('inherited', read_then_call(Inherits), reads_as('Optional', 6))
check('secondary_base', read_then_call(Merged), reads_as('Optional', 6))
check('secondary_base_of_dict', read_then_call(MergedDict), reads_as('Optional', 6))
check('built_over_secondary_base', read_then_call(BuiltMerged), reads_as('Source', 5))
check('classmethod', read_then_call(Optional, 'cm'), reads_as('Optional', 6))
check('staticmethod', read_then_call(Optional, 'sm'), reads_as('Optional', 6))

check('direct_calls',
      lambda: (Slots().m(), Slots().m(3), Slots().m(a=4), Built().m(), Built().m(a=4)),
      (('Slots', 5), ('Slots', 3), ('Slots', 4), ('Source', 5), ('Source', 4)))
check('more_than_one_optional',
      lambda: (Built().both(), Built().both(b=3), Built().opt_and_kw(),
               Built().opt_and_kw(k=5), Built().star(), Built().star(7, 8)),
      ((1, 2), (1, 3), (1, 2), (1, 5), (1, ()), (7, (8,))))
# Wrong with no error: the default was called in the method's place.
check('callable_default', lambda: (Slots().give() is list, Built().give() is list), (True, True))
check('builtin_method',
      lambda: [callable(o.flush) for o in (zlib.compressobj(), zlib.decompressobj())],
      [True, True])
check('through_self', lambda: Optional().call_self(),
      (('Optional', 6), ('Optional', 1), ('Optional', 2), True))
check('conditional_def', lambda: (Conditional().m(), Conditional().m(2), Conditional.cm,
                                  Conditional().cm),
      (('Conditional', 1), ('Conditional', 2), 'a value', 'a value'))

# Off the class.
check('class_read',
      lambda: (callable(Optional.cm), callable(Optional.sm), ran(), Optional.cm(),
               Optional.sm(), Inherits.cm()),
      (True, True, [], ('Optional', 6), ('Optional', 6), ('Optional', 6)))
check('class_dict',
      lambda: (type(vars(Optional)['cm']).__name__, callable(vars(Built)['m']), ran()),
      ('classmethod', True, []))
check('metaclass_method',
      lambda: (callable(HasMeta.m), ran(), HasMeta.m(), HasMeta.m(1), HasMeta.m(a=2)),
      (True, [], ('MetaOptional', 6), ('MetaOptional', 1), ('MetaOptional', 2)))

# A store keeps the value and runs nothing.
check('store_override', store_then_delete(Optional), STORED)
check('store_inherited', store_then_delete(Inherits), STORED)
check('store_built', store_then_delete(Built), STORED)
check('store_secondary_base', store_then_delete(Merged), STORED)
check('store_classmethod', store_then_delete(Optional, 'cm'), STORED)
check('store_staticmethod', store_then_delete(Optional, 'sm'), STORED)
check('store_no_argument_classmethod', store_then_delete(NoArgs, 'cm'), STORED)
check('store_list_subclass', store_then_delete(PopList, 'pop'), STORED)
check('store_through_self', lambda: (Optional().store_self('v'), ran()), ('v', []))


def store_on_class():
    class Sub(Optional):
        pass
    Sub.cm = 'v'
    Sub.sm = 'w'
    stored = Sub.cm, Sub().cm, Sub.sm, Sub().sm, callable(Optional.cm)
    del Sub.cm
    return stored, callable(Sub.cm), ran()


check('store_on_class', store_on_class, (('v', 'v', 'w', 'w', True), True, []))


def method_again_after_an_override(cls):
    """The override puts another method in m's place, in both spellings."""
    def thunk():
        o = cls()
        o.m = lambda *a: ('override', a)
        over = o.m()
        del o.m
        return over, callable(o.m), o.m(), o.m(1)
    return thunk


AGAIN = (('override', ()), True, ('Optional', 6), ('Optional', 1))
check('after_an_override', method_again_after_an_override(Optional), AGAIN)
check('after_an_override_secondary_base', method_again_after_an_override(Merged), AGAIN)


# A real property is still one.
def property_store():
    o = Property()
    o.rw = 'x'
    return o.rw, vars(o)


def refused(o):
    try:
        o.m = 1
    except AttributeError as e:
        return str(e)


check('property', lambda: (Property().m, property_store()), ('property', ('x', {})))
check('property_over_method',
      lambda: (PropertyOverMethod().m, refused(PropertyOverMethod())),
      ('property', "property 'm' of 'PropertyOverMethod' object has no setter"))
check('method_over_property',
      lambda: (callable(KeywordOverProperty().m), ran(), KeywordOverProperty().m(),
               KeywordOverProperty().m(k=2)),
      (True, [], ('KeywordOverProperty', 1), ('KeywordOverProperty', 2)))
check('store_method_over_property', store_then_delete(KeywordOverProperty), STORED)
check('value_over_method', lambda: (ValueOverMethod().m, ValueOverMethod.m), ('a value', 'a value'))


def mismatches():
    return ['%s: got %r, wanted %r' % (k, r[k], expected[k])
            for k in expected if r[k] != expected[k]]


if __name__ == '__main__':
    for k in expected:
        if r[k] == expected[k]:
            print('OK', k)
        else:
            print('FAIL', k, 'got', r[k], 'wanted', expected[k])

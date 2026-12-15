"""Fixture: ``self.x(v)'' calls what the property x holds; it never sets x.

Grail compiles ``obj.x(v)'' to one send, ``x:'', and that was also the selector
of the property's setter.  So in a class that INHERITS the property, the call
ran the setter: it replaced the callable with the argument and answered None.
pytest's unittest support does exactly this (``self.obj(''runTest'')'', where
obj is a property of a mixin), and collected no unittest.TestCase at all.  The
zero-argument call had the same defect with the getter: ``self.x()'' answered
the property's value without calling it.

The setter now has a selector of its own, and ``x:'' is generated: it runs the
def for a store and calls the property's value for a call.  The mark that says
which is which covers one store, not the code the setter runs.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import abc
import functools
import inspect
import io
import sys
import traceback

r = {}


def f(*args):
    return ('called',) + args


def outcome(thunk):
    try:
        return thunk()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


class Mixin:
    @property
    def obj(self):
        return self._obj

    @obj.setter
    def obj(self, value):
        self._obj = value

    @property
    def read_only(self):
        return f

    @property
    def number(self):
        return 3

    @number.setter
    def number(self, value):
        raise AssertionError('a call reached the setter')


class Calls:
    def none(self):
        return self.obj()

    def one(self):
        return self.obj(1)

    def two(self):
        return self.obj(1, 2)

    def star(self):
        return self.obj(*(1,))


class Inherits(Mixin, Calls):
    def sub_none(self):
        return self.obj()

    def sub_one(self):
        return self.obj('x')

    def sub_two(self):
        return self.obj('x', 'y')

    def ro_none(self):
        return self.read_only()

    def ro_one(self):
        return self.read_only(1)

    def number_none(self):
        return self.number()

    def number_one(self):
        return self.number(1)


class Merged(Calls, Mixin):
    pass


class BelowMerged(Merged):
    def below(self):
        return self.obj('x')


class Declares(Calls):
    @property
    def obj(self):
        return self._obj

    @obj.setter
    def obj(self, value):
        self._obj = value

    def own(self):
        return self.obj(), self.obj('x')


def answers(cls, *names):
    o = cls()
    o.obj = f
    return [getattr(o, n)() for n in names] + [o.obj('outside'), o._obj is f]


r['a_call_reads_the_property_and_calls_its_value'] = [
    answers(Inherits, 'sub_none', 'sub_one', 'sub_two', 'none', 'one', 'two', 'star'),
    answers(Merged, 'none', 'one', 'two', 'star'),
    answers(BelowMerged, 'below', 'one'),
    answers(Declares, 'own', 'one', 'two')]
r['a_read_only_property_and_one_that_holds_no_callable'] = [
    Inherits().ro_none(), Inherits().ro_one(),
    outcome(Inherits().number_none), outcome(Inherits().number_one)]


class Extends(Mixin):
    @Mixin.obj.setter
    def obj(self, value):
        self._obj = value
        self.seen = value


class BelowExtends(Extends):
    def call(self):
        return self.obj(), self.obj(1)


o = BelowExtends()
o.obj = f
r['a_setter_added_to_an_inherited_property'] = [o.call(), o.seen is f, o._obj is f]


class Nested(Mixin):
    @property
    def busy(self):
        return self._busy

    @busy.setter
    def busy(self, value):
        before = self.obj('before')
        self._busy = value
        self.obj = self.obj
        self.log = [before, self.obj('after'), self.read_only('ro')]


o = Nested()
o.obj = f
o.busy = 5
r['a_call_inside_a_setter_is_a_call'] = [o.log, o.busy, o._obj is f]


class Raises:
    @property
    def p(self):
        return f

    @p.setter
    def p(self, value):
        raise ValueError(value)


class BelowRaises(Raises):
    def call(self):
        return self.p(4)


def store(obj, value):
    obj.p = value


o = BelowRaises()
r['a_setter_that_raises_leaves_calls_alone'] = [
    outcome(lambda: store(o, 3)), o.call(), outcome(lambda: store(o, 5)), o.call()]


def traced():
    try:
        store(o, 3)
    except ValueError as e:
        return [(fs.name, fs.line) for fs in traceback.extract_tb(e.__traceback__)]


r['a_traceback_through_a_setter'] = traced()


class Defaulted:
    @property
    def p(self):
        return self._p

    @p.setter
    def p(self, value=None, *rest):
        self._p = value


class BelowDefaulted(Defaulted):
    def call(self):
        return self.p(), self.p(1)


o = BelowDefaulted()
o.p = f
r['a_setter_with_a_default'] = [o._p is f, o.call(), o._p is f]


def wrapped(fn):
    @functools.wraps(fn)
    def inner(*args):
        return fn(*args)
    return inner


class Decorated:
    @property
    @wrapped
    def p(self):
        return self._p

    @p.setter
    @wrapped
    def p(self, value):
        self._p = value


class BelowDecorated(Decorated):
    def call(self):
        return self.p(), self.p(1)


o = BelowDecorated()
o.p = f
r['decorated_accessors'] = [o.call(), o._p is f, Decorated.p.fget.__name__, Decorated.p.fset.__name__]


class Private:
    @property
    def __cb(self):
        return self._cb

    @__cb.setter
    def __cb(self, value):
        self._cb = value

    def go(self):
        self.__cb = f
        return self.__cb(), self.__cb(1), self._cb is f


r['a_private_property'] = Private().go()

o = Inherits()
fset = Mixin.__dict__['obj'].fset
stores = []
for how in (lambda: fset(o, 'fset'), lambda: fset(o, value='keyword'),
            lambda: Mixin.obj.__set__(o, '__set__'), lambda: setattr(o, 'obj', 'setattr'),
            lambda: object.__setattr__(o, 'obj', 'object.__setattr__')):
    how()
    stores.append(o._obj)
o.obj = 1
o.obj += 4
stores.append(o._obj)
[o.obj] = ['unpacked']
stores.append(o._obj)
for o.obj in ('loop',):
    pass
stores.append(o._obj)
r['every_way_to_store_still_stores'] = stores
r['fset_is_the_function'] = [
    fset.__name__, fset.__code__.co_varnames,
    inspect.isfunction(fset), Mixin.read_only.fset,
    Mixin.obj.fset is Mixin.obj.fset, Mixin.obj.fget.__name__,
    sorted(n for n in dir(Mixin) if 'obj' in n)]


class Parent:
    @property
    def x(self):
        return self._x

    @x.setter
    def x(self, value):
        self._x = value

    @property
    def ro(self):
        return f


class Delegates(Parent):
    @property
    def x(self):
        return super().x

    @x.setter
    def x(self, value):
        super(Delegates, type(self)).x.__set__(self, value)

    @property
    def ro(self):
        return super().ro

    @ro.setter
    def ro(self, value):
        super(Delegates, type(self)).ro.__set__(self, value)

    def up(self):
        return super().x(1), super().ro(1)


def store_ro(obj):
    obj.ro = 1


o = Delegates()
o.x = f
r['a_setter_that_delegates_to_its_parent'] = [
    o._x is f, o.x(1), o.x(), o.up(), o._x is f, outcome(lambda: store_ro(o))]


class Meta(type):
    @property
    def x(cls):
        return cls._x

    @x.setter
    def x(cls, value):
        cls._x = value

    @property
    def ro(cls):
        return f


class K(metaclass=Meta):
    pass


K.x = f
r['a_property_of_a_metaclass'] = [
    K._x is f, K.x(1), K.x(), K.ro(1), K._x is f, outcome(lambda: store_ro(K))]


class First:
    def first(self):
        return 1


class Second(First, Parent):
    def go(self):
        return self.x(1), self.x(), self.ro(1), self.ro()


class BelowSecond(Second):
    def below(self):
        return self.x(1), self.x(), self.ro(1), self.ro()


class SecondDecorated(First, Decorated):
    def go(self):
        return self.p(1), self.p()


def through_a_later_base():
    o = BelowSecond()
    o.x = f
    d = SecondDecorated()
    d.p = f
    answer = [o.go(), o.below(), o._x is f, d.go(), d._p is f, outcome(lambda: store_ro(o))]
    # a plain function the property holds is the value, not a method of o
    o.x = lambda: 'no arguments'
    return answer + [o.x(), o.x is o._x]


r['a_property_from_a_later_base'] = through_a_later_base()


class Replaces(Parent):
    def x(self):
        return 'plain'


class BelowReplaces(Replaces):
    def go(self):
        return self.x()


r['a_method_that_replaces_a_property'] = outcome(BelowReplaces().go)


class Shadows(Parent):
    x = 5
    ro = 6


o = Shadows()
shadowed = [o.x, o.ro]
o.x = 7
o.ro = 8
r['a_class_attribute_that_shadows_a_property'] = shadowed + [o.x, o.ro, Shadows.x, sorted(vars(o))]


class Abstract(abc.ABC):
    @property
    def p(self):
        return 1

    @p.setter
    @abc.abstractmethod
    def p(self, value):
        pass


r['an_abstract_setter'] = [
    sorted(Abstract.__abstractmethods__), Abstract.p.__isabstractmethod__,
    Abstract.p.fset.__isabstractmethod__, outcome(Abstract)]


class Stack(list):
    def take(self):
        return self.pop(), self.pop(0)

    def no_argument(self):
        return self.append()


class Text(io.StringIO):
    def both(self):
        return self.readline(), self.read(2), self.read()


class Base:
    def opt(self):
        return 'base'

    def opt1(self, x):
        return 'base', x


class Optional(Base):
    def opt(self, x=0):
        return 'opt', x


class BelowOptional(Optional):
    def call(self):
        return self.opt(), self.opt(1), self.opt1(2)


r['a_method_with_a_one_argument_form_is_not_a_property'] = [
    Stack([1, 2, 3]).take(), outcome(Stack().no_argument)[:9], Text('a\nbcde').both(), BelowOptional().call()]


class TwoNames:
    @property
    def foo(self):
        return self._v

    @foo.setter
    def oof(self, value):
        self._v = value

    def call(self):
        return self.oof('x'), self.oof()


two = TwoNames()
two.oof = f
r['a_setter_under_another_name_is_a_second_property'] = [
    TwoNames.foo.__name__, TwoNames.oof.__name__, TwoNames.foo.fset,
    TwoNames.oof.fset.__name__, two.call(), two.foo is f,
    outcome(lambda: setattr(two, 'foo', 1))]


class Raises:
    def inner(self):
        raise ValueError

    def outer(self):
        return 1 + self.inner() + 2


def location():
    try:
        Raises().outer()
    except ValueError as e:
        frame = traceback.extract_tb(e.__traceback__)[1]
        source = '        return 1 + self.inner() + 2'
        return frame.name, source[frame.colno:frame.end_colno]


r['a_traceback_points_at_the_whole_call'] = location()


EXPECTED = {
    'a_call_reads_the_property_and_calls_its_value':
        [[('called',),
          ('called', 'x'),
          ('called', 'x', 'y'),
          ('called',),
          ('called', 1),
          ('called', 1, 2),
          ('called', 1),
          ('called', 'outside'),
          True],
         [('called',),
          ('called', 1),
          ('called', 1, 2),
          ('called', 1),
          ('called', 'outside'),
          True],
         [('called', 'x'), ('called', 1), ('called', 'outside'), True],
         [(('called',), ('called', 'x')),
          ('called', 1),
          ('called', 1, 2),
          ('called', 'outside'),
          True]],
    'a_read_only_property_and_one_that_holds_no_callable':
        [('called',),
         ('called', 1),
         "TypeError: 'int' object is not callable",
         "TypeError: 'int' object is not callable"],
    'a_setter_added_to_an_inherited_property':
        [(('called',), ('called', 1)), True, True],
    'a_call_inside_a_setter_is_a_call':
        [[('called', 'before'), ('called', 'after'), ('called', 'ro')], 5, True],
    'a_setter_that_raises_leaves_calls_alone':
        ['ValueError: 3', ('called', 4), 'ValueError: 5', ('called', 4)],
    'a_traceback_through_a_setter':
        [('traced', 'store(o, 3)'),
         ('store', 'obj.p = value'),
         ('p', 'raise ValueError(value)')],
    'a_setter_with_a_default':
        [True, (('called',), ('called', 1)), True],
    'decorated_accessors':
        [(('called',), ('called', 1)), True, 'p', 'p'],
    'a_private_property':
        (('called',), ('called', 1), True),
    'every_way_to_store_still_stores':
        ['fset', 'keyword', '__set__', 'setattr', 'object.__setattr__', 5, 'unpacked', 'loop'],
    'fset_is_the_function':
        ['obj', ('self', 'value'), True, None, True, 'obj', ['obj']],
    'a_setter_that_delegates_to_its_parent':
        [True,
         ('called', 1),
         ('called',),
         (('called', 1), ('called', 1)),
         True,
         "AttributeError: property 'ro' of 'Delegates' object has no setter"],
    'a_property_of_a_metaclass':
        [True,
         ('called', 1),
         ('called',),
         ('called', 1),
         True,
         "AttributeError: property 'ro' of 'Meta' object has no setter"],
    'a_property_from_a_later_base':
        [(('called', 1), ('called',), ('called', 1), ('called',)),
         (('called', 1), ('called',), ('called', 1), ('called',)),
         True,
         (('called', 1), ('called',)),
         True,
         "AttributeError: property 'ro' of 'BelowSecond' object has no setter",
         'no arguments',
         True],
    'a_method_that_replaces_a_property':
        'plain',
    'a_class_attribute_that_shadows_a_property':
        [5, 6, 7, 8, 5, ['ro', 'x']],
    'an_abstract_setter':
        [['p'],
         True,
         True,
         "TypeError: Can't instantiate abstract class Abstract without an implementation for "
         "abstract method 'p'"],
    'a_method_with_a_one_argument_form_is_not_a_property':
        [(3, 1), 'TypeError', ('a\n', 'bc', 'de'), (('opt', 0), ('opt', 1), ('base', 2))],
    'a_setter_under_another_name_is_a_second_property':
        ['foo',
         'oof',
         None,
         'oof',
         (('called', 'x'), ('called',)),
         True,
         "AttributeError: property 'foo' of 'TwoNames' object has no setter"],
    'a_traceback_points_at_the_whole_call':
        ('outer', 'self.inner()'),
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

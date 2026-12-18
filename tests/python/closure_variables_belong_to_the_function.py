"""Fixture: a method's closure variables, its defaults and its ``__class__`` are
the ones of the def statement that made it, whatever it is called on.

Python keeps them on the function.  Grail keeps them on the class the class
statement made, and looked them up from the RECEIVER's class: the nearest class
that had a variable of that name answered.  So a subclass that closed over a
variable named as its base's does gave the base's methods its own, without an
error, and a class statement that ran twice, one result deriving from the other,
recursed in super().

Every check is CPython 3.14's answer.
"""
import dataclasses
import enum
import functools

r = {}
EXPECTED = {}


def check(want):
    def run(f):
        EXPECTED[f.__name__] = want
        try:
            r[f.__name__] = f()
        except Exception as e:
            r[f.__name__] = '%s: %s' % (type(e).__name__, e)
        return f
    return run


def base(v):
    class Base:
        def read(self):
            return v

        def write(self, x):
            nonlocal v
            v = x

        def default(self, a=v, *, k=v):
            return a, k

        def nested(self):
            return [(lambda: v)() for _ in range(1)], list(v for _ in range(1))

        def steps(self):
            yield v
            yield __class__ is Base

        @property
        def prop(self):
            return v

        @prop.setter
        def prop(self, x):
            nonlocal v
            v = x

        @classmethod
        def ofclass(cls):
            return v

        @staticmethod
        def static():
            return v

        @functools.cached_property
        def cached(self):
            return v

        def __len__(self):
            return len(v)

        def __repr__(self):
            return '<%s>' % v

        def __getitem__(self, i):
            return v, i

        def own(self):
            return __class__ is Base
    return Base


def derived(v, *bases):
    class Derived(*bases):
        def mine(self):
            return v, super().read(), __class__ is Derived
    return Derived


def reads(o):
    return [o.read(), o.default(), o.nested(), list(o.steps()), o.prop, o.ofclass(),
            o.static(), o.cached, len(o), repr(o), o[0], o.own()]


def answers(v):
    return [v, (v, v), ([v], [v]), [v, True], v, v, v, v, len(v), '<%s>' % v, (v, 0), True]


@check([answers('base'), ('derived', 'base', True)])
def a_subclass_with_a_variable_of_the_same_name():
    o = derived('derived', base('base'))()
    return [reads(o), o.mine()]


@check([answers('one'), answers('three'), ('joined', 'one', True), 'three', ('three', 'three')])
def two_bases_one_function_made():
    one, three = base('one'), base('three')
    ab, ba = derived('joined', one, three)(), derived('joined', three, one)()
    return [reads(ab), reads(ba), ab.mine(), three.read(ab), three.default(ab)]


@check([('new', 'old', 'new', 'old'), ('new', 'set', 'new', 'set')])
def a_write_reaches_the_methods_own_variable():
    one, two = base('old'), base('old')
    o = derived('d', one, two)()
    o.write('new')
    rows = [(o.read(), two.read(o), one().read(), two().read())]
    two.prop.fset(o, 'set')
    return rows + [(o.read(), two.read(o), one().read(), two().read())]


def layer(v, under):
    class Layer(under):
        def call(self, a=v):
            return [(v, a, __class__ is Layer)] + super().call()

        @property
        def name(self):
            return v + super().name

        @classmethod
        def make(cls):
            return (v,) + super().make()
    return Layer


class Ground:
    name = '.'

    def call(self):
        return []

    @classmethod
    def make(cls):
        return (cls is not Ground,)


@check([[('c', 'c', True), ('b', 'b', True), ('a', 'a', True)], 'cba.', ('c', 'b', 'a', True),
        [('b', 'b', True), ('a', 'a', True)]])
def one_class_statement_stacked_three_times():
    a = layer('a', Ground)
    b = layer('b', a)
    c = layer('c', b)
    return [c().call(), c().name, c.make(), b.call(c())]


@check(['base', ('base', 'base'), '<base>', 'base', 'base', ('base', 'base'), 'base'])
def a_receiver_of_another_class():
    b = base('base')

    def other(v):
        class Other:
            def mine(self):
                return v
        return Other()
    o = other('other')
    return [b.read(o), b.default(o), b.__repr__(o), b.read(3), b.read(None), b.default('text'),
            b.prop.fget(1.5)]


@check(['base', ('base', 'base'), 'base', 'base', 'base', '<base>', 'third'])
def a_function_stored_on_another_class():
    b = base('base')

    def holder(v):
        class Holder:
            def mine(self):
                return v
        return Holder
    h = holder('holder')
    for name in ('read', 'default', 'prop', 'ofclass', 'static', '__repr__'):
        setattr(h, name, b.__dict__[name])

    def under(v):
        class Under(h):
            def last(self):
                return v
        return Under()
    o = under('third')
    return [o.read(), o.default(), o.prop, o.ofclass(), o.static(), repr(o), o.last()]


@check([('patched', 'one'), ('two', ('two', 'two')), 'one', ('one', ('one', 'one'))])
def a_patched_base_still_calls_the_original():
    one, two = base('one'), base('two')
    o = derived('d', one, two)()
    original = one.read

    def patched(self):
        return 'patched', original(self)
    one.read = patched
    rows = [o.read()]
    del one.read, one.default
    rows.append((o.read(), o.default()))
    rows.append(original(o))
    one.read = original
    one.default = derived('e', base('one'))().default.__func__
    return rows + [(o.read(), o.default())]


@check(['one', 'two', ('two', 'two'), 'three'])
def bases_assigned_later():
    class Plain:
        pass
    one, two, three = base('one'), base('two'), base('three')

    class C(Plain, one):
        pass
    rows = [C().read()]
    C.__bases__ = (Plain, two)
    rows += [C().read(), C().default()]
    C.__bases__ = (three, two, one)
    return rows + [C().read()]


@check([('one', True, 'one', 'new'), ('two', True, 'two'), ('three', True, 'one', True, 'two')])
def a_dataclass_with_slots():
    def make(v, *bases):
        @dataclasses.dataclass(slots=True)
        class D(*bases):
            x: int = 0

            def read(self):
                return (v, __class__ is D) + (super().read() if bases else ())

            def write(self, value):
                nonlocal v
                v = value
                return v

            def default(self, a=v):
                return a
        return D
    one, two = make('one'), make('two')
    first = one().read() + (one().default(),)
    three = make('three', one)
    rows = [two().read() + (two().default(),), three().read() + (two.default(two()),)]
    return [first + (make('old')().write('new'),)] + rows


@check([('e', 'ONE', ('f', 'TWO'), 'f.TWO', 'e.ONE'), ('m', ('n', 'm', True), 'n', 1)])
def enums_and_metaclasses():
    def make(v):
        class E(enum.Enum):
            ONE = 1
            TWO = 2

            def read(self):
                return v, self.name

            def __str__(self):
                return v + '.' + self.name
        return E
    e, f = make('e'), make('f')

    def meta(v, *bases):
        class M(*bases):
            def read(cls):
                return v

            def both(cls):
                return v, super().read(), __class__ is M

            @property
            def prop(cls):
                return v

            def __len__(cls):
                return len(v)
        return M
    m = meta('m', type)
    n = meta('n', m)

    class X(metaclass=n):
        pass
    return [e.ONE.read() + (f.TWO.read(), str(f.TWO), str(e.ONE)),
            (m.read(X), X.both(), X.prop, len(X))]


@check([('q', 'p', 'q', 'p')] * 5)
def subclasses_of_a_builtin():
    def make(v, under):
        class B(under):
            def read(self):
                return v

            def default(self, a=v):
                return a
        return B
    rows = []
    for kind in (int, str, list, dict, Exception):
        p = make('p', kind)
        o = make('q', p)()
        rows.append((o.read(), p.read(o), o.default(), p.default(o)))
    return rows


@check([('b', 'b'), ('a', 'a'), ('b', ('a', 'a')), ('a', 'a'), ('b', 'b'), ('a', 'a')])
def decorators_and_partial_methods():
    def make(v, under):
        def tagged(f):
            @functools.wraps(f)
            def wrapper(self):
                return v, f(self)
            return wrapper

        class D(under):
            @tagged
            def read(self):
                return v

            @tagged
            def up(self):
                return super().read() if under is not object else v
            part = functools.partialmethod(lambda self, x: (v, x), v)
        return D
    a = make('a', object)
    b = make('b', a)
    return [b().read(), a.read(b()), b().up(), a.up(b()), b().part(), a().part()]


DISAGREEMENTS = sorted(k for k in EXPECTED if r[k] != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r' % (len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS)

if __name__ == '__main__':
    for key in EXPECTED:
        ok = r[key] == EXPECTED[key]
        print('%-50s %s' % (key, 'OK' if ok else 'FAIL'))
        if not ok:
            print('    got  %r' % (r[key],))
            print('    want %r' % (EXPECTED[key],))
    print(SUMMARY)

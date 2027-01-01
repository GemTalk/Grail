"""A method call goes on meaning what Python means by it after Grail has
remembered, for the class, what the name came to (#3379).

Each check calls a method until Grail has an entry for it, changes what the
name means, and calls it again.  Verified by running this file with CPython.
"""
import gc
import types
import weakref

RESULTS = {}


def check(name, op, expected):
    try:
        got = op()
    except Exception as e:
        got = (type(e).__name__, str(e))
    RESULTS[name] = (type(got) is type(expected) and got == expected) or ascii(got)


def make():
    """A new base and subclass, whose methods have the shapes that are
    remembered: no argument, a default, *args, and keywords."""
    class Base:
        def m(self):
            return 'Base.m'

        def d(self, a=1):
            return 'Base.d', a

        def v(self, *args):
            return 'Base.v', args

        def k(self, *args, **kw):
            return 'Base.k', args, kw

    class Sub(Base):
        pass
    return Base, Sub


def calls(o):
    """The three shapes, called often enough to be remembered."""
    for _ in range(3):
        r = (o.m(), o.d(), o.d(2), o.v(), o.v(1, 2), o.k(), o.k(3))
    return r


BASE = ('Base.m', ('Base.d', 1), ('Base.d', 2), ('Base.v', ()), ('Base.v', (1, 2)),
        ('Base.k', (), {}), ('Base.k', (3,), {}))


def after(change, on_instance=False):
    """What the calls answer once change(Base, Sub, o) has run."""
    Base, Sub = make()
    o = Sub()
    first = calls(o)
    change(Base, Sub, o)
    return first == BASE, calls(o)


NEW = ('new', ('new', 1), ('new', 2), ('new', ()), ('new', (1, 2)), ('new', (), {}), ('new', (3,), {}))


def patch(target):
    target.m = lambda *a: 'new'
    if isinstance(target, type):
        target.d = lambda self, a=1: ('new', a)
        target.v = lambda self, *a: ('new', a)
        target.k = lambda self, *a, **k: ('new', a, k)
    else:
        target.d = lambda a=1: ('new', a)
        target.v = lambda *a: ('new', a)
        target.k = lambda *a, **k: ('new', a, k)


def patch_def(target):
    def m(self):
        return 'new'

    def d(self, a=1):
        return 'new', a

    def v(self, *a):
        return 'new', a

    def k(self, *a, **kw):
        return 'new', a, kw
    target.m, target.d, target.v, target.k = m, d, v, k


def drop(target):
    for n in 'mdvk':
        delattr(target, n)


check('unchanged', lambda: after(lambda b, s, o: None), (True, BASE))
check('patch_base', lambda: after(lambda b, s, o: patch(b)), (True, NEW))
check('patch_sub', lambda: after(lambda b, s, o: patch(s)), (True, NEW))
check('patch_instance', lambda: after(lambda b, s, o: patch(o)), (True, NEW))
check('patch_instance_dict', lambda: after(lambda b, s, o: patch(types.SimpleNamespace()) or o.__dict__.update(
    m=lambda: 'new', d=lambda a=1: ('new', a), v=lambda *a: ('new', a), k=lambda *a, **k: ('new', a, k))),
    (True, NEW))
check('def_on_base', lambda: after(lambda b, s, o: patch_def(b)), (True, NEW))
check('def_on_sub', lambda: after(lambda b, s, o: patch_def(s)), (True, NEW))
check('setattr_on_sub', lambda: after(lambda b, s, o: [setattr(s, n, f) for n, f in (
    ('m', lambda self: 'new'), ('d', lambda self, a=1: ('new', a)),
    ('v', lambda self, *a: ('new', a)), ('k', lambda self, *a, **k: ('new', a, k)))]), (True, NEW))


def patched_then_dropped(where):
    def change(b, s, o):
        t = {'base': b, 'sub': s, 'instance': o}[where]
        patch(t)
        calls(o)
        if where != 'base':
            drop(t)
    return after(change)


check('dropped_from_sub', lambda: patched_then_dropped('sub'), (True, BASE))
check('dropped_from_instance', lambda: patched_then_dropped('instance'), (True, BASE))


def deleted():
    Base, Sub = make()
    o = Sub()
    calls(o)
    del Base.m
    try:
        return o.m()
    except AttributeError as e:
        return str(e)


check('deleted', deleted, "'Sub' object has no attribute 'm'")


def deleted_uncovers():
    Base, Sub = make()

    class Third(Sub):
        def m(self):
            return 'Third.m'

        def d(self, a=3):
            return 'Third.d', a
    o = Third()
    out = [[o.m(), o.d()] for _ in range(3)][-1]
    del Third.m, Third.d
    return out + [[o.m(), o.d()] for _ in range(3)][-1]


check('deleted_uncovers', deleted_uncovers, ['Third.m', ('Third.d', 3), 'Base.m', ('Base.d', 1)])


def with_value(make_value):
    """What o.m() answers when the class's m has become a value."""
    Base, Sub = make()
    o = Sub()
    calls(o)
    Base.m = make_value()
    return o.m()


class Called:
    def __call__(self, *args):
        return 'called', args


class Describes:
    def __get__(self, obj, cls=None):
        return lambda *a: ('described', type(obj).__name__, a)


check('property', lambda: with_value(lambda: property(lambda self: lambda: 'from property')), 'from property')
check('staticmethod', lambda: with_value(lambda: staticmethod(lambda *a: ('static', a))), ('static', ()))
check('classmethod', lambda: with_value(lambda: classmethod(lambda c: c.__name__)), 'Sub')
check('callable_object', lambda: with_value(Called), ('called', ()))
check('descriptor', lambda: with_value(Describes), ('described', 'Sub', ()))
check('class_value', lambda: with_value(lambda: dict), {})
check('not_callable', lambda: with_value(lambda: 5), ('TypeError', "'int' object is not callable"))
check('none_value', lambda: with_value(lambda: None), ('TypeError', "'NoneType' object is not callable"))


def instance_not_callable():
    Base, Sub = make()
    o = Sub()
    calls(o)
    o.m = None
    return o.m()


check('instance_not_callable', instance_not_callable, ('TypeError', "'NoneType' object is not callable"))


def siblings():
    """A value on one instance is not another's."""
    Base, Sub = make()
    a, b = Sub(), Sub()
    calls(a), calls(b)
    a.m = lambda: 'mine'
    a.d = lambda *x: ('mine', x)
    return [(a.m(), b.m(), a.d(1), b.d(1)) for _ in range(3)][-1]


check('siblings', siblings, ('mine', 'Base.m', ('mine', (1,)), ('Base.d', 1)))


def new_class():
    """o.__class__ = Other."""
    Base, Sub = make()

    class Other(Base):
        def m(self):
            return 'Other.m'

        def d(self, a=5):
            return 'Other.d', a
    o = Sub()
    calls(o)
    o.__class__ = Other
    return o.m(), o.d(), o.v()


check('new_class', new_class, ('Other.m', ('Other.d', 5), ('Base.v', ())))


def override_shapes():
    """An override with another signature, each way round."""
    class A:
        def f(self):
            return 'A', 0

        def g(self, a=1):
            return 'A', a

        def h(self, *a):
            return 'A', a

        def i(self, a):
            return 'A', a

    class B(A):
        def f(self, a=2):
            return 'B', a

        def g(self):
            return 'B', 0

        def h(self):
            return 'B', ()

        def i(self, a=7, *b):
            return 'B', a, b
    a, b = A(), B()
    for _ in range(3):
        r = [a.f(), b.f(), b.f(3), a.g(), a.g(2), b.g(), a.h(), a.h(1), b.h(), a.i(1), b.i(), b.i(1), b.i(1, 2)]
    return r


check('override_shapes', override_shapes,
      [('A', 0), ('B', 2), ('B', 3), ('A', 1), ('A', 2), ('B', 0), ('A', ()), ('A', (1,)), ('B', ()),
       ('A', 1), ('B', 7, ()), ('B', 1, ()), ('B', 1, (2,))])


def wrong_count(call):
    Base, Sub = make()
    o = Sub()
    calls(o)
    return call(o)


check('too_many', lambda: wrong_count(lambda o: o.m(1)),
      ('TypeError', 'make.<locals>.Base.m() takes 1 positional argument but 2 were given'))
check('too_many_default', lambda: wrong_count(lambda o: o.d(1, 2)),
      ('TypeError', 'make.<locals>.Base.d() takes from 1 to 2 positional arguments but 3 were given'))


class Needs:
    def m(self, a, b=1):
        return a, b


def missing():
    o = Needs()
    [o.m(1) for _ in range(3)], [o.m(1, 2) for _ in range(3)]
    return o.m()


check('missing', missing, ('TypeError', "Needs.m() missing 1 required positional argument: 'a'"))


def later_def_on_sub():
    """The remembered method is the base's; the subclass gains its own."""
    Base, Sub = make()
    o = Sub()
    calls(o)
    exec('def d(self, a=9): return "late", a', ns := {})
    Sub.d = ns['d']
    return [(o.d(), o.d(1), Base().d()) for _ in range(3)][-1]


check('later_def_on_sub', later_def_on_sub, (('late', 9), ('late', 1), ('Base.d', 1)))


def bases_changed():
    class X:
        def m(self):
            return 'X'

        def d(self, a=1):
            return 'X', a

    class Y:
        def m(self):
            return 'Y'

        def d(self, a=2):
            return 'Y', a

    class Z(X):
        pass
    o = Z()
    first = [(o.m(), o.d()) for _ in range(3)][-1]
    Z.__bases__ = (Y,)
    return first + [(o.m(), o.d()) for _ in range(3)][-1]


check('bases_changed', bases_changed, ('X', ('X', 1), 'Y', ('Y', 2)))


def new_base_has(body):
    """What o.m() answers once o's class has a base with this in place of a def."""
    class X:
        def m(self):
            return 'X'

    class Y:
        pass
    body(Y)

    class P(X):
        pass

    class Q(P):
        pass
    o = Q()
    for _ in range(3):
        o.m()
    P.__bases__ = (Y,)
    return o.m()


check('new_base_has_a_function', lambda: new_base_has(
    lambda c: setattr(c, 'm', lambda self: 'stored')), 'stored')
check('new_base_has_a_staticmethod', lambda: new_base_has(
    lambda c: setattr(c, 'm', staticmethod(lambda: 'static'))), 'static')
check('new_base_has_a_classmethod', lambda: new_base_has(
    lambda c: setattr(c, 'm', classmethod(lambda cls: cls.__name__))), 'Q')
check('new_base_has_a_property', lambda: new_base_has(
    lambda c: setattr(c, 'm', property(lambda self: lambda: 'property'))), 'property')
check('new_base_has_a_value', lambda: new_base_has(
    lambda c: setattr(c, 'm', 5)), ('TypeError', "'int' object is not callable"))
check('new_base_has_nothing', lambda: new_base_has(
    lambda c: None), ('AttributeError', "'Q' object has no attribute 'm'"))


def two_bases():
    """A def that comes from the second base."""
    class X:
        pass

    class Y:
        def m(self):
            return 'Y'

        def d(self, a=2):
            return 'Y', a

    class Z(X, Y):
        pass
    o = Z()
    first = [(o.m(), o.d()) for _ in range(3)][-1]
    Y.m = lambda self: 'patched'
    X.d = lambda self, a=4: ('X', a)
    return first + [(o.m(), o.d()) for _ in range(3)][-1]


check('two_bases', two_bases, ('Y', ('Y', 2), 'patched', ('X', 4)))


# ---- classes that answer reads themselves
class Hooked:
    log = []

    def __getattribute__(self, name):
        object.__getattribute__(self, 'log').append(name)
        return object.__getattribute__(self, name)

    def m(self):
        return 'hooked'

    def d(self, a=1):
        return 'hooked', a


def hooked():
    o = Hooked()
    Hooked.log.clear()
    r = [(o.m(), o.d(), o.d(2)) for _ in range(3)][-1]
    return r, Hooked.log


check('getattribute', hooked, (('hooked', ('hooked', 1), ('hooked', 2)), ['m', 'd', 'd'] * 3))


def hook_assigned():
    Base, Sub = make()
    o = Sub()
    calls(o)
    Sub.__getattribute__ = lambda self, name: lambda *a: (name, a)
    return o.m(), o.d(), o.d(1)


check('getattribute_assigned', hook_assigned, (('m', ()), ('d', ()), ('d', (1,))))


class Missing:
    def __getattr__(self, name):
        return lambda *a: (name, a)


def missing_hook():
    o = Missing()
    first = [(o.m(), o.d(1)) for _ in range(3)][-1]
    Missing.m = lambda self: 'defined'
    return first, o.m(), o.d(1)


check('getattr', missing_hook, ((('m', ()), ('d', (1,))), 'defined', ('d', (1,))))


class Slots:
    __slots__ = ('m', 'x')

    def d(self, a=1):
        return 'slots', a


def slots():
    o = Slots()
    o.m = lambda: 'one'
    first = [o.m() for _ in range(3)][-1]
    o.m = lambda: 'two'
    return first, o.m(), [o.d() for _ in range(3)][-1]


check('slots', slots, ('one', 'two', ('slots', 1)))


class Later:
    def __init__(self):
        self.x = 1

    def m(self):
        return 'def'

    def switch(self):
        self.m = lambda: 'own'


def switch():
    o = Later()
    first = [o.m() for _ in range(3)][-1]
    o.switch()
    return first, o.m(), Later().m()


check('instance_gains_its_own', switch, ('def', 'own', 'def'))


# ---- receivers of other kinds
class L(list):
    def size(self):
        return len(self)


def native_sub():
    """A builtin's own method, on a Python subclass that then replaces it."""
    o = L([3, 1, 2])
    first = [(o.copy(), o.size(), o.count(1)) for _ in range(3)][-1]
    L.copy = lambda self: 'copied'
    L.count = lambda self, x: ('counted', x)
    return first, o.copy(), o.size(), o.count(1)


check('native_subclass', native_sub, (([3, 1, 2], 3, 1), 'copied', 3, ('counted', 1)))


def builtins_():
    out = []
    for _ in range(3):
        l, d, s = [2, 1], {'a': 1}, ' x '
        l.sort()
        out = [l, l.pop(), list(d.items()), d.copy(), s.strip(), s.upper(), (5).bit_length(), (2.0).is_integer(),
               b'a'.hex(), {1}.copy(), d.popitem(), d.pop('zz', 0)]
    return out


check('builtins', builtins_, [[1], 2, [('a', 1)], {'a': 1}, 'x', ' X ', 3, True, '61', {1}, ('a', 1), 0])


class Holder:
    Inner = Later
    made = dict

    @classmethod
    def c(cls):
        return cls.__name__

    @staticmethod
    def s():
        return 'static'

    @property
    def p(self):
        return lambda: 'from property'


def class_attributes():
    o = Holder()
    return [(type(o.Inner()).__name__, o.made(), o.c(), o.s(), o.p()) for _ in range(3)][-1]


check('class_attributes', class_attributes, ('Later', {}, 'Holder', 'static', 'from property'))


def module_receiver():
    """A module behind a local: o.m() calls what its namespace holds."""
    o = types.ModuleType('made')
    o.m = lambda: 'module'
    o.cls = dict
    first = [(o.m(), o.cls()) for _ in range(3)][-1]
    o.m = lambda: 'changed'
    return first, o.m()


check('module', module_receiver, (('module', {}), 'changed'))


def generator_receiver():
    def g():
        yield 1
    o = g()
    return next(o), o.close()


check('generator', generator_receiver, (1, None))


# ---- what a call may do while it runs
def patched_by_argument():
    """The name is looked up before the arguments are evaluated."""
    Base, Sub = make()
    o = Sub()
    calls(o)

    def arg():
        Base.d = lambda self, a=0: ('late', a)
        return 1
    return o.d(arg()), o.d(1)


check('patched_by_argument', patched_by_argument, (('Base.d', 1), ('late', 1)))


def instance_changed_by_argument():
    Base, Sub = make()
    o = Sub()
    calls(o)
    return o.v(setattr(o, 'v', len)), o.v('abc')


check('instance_changed_by_argument', instance_changed_by_argument, (('Base.v', (None,)), 3))


def keywords():
    """The same names called with keywords, and with many arguments."""
    Base, Sub = make()
    o = Sub()
    calls(o)
    kw = {'x': 1}
    return [(o.d(a=5), o.k(1, x=2), o.k(*(1, 2), **kw), o.v(1, 2, 3, 4, 5), o.k(1, 2, 3, 4, y=6), o.d(*[7]))
            for _ in range(3)][-1]


check('keywords', keywords,
      (('Base.d', 5), ('Base.k', (1,), {'x': 2}), ('Base.k', (1, 2), {'x': 1}), ('Base.v', (1, 2, 3, 4, 5)),
       ('Base.k', (1, 2, 3, 4), {'y': 6}), ('Base.d', 7)))


def keyword_errors():
    Base, Sub = make()
    o = Sub()
    calls(o)
    out = []
    for f in (lambda: o.m(x=1), lambda: o.d(1, a=2), lambda: o.d(z=3), lambda: [].append(x=1)):
        try:
            out.append(f())
        except TypeError as e:
            out.append(str(e))
    return out


check('keyword_errors', keyword_errors,
      ["make.<locals>.Base.m() got an unexpected keyword argument 'x'",
       "make.<locals>.Base.d() got multiple values for argument 'a'",
       "make.<locals>.Base.d() got an unexpected keyword argument 'z'",
       'list.append() takes no keyword arguments'])


def nearer_without_parameter():
    """A nearer def that takes no parameter hides a base's that takes some."""
    class A:
        def f(self, a=1, *b):
            return 'A', a

    class B(A):
        def f(self):
            return 'B'
    o = B()
    out = [o.f() for _ in range(3)]
    try:
        out.append(o.f(1, *()))
    except TypeError as e:
        out.append(type(e).__name__)
    return out


check('nearer_without_parameter', nearer_without_parameter, ['B', 'B', 'B', 'TypeError'])


def patched_by_itself():
    class Once:
        def m(self):
            type(self).m = lambda self: 'second'
            return 'first'
    o = Once()
    return [o.m() for _ in range(3)]


check('patched_by_itself', patched_by_itself, ['first', 'second', 'second'])


def varargs_are_new():
    """Each call has its own arguments tuple and keyword dict."""
    class K:
        def m(self, *a, **k):
            k['seen'] = len(k)
            return a, k
    o = K()
    return [o.m() for _ in range(3)]


check('varargs_are_new', varargs_are_new, [((), {'seen': 0})] * 3)


def captured():
    """A bound method read before a change goes on running what it read."""
    Base, Sub = make()
    o = Sub()
    calls(o)
    f, g = o.m, o.d
    patch(Base)
    return f(), g(4), o.m(), o.d(4)


check('captured', captured, ('Base.m', ('Base.d', 4), 'new', ('new', 4)))


def wrapper_calls_saved():
    """mock.patch.object(obj, 'm', wraps=obj.m)."""
    Base, Sub = make()
    o = Sub()
    calls(o)
    saved = o.m
    o.m = lambda: 'wrapped ' + saved()
    return [o.m() for _ in range(3)][-1]


check('wrapper_calls_saved', wrapper_calls_saved, 'wrapped Base.m')


def recursion():
    class R:
        def m(self, other=None):
            return self.m(self)

        def z(self):
            o = self
            return o.z()
    out = []
    for f in (R().m, R().z):
        try:
            f()
        except RecursionError:
            out.append('RecursionError')
    return out


check('recursion', recursion, ['RecursionError'] * 2)


def remembered():
    """Weak references to an object and its classes, after calls."""
    Base, Sub = make()
    o = Sub()
    calls(o)
    return weakref.ref(o), weakref.ref(Sub), weakref.ref(Base)


def classes_die():
    """What is remembered does not keep a class."""
    refs = remembered()
    gc.collect()
    return [r() is None for r in refs]


check('classes_die', classes_die, [True] * 3)


def traceback_lines():
    """The traceback has the two Python frames and no other."""
    class T:
        def m(self):
            raise ValueError('m')

        def d(self, a=1):
            raise ValueError('d')
    o = T()
    out = []
    for call in (lambda: o.m(), lambda: o.d(), lambda: o.d(1)):
        for _ in range(3):
            try:
                call()
            except ValueError as e:
                names, tb = [], e.__traceback__
                while tb:
                    names.append(tb.tb_frame.f_code.co_name)
                    tb = tb.tb_next
        out.append(names)
    return out


check('traceback', traceback_lines, [['traceback_lines', '<lambda>', 'm'], ['traceback_lines', '<lambda>', 'd'],
                                     ['traceback_lines', '<lambda>', 'd']])


# ---- other ways to change a class
def changed(change, meta=type):
    """What the calls answer after change(Base, Sub), on classes of meta."""
    class Base(metaclass=meta):
        def m(self):
            return 'Base.m'

        def d(self, a=1):
            return 'Base.d', a

    class Sub(Base):
        pass
    o = Sub()
    for _ in range(3):
        o.m(), o.d(), o.d(2)
    change(Base, Sub)
    return [(o.m(), o.d(), o.d(2)) for _ in range(3)][-1]


CHANGED = ('new', ('new', 1), ('new', 2))
TWO = (('m', lambda self: 'new'), ('d', lambda self, a=1: ('new', a)))


class SetsThroughSuper(type):
    def __setattr__(cls, name, value):
        super().__setattr__(name, value)


class Plain(type):
    pass


def through_type(b, s):
    for n, f in TWO:
        type.__setattr__(b, n, f)


def through_setattr(b, s):
    for n, f in TWO:
        setattr(b, n, f)


def through_mock(b, s):
    from unittest import mock
    for n, f in TWO:
        mock.patch.object(s, n, f).start()


def through_mock_and_back(b, s):
    from unittest import mock
    o = s()
    for n, f in TWO:
        with mock.patch.object(s, n, f):
            for _ in range(3):
                getattr(o, n), o.m(), o.d()


def through_a_method(b, s):
    """The class changed by code that runs in one of its own methods."""
    b.change = classmethod(through_setattr)
    b.change(b)


check('type_setattr', lambda: changed(through_type), CHANGED)
check('metaclass_setattr', lambda: changed(through_setattr, SetsThroughSuper), CHANGED)
check('metaclass', lambda: changed(through_setattr, Plain), CHANGED)
check('metaclass_type_setattr', lambda: changed(through_type, SetsThroughSuper), CHANGED)
check('mock', lambda: changed(through_mock), CHANGED)
check('mock_undone', lambda: changed(through_mock_and_back), ('Base.m', ('Base.d', 1), ('Base.d', 2)))
check('classmethod_changes', lambda: changed(through_a_method), CHANGED)


def type_call():
    """Classes made by type(), which share their functions."""
    ns = {'m': lambda self: 'made', 'd': lambda self, a=1: ('made', a)}
    A = type('A', (), dict(ns))
    B = type('B', (A,), {'m': lambda self: 'B made'})
    a, b = A(), B()
    for _ in range(3):
        first = a.m(), b.m(), a.d(), b.d(4)
    A.d = lambda self, a=0: ('changed', a)
    return first, a.d(), b.d(5), b.m()


check('type_call', type_call, (('made', 'B made', ('made', 1), ('made', 4)), ('changed', 0), ('changed', 5), 'B made'))


def same_name_again():
    """A class statement that runs again makes another class."""
    out = []
    for i in range(3):
        class C:
            n = i

            def m(self):
                return self.n

            def d(self, a=i):
                return a
        o = C()
        out.append([(o.m(), o.d(), o.d(7)) for _ in range(3)][-1])
    return out


check('same_name_again', same_name_again, [(0, 0, 7), (1, 1, 7), (2, 2, 7)])


def instance_dict_replaced():
    Base, Sub = make()
    o = Sub()
    calls(o)
    o.__dict__ = {'m': lambda: 'dict', 'd': lambda a=0: ('dict', a)}
    first = o.m(), o.d(), o.d(1)
    o.__dict__ = {}
    return first, o.m(), o.d(), o.d(1)


check('instance_dict_replaced', instance_dict_replaced,
      (('dict', ('dict', 0), ('dict', 1)), 'Base.m', ('Base.d', 1), ('Base.d', 1)))


def exception_instance():
    class E(ValueError):
        def m(self):
            return 'E', self.args

        def d(self, a=1):
            return a
    e = E('x')
    first = [(e.m(), e.d(), e.d(2)) for _ in range(3)][-1]
    e.m = lambda: 'own'
    return first, e.m(), E('y').m()


check('exception_instance', exception_instance, ((('E', ('x',)), 1, 2), 'own', ('E', ('y',))))


def enum_member():
    import enum

    class Color(enum.Enum):
        RED = 1

        def m(self):
            return self.name

        def d(self, a=1):
            return self.value, a
    return [(Color.RED.m(), Color.RED.d(), Color.RED.d(2)) for _ in range(3)][-1]


check('enum_member', enum_member, ('RED', (1, 1), (1, 2)))


def number_subclass():
    class I(int):
        def m(self):
            return 'I', int(self)

        def bit_length(self, extra=0):
            return 'mine', extra
    i = I(5)
    first = [(i.m(), i.bit_length(), i.bit_length(1), i.conjugate()) for _ in range(3)][-1]
    I.conjugate = lambda self: 'stored'
    return first, i.conjugate()


check('number_subclass', number_subclass, ((('I', 5), ('mine', 0), ('mine', 1), 5), 'stored'))


def private_names():
    class P:
        def __hidden(self, a=1):
            return 'hidden', a

        def show(self, other):
            return other.__hidden(), other.__hidden(2)
    p, q = P(), P()
    first = [p.show(q) for _ in range(3)][-1]
    q._P__hidden = lambda a=0: ('own', a)
    return first, p.show(q)


check('private_names', private_names, ((('hidden', 1), ('hidden', 2)), (('own', 0), ('own', 2))))


def in_threads():
    import threading
    Base, Sub = make()
    o, out = Sub(), []
    ts = [threading.Thread(target=lambda: out.append(calls(o) == BASE)) for _ in range(3)]
    [t.start() for t in ts], [t.join() for t in ts]
    return out


check('in_threads', in_threads, [True] * 3)


class Runs:
    """Whose methods call the method that makes classes and lets them go."""
    def outer(self, n):
        return self.inner() if n == 0 else Runs.again(self, n - 1)

    def again(self, n):
        return self.outer(n)

    def inner(self):
        Base, Sub = make()
        o = Sub()
        for _ in range(3):
            o.m(), o.d()
        refs = weakref.ref(o), weakref.ref(Sub), weakref.ref(Base)
        del o, Base, Sub
        gc.collect()
        return [r() for r in refs]


def freed_under_a_running_call():
    r = Runs()
    return [r.outer(n) for n in (0, 1, 2)]


check('freed_under_a_running_call', freed_under_a_running_call, [[None] * 3] * 3)


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for _name, _got in RESULTS.items():
        print('OK' if _got is True else 'FAIL', _name, '' if _got is True else _got)

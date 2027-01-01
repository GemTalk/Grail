"""An explicit call of a dunder, ``c.__enter__()``, goes on meaning what Python
means by it after Grail has remembered, for the class, what the name came to
(#3377).

Each check makes the call until Grail has an entry for it, changes what the name
means, and makes it again.  Verified by running this file with CPython.
"""
import dataclasses
import enum
import gc
import types

RESULTS = {}


def check(name, op, expected):
    try:
        got = op()
    except Exception as e:
        got = (type(e).__name__, str(e))
    RESULTS[name] = (type(got) is type(expected) and got == expected) or ascii(got)


def make():
    class Base:
        def __init__(self, a=0, *args, **kw):
            self.a, self.rest = a, (args, kw)

        def __enter__(self):
            return 'enter', self.a

        def __exit__(self, t, v, tb):
            return 'exit', t

        def __call__(self, *args, **kw):
            return 'call', args, kw

        def __len__(self):
            return 7

        def __eq__(self, other):
            return 'eq', other

        def __hash__(self):
            return 11

        def __custom__(self, x=1):
            return 'custom', x

    class Sub(Base):
        pass
    return Base, Sub


def calls(o):
    for _ in range(3):
        r = (o.__enter__(), o.__exit__(None, None, None), o.__call__(1, k=2), o.__call__(),
             o.__len__(), o.__eq__(3), o.__hash__(), o.__custom__(), o.__custom__(5), o.__custom__(x=6))
    return r


PLAIN = (('enter', 0), ('exit', None), ('call', (1,), {'k': 2}), ('call', (), {}),
         7, ('eq', 3), 11, ('custom', 1), ('custom', 5), ('custom', 6))
NEW = ('new enter', 'new exit', 'new call', 'new call', 8, 'new eq', 12, 'new 1', 'new 5', 'new 6')


def patch(target):
    target.__enter__ = lambda *a: 'new enter'
    target.__exit__ = lambda *a: 'new exit'
    target.__call__ = lambda *a, **k: 'new call'
    target.__len__ = lambda *a: 8
    target.__eq__ = lambda *a: 'new eq'
    target.__hash__ = lambda *a: 12
    if isinstance(target, type):
        target.__custom__ = lambda self, x=1: 'new %d' % x
    else:
        target.__custom__ = lambda x=1: 'new %d' % x


def after(change):
    Base, Sub = make()
    o = Sub()
    first = calls(o)
    change(Base, Sub, o)
    return first == PLAIN, calls(o)


check('unchanged', lambda: after(lambda b, s, o: None), (True, PLAIN))
check('patch_base', lambda: after(lambda b, s, o: patch(b)), (True, NEW))
check('patch_sub', lambda: after(lambda b, s, o: patch(s)), (True, NEW))
check('patch_instance', lambda: after(lambda b, s, o: patch(o)), (True, NEW))
check('collected', lambda: after(lambda b, s, o: gc.collect()), (True, PLAIN))


def patched_then_dropped():
    def change(b, s, o):
        patch(s)
        calls(o)
        for n in ('enter', 'exit', 'call', 'len', 'eq', 'hash', 'custom'):
            delattr(s, '__%s__' % n)
    return after(change)


check('patched_then_dropped', patched_then_dropped, (True, PLAIN))


def another_instance():
    """One object's own value is not another's."""
    Base, Sub = make()
    a, b = Sub(1), Sub(2)
    b.__enter__ = lambda: 'mine'
    got = [(a.__enter__(), b.__enter__()) for _ in range(3)]
    del b.__enter__
    return got, b.__enter__()


check('another_instance', another_instance, ([(('enter', 1), 'mine')] * 3, ('enter', 2)))


def init_again():
    Base, Sub = make()
    o = Sub()
    got = []
    for i in range(4):
        got.append((o.__init__(i, 9, k=i), o.a, o.rest))
    return got


check('init_again', init_again, [(None, i, ((9,), {'k': i})) for i in range(4)])


def class_binders():
    """__new__, called from an instance, gets what the caller passes, and
    __init_subclass__ and __class_getitem__ the class."""
    class A:
        seen = []

        def __new__(cls, *args):
            A.seen.append((cls.__name__, args))
            return object.__new__(cls)

        def __init_subclass__(cls, **kw):
            A.seen.append(('sub', cls.__name__, kw))

        def __class_getitem__(cls, item):
            return cls.__name__, item

    class B(A):
        pass
    a = B()
    A.seen.clear()
    for i in range(3):
        a.__new__(A)
        B.__init_subclass__(x=i)
        A.seen.append(B.__class_getitem__(i))
    return A.seen


check('class_binders', class_binders, [
    x for i in range(3) for x in (('A', ()), ('sub', 'B', {'x': i}), ('B', i))])


def other_kinds():
    """A dunder that is not a plain method."""
    class A:
        @staticmethod
        def __s__(x):
            return 's', x

        @classmethod
        def __c__(cls, x):
            return cls.__name__, x

        @property
        def __p__(self):
            self.n = getattr(self, 'n', 0) + 1
            n = self.n
            return lambda x: (n, x)

        __v__ = len
        __hash__ = None

    class B(A):
        pass
    o = B()
    got = [(o.__s__(i), o.__c__(i), o.__p__(i), o.__v__('abc')) for i in range(3)]
    try:
        o.__hash__()
    except TypeError as e:
        got.append(str(e))
    return got


check('other_kinds', other_kinds, [
    (('s', i), ('B', i), (i + 1, i), 3) for i in range(3)] + ["'NoneType' object is not callable"])


def native_bases():
    """A subclass of a built-in type, calling its own dunders and the type's."""
    class L(list):
        def __len__(self):
            return 100 + list.__len__(self)

        def __getitem__(self, i):
            return 'item', i

    class D(dict):
        def __missing__(self, k):
            return 'missing', k

    class I(int):
        def __add__(self, o):
            return 'add', o

    class S(str):
        def __contains__(self, x):
            return 'contains'

    class E(ValueError):
        def __str__(self):
            return 'E!'
    l, d, i, s, e = L([1, 2]), D(a=1), I(4), S('ab'), E('x')
    got = []
    for _ in range(3):
        got.append((l.__len__(), l.__getitem__(0), l.__contains__(2), l.__eq__([1, 2]),
                    d.__missing__('z'), d.__getitem__('q'), d.__getitem__('a'), d.__len__(),
                    i.__add__(1), i.__sub__(1), i.__eq__(4), i.__hash__(),
                    s.__contains__('a'), s.__len__(), s.__add__('c'), e.__str__(), e.__repr__()))
    return got


check('native_bases', native_bases, [
    (102, ('item', 0), True, True, ('missing', 'z'), ('missing', 'q'), 1, 1,
     ('add', 1), 3, True, 4, 'contains', 2, 'abc', 'E!', "E('x')")] * 3)


def inherited_from_object():
    class A:
        pass
    a, b = A(), A()
    return [(a.__eq__(a), a.__eq__(b), a.__ne__(a), a.__ne__(b), a.__hash__() == hash(a), a.__init__(),
             a.__repr__() == repr(a), a.__str__() == str(a), a.__format__('') == str(a),
             a.__sizeof__() > 0, a.__dir__() == A().__dir__()) for _ in range(3)]


check('inherited_from_object', inherited_from_object, [
    (True, NotImplemented, False, NotImplemented, True, None, True, True, True, True, True)] * 3)


def getattr_hooks():
    class A:
        def __getattr__(self, name):
            return lambda *a: (name, a)

        def __len__(self):
            return 2

    class B:
        def __getattribute__(self, name):
            if name == '__len__':
                return lambda: 'taken over'
            return object.__getattribute__(self, name)

        def __len__(self):
            return 2
    a, b = A(), B()
    got = [(a.__enter__(), a.__len__(), a.__getattr__('q')(1), b.__len__()) for _ in range(3)]
    A.__getattribute__ = lambda self, name: lambda *a: 'later'
    got.append((a.__len__(), a.__enter__()))
    return got


check('getattr_hooks', getattr_hooks, [
    (('__enter__', ()), 2, ('q', (1,)), 'taken over')] * 3 + [('later', 'later')])


def slots():
    class A:
        __slots__ = ('__enter__', 'b')

        def __exit__(self, *a):
            return a
    a = A()
    got = []
    for i in range(3):
        a.__enter__ = lambda i=i: i
        got.append((a.__enter__(), a.__exit__(1, 2, 3, 4)))
    return got


check('slots', slots, [(i, (1, 2, 3, 4)) for i in range(3)])


def new_class():
    class A:
        def __enter__(self):
            return 'A'

    class B:
        def __enter__(self):
            return 'B'

    class C(A):
        pass
    a, c = A(), C()
    got = [(a.__enter__(), c.__enter__()) for _ in range(3)]
    a.__class__ = B
    C.__bases__ = (B,)
    return got, a.__enter__(), c.__enter__()


check('new_class', new_class, ([('A', 'A')] * 3, 'B', 'B'))


def generated():
    @dataclasses.dataclass(order=True)
    class P:
        x: int
        y: int = 2

    class Color(enum.Enum):
        RED = 1

        def __call__(self, x):
            return self.name, x
    p = P(1)
    got = [(p.__eq__(P(1, 2)), p.__lt__(P(5)), p.__repr__().split('.')[-1], p.__init__(1), p.y,
            Color.RED.__call__(i), Color.RED.__repr__())
           for i in range(3)]
    return got


check('generated', generated, [
    (True, True, 'P(x=1, y=2)', None, 2, ('RED', i), '<Color.RED: 1>') for i in range(3)])


def wrong_count():
    Base, Sub = make()
    o = Sub()
    calls(o)
    got = []
    for call in (lambda: o.__enter__(1), lambda: o.__exit__(), lambda: o.__exit__(1, 2, 3, 4),
                 lambda: o.__len__(x=1), lambda: o.__custom__(1, 2)):
        for _ in range(2):
            try:
                got.append(call())
            except TypeError as e:
                got.append(str(e).replace('make.<locals>.', ''))
    return got


check('wrong_count', wrong_count, [m for m in (
    'Base.__enter__() takes 1 positional argument but 2 were given',
    "Base.__exit__() missing 3 required positional arguments: 't', 'v', and 'tb'",
    'Base.__exit__() takes 4 positional arguments but 5 were given',
    "Base.__len__() got an unexpected keyword argument 'x'",
    'Base.__custom__() takes from 1 to 2 positional arguments but 3 were given') for _ in range(2)])


def changed_by_the_argument():
    """The method is loaded before the arguments are evaluated."""
    Base, Sub = make()
    o = Sub()
    calls(o)

    def change():
        patch(Sub)
        return 5
    return o.__custom__(change()), o.__custom__(5)


check('changed_by_the_argument', changed_by_the_argument, (('custom', 5), 'new 5'))


def module_objects():
    m = types.ModuleType('m')
    m.__enter__ = lambda: 'enter'
    got = [m.__enter__() for _ in range(3)]
    m.__enter__ = lambda: 'again'
    return got, m.__enter__()


check('module_objects', module_objects, (['enter'] * 3, 'again'))


def metaclass_calls():
    """An object that is a class: its metaclass's dunders, and its own."""
    class M(type):
        def __call__(cls, *a):
            return 'M call', a

        def __len__(cls):
            return 3

    class A(metaclass=M):
        def __enter__(self):
            return 'enter'
    a = object.__new__(A)
    return [(A(1), A.__call__(2), A.__len__(), A.__enter__(a), a.__enter__()) for _ in range(3)]


check('metaclass_calls', metaclass_calls, [
    (('M call', (1,)), ('M call', (2,)), 3, 'enter', 'enter')] * 3)


def private_and_odd_names():
    class A:
        def __p(self):
            return 'private'

        def ___three(self):
            return 'three'

        def _one_(self):
            return 'one'

        def get(self):
            return self.__p(), self.___three(), self._one_()
    a = A()
    return [a.get() for _ in range(3)], a._A__p()


check('private_and_odd_names', private_and_odd_names, ([('private', 'three', 'one')] * 3, 'private'))


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK ' + name if got is True else 'FAIL %s %s' % (name, got))

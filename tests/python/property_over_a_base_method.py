"""A property, or another descriptor, over a method its base calls as ``self.k()``.

    class A:
        def k(self): return 'A.k'
        def call(self): return self.k()

    class B(A):
        @property
        def k(self): return func

    B().call()      # func(), as Python calls it

Inside A's methods ``self.k()`` is compiled to a send to the instance, and the
getter of B's property answers to the same selector, so the call answered func
itself instead of calling it.  With a default or ``*args`` in A's def the send
reached the getter's own wrapper and raised TypeError; ``k = property(...)``
ran A's method; two arguments ran A's method too.  Python reads the attribute
and calls what it gets, so every one of these must too, and so must a property
stored on B after its class statement, ``B.k = property(...)'', which ran A's
method as well.  So must ``@property'' over another decorator, which Grail
builds as a property object rather than a getter and setter, and which ran A's
method for ``self.k()'' and ``self.k(1)''.  After ``del B.k'' A's method is
what runs and what a read finds, on B and on its instances.

Every expectation was measured against CPython 3.14.
"""

import functools

RESULTS = {}


def outcome(thunk):
    try:
        return thunk()
    except Exception as e:
        return type(e).__name__


def check(name, thunk, want):
    got = outcome(thunk)
    RESULTS[name] = True if got == want else 'got: ' + repr(got)[:200]


def func(*args, **kw):
    return 'func', args, sorted(kw)


def other(*args, **kw):
    return 'other', args, sorted(kw)


def wraps(f):
    @functools.wraps(f)
    def wrapper(*args, **kw):
        return f(*args, **kw)
    return wrapper


# The base's own def of k, in each shape Grail compiles differently, and the
# calls each shape's own methods make.  A call the def itself would refuse is
# still a call of the property's value, which takes anything.
CALLS = ('call0', 'call1', 'call2', 'splat', 'keyword')
ARGS = {'call0': ((), []), 'call1': ((1,), []), 'call2': ((1, 2), []),
        'splat': ((1,), []), 'keyword': ((), ['x'])}


def bases():
    class Plain:
        def k(self): return 'base'
        def call0(self): return self.k()
        def call1(self): return self.k(1)
        def call2(self): return self.k(1, 2)
        def splat(self): return self.k(*(1,))
        def keyword(self): return self.k(x=1)
        def read(self): return self.k

    class One:
        def k(self, x): return 'base'
        def call0(self): return self.k()
        def call1(self): return self.k(1)
        def call2(self): return self.k(1, 2)
        def splat(self): return self.k(*(1,))
        def keyword(self): return self.k(x=1)
        def read(self): return self.k

    class Two:
        def k(self, x, y): return 'base'
        def call0(self): return self.k()
        def call1(self): return self.k(1)
        def call2(self): return self.k(1, 2)
        def splat(self): return self.k(*(1,))
        def keyword(self): return self.k(x=1)
        def read(self): return self.k

    class Default:
        def k(self, x=0): return 'base'
        def call0(self): return self.k()
        def call1(self): return self.k(1)
        def call2(self): return self.k(1, 2)
        def splat(self): return self.k(*(1,))
        def keyword(self): return self.k(x=1)
        def read(self): return self.k

    class Star:
        def k(self, *a, **kw): return 'base'
        def call0(self): return self.k()
        def call1(self): return self.k(1)
        def call2(self): return self.k(1, 2)
        def splat(self): return self.k(*(1,))
        def keyword(self): return self.k(x=1)
        def read(self): return self.k

    class KeywordOnly:
        def k(self, *, x=0): return 'base'
        def call0(self): return self.k()
        def call1(self): return self.k(1)
        def call2(self): return self.k(1, 2)
        def splat(self): return self.k(*(1,))
        def keyword(self): return self.k(x=1)
        def read(self): return self.k

    class Class:
        @classmethod
        def k(cls, *a, **kw): return 'base'
        def call0(self): return self.k()
        def call1(self): return self.k(1)
        def call2(self): return self.k(1, 2)
        def splat(self): return self.k(*(1,))
        def keyword(self): return self.k(x=1)
        def read(self): return self.k

    class Static:
        @staticmethod
        def k(*a, **kw): return 'base'
        def call0(self): return self.k()
        def call1(self): return self.k(1)
        def call2(self): return self.k(1, 2)
        def splat(self): return self.k(*(1,))
        def keyword(self): return self.k(x=1)
        def read(self): return self.k

    return [Plain, One, Two, Default, Star, KeywordOnly, Class, Static]


class Getter:
    """A descriptor with only __get__: an instance's own value wins over it."""
    def __get__(self, obj, owner=None):
        return func


class Data:
    """A data descriptor: it wins over an instance's own value."""
    def __get__(self, obj, owner=None):
        return func

    def __set__(self, obj, value):
        raise AttributeError('read-only')


# What the subclass puts over k, and what every call then answers: the value
# called with the arguments, or the error calling it raises.
def overs(Base):
    class Decorated(Base):
        @property
        def k(self): return func

    class Assigned(Base):
        k = property(lambda self: func)

    class WithSetter(Base):
        @property
        def k(self): return func

        @k.setter
        def k(self, value): self.stored = value

    class Cached(Base):
        @functools.cached_property
        def k(self): return func

    class NonData(Base):
        k = Getter()

    class DataDescriptor(Base):
        k = Data()

    class NotCallable(Base):
        @property
        def k(self): return 3

    class Wrapped(Base):
        @property
        @wraps
        def k(self): return func

    return [(Decorated, True), (Assigned, True), (WithSetter, True), (Cached, True),
            (NonData, True), (DataDescriptor, True), (NotCallable, False), (Wrapped, True)]


def want(callable_, call, to=func):
    if not callable_:
        return 'TypeError'
    args, kw = ARGS[call]
    return to.__name__, args, kw


def everything(name, o, callable_, to=func):
    for call in CALLS:
        check(name + ' ' + call, getattr(o, call), want(callable_, call, to))
    check(name + ' read', o.read, to if callable_ else 3)


for Base in bases():
    for Over, callable_ in overs(Base):
        name = Base.__name__ + ' under ' + Over.__name__
        everything(name, Over(), callable_)

        class Below(Over):
            pass

        everything(name + ', a subclass', Below(), callable_)

        # a def of k again, one class further down, is what runs
        class Again(Over):
            def k(self, *a, **kw): return 'Again', a, sorted(kw)

        for call in CALLS:
            check(name + ', a def again ' + call, getattr(Again(), call), ('Again',) + ARGS[call])


# An instance's own value wins over a descriptor without __set__.
for Base in bases():
    for Over, callable_ in overs(Base):
        if Over.__name__ not in ('Cached', 'NonData'):
            continue
        o = Over()
        o.__dict__['k'] = lambda *a: ('own', a)
        check(Base.__name__ + ' under ' + Over.__name__ + ', an instance value',
              lambda: (o.call0(), o.call2()), (('own', ()), ('own', (1, 2))))


# Stored on the class after its class statement: a property, then nothing
# (the base's method again), then each kind of descriptor in turn.
for Base in bases():
    name = Base.__name__ + ' stored later'

    class Later(Base):
        pass

    Later.k = property(lambda self: func)
    everything(name, Later(), True)

    class Below(Later):
        pass

    everything(name + ', a subclass', Below(), True)
    del Later.k
    for call in CALLS:
        check(name + ', deleted ' + call, getattr(Later(), call), outcome(getattr(Base(), call)))
    for value in (Getter(), Data(), property(lambda self: other)):
        Later.k = value
        everything(name + ' again, ' + type(value).__name__, Later(), True,
                   other if isinstance(value, property) else func)


# A property of the class body replaced after the class statement: by another
# property, then by a function, which a call binds to the instance.
for Base in bases():
    name = Base.__name__ + ' replaced'

    class Replaced(Base):
        @property
        def k(self): return func

    Replaced.k = property(lambda self: other)
    everything(name, Replaced(), True, other)
    Replaced.k = other
    o = Replaced()
    for call in CALLS:
        args, kw = ARGS[call]
        check(name + ' by a function ' + call, getattr(o, call), ('other', (o,) + args, kw))


# A property of the class body deleted after the class statement: the base's
# method is what every call runs and what a read finds, on the class too.
def qualname(thunk):
    return getattr(outcome(thunk), '__qualname__', None)


def on_the_class(C, Base):
    if Base.__name__ in ('Class', 'Static'):
        return C.k(1)
    return C.k(C(), 1)


for Base in bases():
    for wrapped in (False, True):
        name = Base.__name__ + (' wrapped' if wrapped else ' plain') + ' deleted'
        if wrapped:
            class Deleted(Base):
                @property
                @wraps
                def k(self): return func
        else:
            class Deleted(Base):
                @property
                def k(self): return func
        del Deleted.k
        for call in CALLS:
            check(name + ' ' + call, getattr(Deleted(), call), outcome(getattr(Base(), call)))
        check(name + ' read', lambda: qualname(lambda: Deleted().k), qualname(lambda: Base().k))
        check(name + ' read on the class', lambda: qualname(lambda: Deleted.k), qualname(lambda: Base.k))
        check(name + ' called on the class', lambda: on_the_class(Deleted, Base),
              outcome(lambda: on_the_class(Base, Base)))


# Several bases: the property of the first base, the method of the second.
class Method:
    def k(self): return 'Method'
    def call0(self): return self.k()
    def call2(self): return self.k(1, 2)


class Property:
    @property
    def k(self): return func


class PropertyFirst(Property, Method):
    pass


class MethodFirst(Method, Property):
    pass


check('property first', lambda: (PropertyFirst().call0(), PropertyFirst().call2()),
      (('func', (), []), ('func', (1, 2), [])))
check('method first', lambda: (MethodFirst().call0(), outcome(MethodFirst().call2)), ('Method', 'TypeError'))


# A class of the module, not of a function: compiled when the module is.
class Module:
    def k(self): return 'Module'
    def k2(self, x=0): return 'Module'
    def call(self): return self.k(), self.k2(), self.k2(5)


class ModuleProperty(Module):
    @property
    def k(self): return func

    @property
    def k2(self): return func


check('module classes', lambda: ModuleProperty().call(),
      (('func', (), []), ('func', (), []), ('func', (5,), [])))
check('module classes, the base alone', lambda: Module().call(), ('Module', 'Module', 'Module'))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)

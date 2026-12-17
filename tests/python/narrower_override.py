"""An override hides its base's method whatever number of arguments either takes.

Grail spells a method's argument count in its Smalltalk selector, so an override
replaced only the spellings it has itself:

    class Base:
        def m(self, a): return 'Base.m'         #  m:

    class Sub(Base):
        def m(self): return 'Sub.m'             #  m

    Sub().m(1)      # sent m:, and ran Base.m; CPython raises TypeError

An override with ``*args`` over a base of five parameters or more was passed over
by calls that fit it.  ``@staticmethod`` and ``@classmethod`` had the same fault,
and ``super().m(a, b=b)`` with a keyword ran the override again, without end.

The class statement now gives each override an entry point for every argument
count its bases answer (Behavior >> ___grailCoverInheritedSpellings___).

Every expectation was measured against CPython 3.14.
"""

import abc
import functools

RESULTS = {}


def check(name, fn, want):
    got = outcome(fn)
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)[:150]


# --- every pair of signatures ------------------------------------------------
#
# What ``Sub().m(...)`` answers must not depend on the base at all.  So each
# override is compared with the same def in a class of the same name that has no
# base.

SIGNATURES = ['', 'a', 'a, b=2', 'a, b, c, d, e, f', '*a']
CALLS = ['', '1', '1, 2', '1, 2, 3, 4, 5, 6', 'a=1']
KINDS = {'def': ('', 'self'), 'static': ('@staticmethod', ''), 'class': ('@classmethod', 'cls')}


def method(kind, signature, answer):
    decorator, first = KINDS[kind]
    lines = ['    def m(%s): return %r, sorted((k, v) for k, v in locals().items() if k not in ("self", "cls"))'
             % (', '.join(p for p in (first, signature) if p), answer)]
    if decorator:
        lines.insert(0, '    ' + decorator)
    return '\n'.join(lines) + '\n'


def every_pair(kind):
    """The calls for which an override does not answer what it would alone."""
    source = []
    for i, base in enumerate(SIGNATURES):
        source.append('class Base%d:\n%s' % (i, method(kind, base, 'base')))
    for j, own in enumerate(SIGNATURES):
        source.append('class Sub:\n%salone%d = Sub\n' % (method(kind, own, 'own'), j))
        for i in range(len(SIGNATURES)):
            source.append('class Sub(Base%d):\n%ssub%d_%d = Sub\n' % (i, method(kind, own, 'own'), i, j))
    for n, args in enumerate(CALLS):
        source.append('def call%d(o): return o.m(%s)\n' % (n, args))
    names = {}
    exec(''.join(source), names)
    wrong = []
    for j, own in enumerate(SIGNATURES):
        for n, args in enumerate(CALLS):
            call = names['call%d' % n]
            alone = names['alone%d' % j]
            want = outcome(lambda: call(alone()))
            for i, base in enumerate(SIGNATURES):
                sub = names['sub%d_%d' % (i, j)]
                if outcome(lambda: call(sub())) != want:
                    wrong.append('m(%s) over m(%s), called (%s)' % (own, base, args))
                if kind != 'def' and outcome(lambda: call(sub)) != want:
                    wrong.append('m(%s) over m(%s), called (%s) on the class' % (own, base, args))
    return wrong[:3]


for kind in KINDS:
    check('every pair, ' + kind, functools.partial(every_pair, kind), [])


# --- the plain case, by every way to call ------------------------------------

class Base:
    def m(self, a):
        return 'Base.m', a

    def many(self, a, b, c, d, e, f):
        return 'Base.many'

    @staticmethod
    def s(a, b):
        return 'Base.s'

    @classmethod
    def c(cls, a):
        return 'Base.c', cls.__name__

    def run(self, *args):
        return self.m(*args)

    def run1(self):
        return self.m(1)


class Sub(Base):
    def m(self):
        return 'Sub.m'

    def many(self, *args):
        return 'Sub.many', args

    @staticmethod
    def s():
        return 'Sub.s'

    @classmethod
    def c(cls):
        return 'Sub.c', cls.__name__


class SubSub(Sub):
    pass


ONE = 'TypeError: Sub.m() takes 1 positional argument but 2 were given'

check('a call', lambda: Sub().m(1), ONE)
check('the call that fits', lambda: Sub().m(), 'Sub.m')
check('the base itself', lambda: Base().m(1), ('Base.m', 1))
check('from an inherited method', lambda: Sub().run1(), ONE)
check('from an inherited method, unpacked', lambda: Sub().run(1), ONE)
check('through a read', lambda: (lambda f: f(1))(Sub().m), ONE)
check('through getattr', lambda: getattr(Sub(), 'm')(1), ONE)
check('through map', lambda: list(map(Sub().m, [1])), ONE)
check('through the class', lambda: Sub.m(Sub(), 1), ONE)
check('a class below', lambda: SubSub().m(1), ONE)
check('*args over six', lambda: Sub().many(1, 2, 3, 4, 5, 6), ('Sub.many', (1, 2, 3, 4, 5, 6)))
check('staticmethod', lambda: Sub().s(1, 2), 'TypeError: Sub.s() takes 0 positional arguments but 2 were given')
check('staticmethod on the class', lambda: Sub.s(1, 2),
      'TypeError: Sub.s() takes 0 positional arguments but 2 were given')
check('staticmethod by keyword', lambda: Sub.s(a=1), "TypeError: Sub.s() got an unexpected keyword argument 'a'")
check('classmethod', lambda: Sub().c(1), 'TypeError: Sub.c() takes 1 positional argument but 2 were given')
check('classmethod on the class', lambda: Sub.c(1),
      'TypeError: Sub.c() takes 1 positional argument but 2 were given')
check('classmethod by keyword', lambda: Sub.c(a=1), "TypeError: Sub.c() got an unexpected keyword argument 'a'")


# --- dunders -----------------------------------------------------------------

class Dunder:
    def __init__(self, a, b):
        self.v = a, b

    def __call__(self, a):
        return 'Dunder call'

    def __add__(self, other):
        return 'Dunder add'

    def __contains__(self, x):
        return True


class NoArguments(Dunder):
    def __init__(self):
        self.v = 'own'

    def __call__(self):
        return 'own call'

    def __add__(self):
        return 'own add'


check('__init__', lambda: NoArguments(1, 2),
      'TypeError: NoArguments.__init__() takes 1 positional argument but 3 were given')
check('__init__ that fits', lambda: NoArguments().v, 'own')
check('__call__', lambda: NoArguments()(1),
      'TypeError: NoArguments.__call__() takes 1 positional argument but 2 were given')
check('an operator', lambda: NoArguments() + 1,
      'TypeError: NoArguments.__add__() takes 1 positional argument but 2 were given')


# --- super() and Base.m(self, ...) -------------------------------------------

class Up:
    def m(self, a, b=0):
        return 'Up.m', a, b

    def fixed(self, a, b):
        return 'Up.fixed', a, b

    def six(self, a, b, c, d, e, f):
        return 'Up.six', f


class Middle(Up):
    def fixed(self):
        return 'Middle.fixed'


class Down(Middle):
    def m(self, a, b):
        return 'Down.m', super().m(a, b=b)

    def fixed(self, a, b):
        return super().fixed(a=a, b=b)

    def six(self, a, b, c, d, e, f):
        return super().six(a, b, c, d, e, f=f)

    def count(self):
        return super().fixed(1, 2)

    def named(self, a, b):
        return Up.fixed(self, a, b=b)


class Same(Up):
    def fixed(self, a, b):
        return 'Same.fixed', super().fixed(a, b=b), Up.fixed(self, b=a, a=b)


check('super() with a keyword', lambda: Down().m(1, 2), ('Down.m', ('Up.m', 1, 2)))
check('super() with a keyword, same signature', lambda: Same().fixed(1, 2),
      ('Same.fixed', ('Up.fixed', 1, 2), ('Up.fixed', 2, 1)))
check('super() to a narrower one', lambda: Down().fixed(1, 2),
      "TypeError: Middle.fixed() got an unexpected keyword argument 'a'")
check('super() to a narrower one, by position', lambda: Down().count(),
      'TypeError: Middle.fixed() takes 1 positional argument but 3 were given')
check('super() with six', lambda: Down().six(1, 2, 3, 4, 5, 6), ('Up.six', 6))
check('the base by name', lambda: Down().named(1, 2), ('Up.fixed', 1, 2))


# --- a lambda, a decorated def or a property between -------------------------

def wrapped(f):
    @functools.wraps(f)
    def w(*args, **kwargs):
        return 'wrapped', f(*args, **kwargs)
    return w


class Three:
    def m(self, a, b, c):
        return 'Three.m'


class Lambda(Three):
    m = lambda self, a, b: 'Lambda.m'


class DefOverLambda(Lambda):
    def m(self):
        return 'DefOverLambda.m'


class StaticOverLambda(Lambda):
    @staticmethod
    def m(a, b):
        return 'StaticOverLambda.m'


class DecoratedOverLambda(Lambda):
    @wrapped
    def m(self):
        return 'DecoratedOverLambda.m'


class DecoratedOverSix(Up):
    @wrapped
    def six(self):
        return 'DecoratedOverSix.six'


check('a lambda', lambda: (Lambda().m(1, 2), outcome(lambda: Lambda().m(1, 2, 3))),
      ('Lambda.m', 'TypeError: Lambda.<lambda>() takes 3 positional arguments but 4 were given'))
check('a def over a lambda over a def', lambda: DefOverLambda().m(1, 2, 3),
      'TypeError: DefOverLambda.m() takes 1 positional argument but 4 were given')
check('a staticmethod over a lambda over a def', lambda: StaticOverLambda().m(1, 2), 'StaticOverLambda.m')
check('a decorated def over a lambda over a def', lambda: DecoratedOverLambda().m(1, 2, 3),
      'TypeError: DecoratedOverLambda.m() takes 1 positional argument but 4 were given')
check('a decorated def over six', lambda: (DecoratedOverSix().six(),
                                           outcome(lambda: DecoratedOverSix().six(1, 2, 3))),
      (('wrapped', 'DecoratedOverSix.six'),
       'TypeError: DecoratedOverSix.six() takes 1 positional argument but 4 were given'))


# --- aliases, a second base, metaclasses, type() -----------------------------

class Alias(Base):
    def own(self):
        return 'Alias.own'
    m = own


class Other:
    pass


class SecondBase(Other, Sub):
    pass


class OverSecondBase(Other, Base):
    def m(self):
        return 'OverSecondBase.m'


class Meta(type):
    def make(cls, a, b):
        return 'Meta.make'


class NarrowMeta(Meta):
    def make(cls):
        return 'NarrowMeta.make', cls.__name__


class Made(metaclass=NarrowMeta):
    pass


def loose(self):
    return 'loose'


Typed = type('Typed', (Base,), {'m': loose})

check('an alias', lambda: (Alias().m(), outcome(lambda: Alias().m(1))),
      ('Alias.own', 'TypeError: Alias.own() takes 1 positional argument but 2 were given'))
check('from a second base', lambda: (SecondBase().m(), outcome(lambda: SecondBase().m(1))), ('Sub.m', ONE))
check('over a second base', lambda: (OverSecondBase().m(), outcome(lambda: OverSecondBase().m(1))),
      ('OverSecondBase.m', 'TypeError: OverSecondBase.m() takes 1 positional argument but 2 were given'))
check('on a metaclass', lambda: (Made.make(), outcome(lambda: Made.make(1, 2))),
      (('NarrowMeta.make', 'Made'), 'TypeError: NarrowMeta.make() takes 1 positional argument but 3 were given'))
check('a class from type()', lambda: (Typed().m(), outcome(lambda: Typed().m(1))),
      ('loose', 'TypeError: loose() takes 1 positional argument but 2 were given'))


# --- generators, coroutines, an abstract method, exceptions, slots -----------

class Kinds(abc.ABC):
    __slots__ = ('x',)

    def g(self, a):
        yield 'Kinds.g'

    async def co(self, a):
        return 'Kinds.co'

    @abc.abstractmethod
    def ab(self, a, b):
        ...


class NarrowKinds(Kinds):
    __slots__ = ('y',)

    def g(self):
        yield 'NarrowKinds.g'

    async def co(self):
        return 'NarrowKinds.co'

    def ab(self):
        self.y = 1
        return 'NarrowKinds.ab', self.y


def finished(coroutine):
    try:
        coroutine.send(None)
    except StopIteration as e:
        return e.value


check('a generator', lambda: (list(NarrowKinds().g()), outcome(lambda: NarrowKinds().g(1))),
      (['NarrowKinds.g'], 'TypeError: NarrowKinds.g() takes 1 positional argument but 2 were given'))
check('a coroutine', lambda: (finished(NarrowKinds().co()), outcome(lambda: NarrowKinds().co(1))),
      ('NarrowKinds.co', 'TypeError: NarrowKinds.co() takes 1 positional argument but 2 were given'))
check('an abstract method', lambda: (NarrowKinds().ab(), outcome(lambda: NarrowKinds().ab(1, 2))),
      (('NarrowKinds.ab', 1), 'TypeError: NarrowKinds.ab() takes 1 positional argument but 3 were given'))


# --- deleting the override ---------------------------------------------------

def deleted():
    class A:
        def m(self, a):
            return 'A.m'

        def n(self):
            return 'A.n'

    class B(A):
        def m(self):
            return 'B.m'

        def n(self, a=1, *b):
            return 'B.n'

    b = B()
    seen = [b.m(), b.n(1)]
    del B.m, B.n
    return seen + [b.m(1), b.n(), outcome(b.m), outcome(lambda: b.n(1)), 'm' in vars(B)]


check('a deleted override', deleted,
      ['B.m', 'B.n', 'A.m', 'A.n',
       "TypeError: deleted.<locals>.A.m() missing 1 required positional argument: 'a'",
       'TypeError: deleted.<locals>.A.n() takes 1 positional argument but 2 were given', False])


def deleted_from_a_dict():
    class D(dict):
        def pop(self, key, default=None):
            return 'D.pop'

    d = D(a=1, b=2)
    seen = [d.pop('a')]
    del D.pop
    return seen + [d.pop('a'), d.pop('a', 5)]


check('a deleted override of a built-in', deleted_from_a_dict, ['D.pop', 1, 5])


# --- what must not change ----------------------------------------------------

class Property:
    @property
    def p(self):
        return self.v

    @p.setter
    def p(self, value):
        self.v = value


class GetterOnly(Property):
    @Property.p.getter
    def p(self):
        return 'own', self.v


class Callable(Base):
    @property
    def m(self):
        return lambda *args: ('property', args)


def stored():
    o = GetterOnly()
    o.p = 3
    return o.p


check('a property with its own getter', stored, ('own', 3))
check('a property over a method', lambda: Callable().m(1), ('property', (1,)))
check('the class lists its own names only',
      lambda: (sorted(k for k in vars(Sub) if not k.startswith('__')), sorted(k for k in dir(Sub()) if k[0] != '_')),
      (['c', 'm', 'many', 's'], ['c', 'm', 'many', 'run', 'run1', 's']))
check('attributes of the method', lambda: (Sub.m.__qualname__, Sub.m.__code__.co_argcount, Sub().m.__func__ is Sub.m),
      ('Sub.m', 1, True))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)

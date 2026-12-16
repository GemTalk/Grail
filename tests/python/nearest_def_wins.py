"""Of two methods of one name, the nearest class's is the one that runs, whatever
decorator either has.

Grail compiles ``@staticmethod`` and ``@classmethod`` onto the metaclass and a
plain ``def`` onto the class, so a name a base defines one way and a subclass the
other has a method on each side.  Reading the name from an instance asked the
metaclass first:

    class Base:
        @staticmethod
        def m(): return 'Base.m'

    class Sub(Base):
        def m(self): return 'Sub.m'

    f = Sub().m
    f()                 # ran Base.m

``Sub().m()`` did too, since a call with no arguments is compiled as a read and
then a call.  In a subclass of a built-in type the opposite override (a
``@staticmethod`` over a plain ``def``) had the same fault.

Every expectation was measured against CPython 3.14.
"""

import functools
import operator

RESULTS = {}


def check(name, fn, want):
    try:
        got = fn()
    except Exception as e:
        got = type(e).__name__ + ': ' + str(e)[:150]
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def call(f, *args, **kwargs):
    return f(*args, **kwargs)


def kind(f):
    """Error type of f(), for a call that must fail."""
    try:
        return ('no error', f())
    except Exception as e:
        return type(e).__name__


# --- one base, every decorator, overridden with each of the others -----------

class Base:
    @staticmethod
    def s(*a):
        return ('Base.s', len(a))

    @staticmethod
    def s1(x=None):
        return ('Base.s1', x)

    @classmethod
    def c(cls, *a):
        return ('Base.c', cls.__name__, len(a))

    @classmethod
    def c1(cls, x=None):
        return ('Base.c1', cls.__name__, x)

    def i(self, *a):
        return ('Base.i', type(self).__name__, len(a))

    def i1(self, x=None):
        return ('Base.i1', type(self).__name__, x)

    @property
    def p(self):
        return 'Base.p'

    @staticmethod
    def sp():
        return 'Base.sp'

    @classmethod
    def cp(cls):
        return 'Base.cp'

    def own(self):
        return self.s(), self.s1(1), self.c(), self.c1(1), self.i(), self.i1(1)

    def own_read(self):
        s, s1, c, c1, i, i1 = self.s, self.s1, self.c, self.c1, self.i, self.i1
        return s(), s1(1), c(), c1(1), i(), i1(1)


class Sub(Base):
    def s(self):
        return ('Sub.s', type(self).__name__)

    def s1(self, x=None):
        return ('Sub.s1', type(self).__name__, x)

    def c(self):
        return ('Sub.c', type(self).__name__)

    def c1(self, x=None):
        return ('Sub.c1', type(self).__name__, x)

    @staticmethod
    def i(*a):
        return ('Sub.i', len(a))

    @classmethod
    def i1(cls, x=None):
        return ('Sub.i1', cls.__name__, x)

    @staticmethod
    def p():
        return 'Sub.p'

    @property
    def sp(self):
        return 'Sub.sp'

    @property
    def cp(self):
        return 'Sub.cp'


class Leaf(Sub):
    pass


class Back(Sub):
    """The first decorators again, over Sub's."""

    @staticmethod
    def s(*a):
        return ('Back.s', len(a))

    @classmethod
    def c(cls, *a):
        return ('Back.c', cls.__name__, len(a))

    def i(self):
        return ('Back.i', type(self).__name__)


NAMES = ('s', 's1', 'c', 'c1', 'i', 'i1')


def answers(K):
    """What each of NAMES answers when called with no arguments."""
    n = K.__name__
    if K is Back:
        return [('Back.s', 0), ('Sub.s1', n, None), ('Back.c', n, 0),
                ('Sub.c1', n, None), ('Back.i', n), ('Sub.i1', n, None)]
    return [('Sub.s', n), ('Sub.s1', n, None), ('Sub.c', n), ('Sub.c1', n, None),
            ('Sub.i', 0), ('Sub.i1', n, None)]


def literal_reads(o):
    s = o.s
    s1 = o.s1
    c = o.c
    c1 = o.c1
    i = o.i
    i1 = o.i1
    return [s(), s1(), c(), c1(), i(), i1()]


for K in (Sub, Leaf, Back):
    o = K()
    name = K.__name__
    check(name + ' read', lambda: literal_reads(o), answers(K))
    check(name + ' getattr', lambda: [getattr(o, n)() for n in NAMES], answers(K))
    check(name + ' call', lambda: [o.s(), o.s1(), o.c(), o.c1(), o.i(), o.i1()], answers(K))
    check(name + ' methodcaller',
          lambda: [operator.methodcaller(n)(o) for n in NAMES], answers(K))
    check(name + ' bound to the instance',
          lambda: [getattr(getattr(o, n), '__self__', None) is o for n in NAMES if n not in ('i', 's')],
          [True, K is not Back, True, False])
    check(name + ' kind',
          lambda: [type(getattr(o, n)).__name__ for n in NAMES],
          ['function' if K is Back else 'method', 'method', 'method', 'method',
           'method' if K is Back else 'function', 'method'])
    check(name + ' p', lambda: (o.p(), call(o.p)), ('Sub.p', 'Sub.p'))
    check(name + ' properties', lambda: (o.sp, o.cp), ('Sub.sp', 'Sub.cp'))
    check(name + ' self.m() in the base', o.own,
          (answers(K)[0], ('Sub.s1', name, 1), answers(K)[2], ('Sub.c1', name, 1),
           answers(K)[4], ('Sub.i1', name, 1)))
    check(name + ' f = self.m in the base', o.own_read,
          (answers(K)[0], ('Sub.s1', name, 1), answers(K)[2], ('Sub.c1', name, 1),
           answers(K)[4], ('Sub.i1', name, 1)))

check('the base is as it was', lambda: literal_reads(Base()),
      [('Base.s', 0), ('Base.s1', None), ('Base.c', 'Base', 0), ('Base.c1', 'Base', None),
       ('Base.i', 'Base', 0), ('Base.i1', 'Base', None)])


# --- every signature, every pair of decorators, plain and built-in bases ------

SIGNATURES = {               # parameters -> the calls to make
    '': [((), {})],
    'a': [((1,), {}), ((), {'a': 1})],
    'a, b': [((1, 2), {}), ((1,), {'b': 2})],
    'a=5': [((), {}), ((1,), {}), ((), {'a': 1})],
    '*a': [((), {}), ((1,), {}), ((1, 2, 3), {})],
    '*, k=3': [((), {}), ((), {'k': 1})],
    '**kw': [((), {}), ((), {'z': 1})],
}
DECORATORS = {'plain': '', 'static': '@staticmethod', 'class': '@classmethod'}
FIRST = {'plain': 'self', 'static': '', 'class': 'cls'}
ROOTS = ('object', 'list', 'dict', 'Exception')


def method_source(klass, dec, params):
    first = FIRST[dec]
    head = first + ', ' + params if first and params else first or params
    values = ', '.join(p.split('=')[0].strip('* ') for p in params.split(',') if p.strip() != '*')
    who = {'plain': 'type(self).__name__', 'static': "''", 'class': 'cls.__name__'}[dec]
    lines = ['    def m(%s):' % head,
             '        return (%r, %s, [%s])' % (klass + '.' + dec, who, values)]
    if DECORATORS[dec]:
        lines.insert(0, '    ' + DECORATORS[dec])
    return lines


def grid(root):
    """Two classes and an empty third for every pair of decorators and signature."""
    lines, cases = [], []
    for params, calls in SIGNATURES.items():
        for low in DECORATORS:
            for high in DECORATORS:
                if low == high:
                    continue
                n = len(cases)
                lines.append('class A%d(%s):' % (n, root))
                lines += method_source('A', low, params)
                lines.append('    def own(self, *a, **k): return self.m(*a, **k)')
                lines.append('    def own_read(self, *a, **k):')
                lines.append('        f = self.m')
                lines.append('        return f(*a, **k)')
                lines.append('class B%d(A%d):' % (n, n))
                lines += method_source('B', high, params)
                lines.append('class C%d(B%d): pass' % (n, n))
                cases.append((params, low, high, calls))
    scope = {}
    exec('\n'.join(lines), scope)
    wrong = []
    for n, (params, low, high, calls) in enumerate(cases):
        base = scope['A%d' % n]
        for K in (scope['B%d' % n], scope['C%d' % n]):
            o = K()
            who = '' if high == 'static' else K.__name__
            for args, kwargs in calls:
                value = (list(args) + list(kwargs.values())) or (
                    [5] if params == 'a=5' else [3] if 'k=3' in params else [])
                if params == '*a':
                    value = [args]
                elif params == '**kw':
                    value = [kwargs]
                want = ('B.' + high, who, value)
                read = o.m
                ways = {
                    'read': lambda: read(*args, **kwargs),
                    'getattr': lambda: getattr(o, 'm')(*args, **kwargs),
                    'call': lambda: o.m(*args, **kwargs),
                    'own': lambda: o.own(*args, **kwargs),
                    'own_read': lambda: o.own_read(*args, **kwargs),
                    'class': lambda: (K.m(o, *args, **kwargs) if high == 'plain'
                                      else K.m(*args, **kwargs)),
                }
                for way, fn in ways.items():
                    try:
                        got = fn()
                    except Exception as e:
                        got = type(e).__name__ + ': ' + str(e)
                    if got != want:
                        wrong.append((way, K.__name__, params, low, high, got))
        if base().own(*calls[0][0], **calls[0][1])[0] != 'A.' + low:
            wrong.append(('base', params, low, high))
    return wrong


for root in ROOTS:
    check('every signature over ' + root, lambda: grid(root), [])


# --- literal calls with arguments --------------------------------------------

class Two:
    @staticmethod
    def st(a, b):
        return ('Two.st', a, b)

    @classmethod
    def cl(cls, a, b):
        return ('Two.cl', a, b)

    def pl(self, a, b):
        return ('Two.pl', a, b)

    def run(self):
        return self.st(1, 2), self.cl(1, 2), self.pl(1, 2)


class TwoSub(Two):
    def st(self, a, b):
        return ('TwoSub.st', a, b)

    def cl(self, a, b):
        return ('TwoSub.cl', a, b)

    @staticmethod
    def pl(a, b):
        return ('TwoSub.pl', a, b)


TWO = (('TwoSub.st', 1, 2), ('TwoSub.cl', 1, 2), ('TwoSub.pl', 1, 2))
two = TwoSub()
check('two arguments', lambda: (two.st(1, 2), two.cl(1, 2), two.pl(1, 2)), TWO)
check('two arguments, from the base', two.run, TWO)
check('two arguments, by keyword',
      lambda: (two.st(1, b=2), two.cl(1, b=2), two.pl(1, b=2)), TWO)
check('two arguments, through the class',
      lambda: (TwoSub.st(two, 1, 2), TwoSub.cl(two, 1, 2), TwoSub.pl(1, 2)), TWO)


# --- an override that takes a different number of arguments ------------------
# The nearest method is the one called, so a call it cannot take is an error,
# never the base's method.

class Takes:
    @staticmethod
    def st(*a):
        return 'Takes.st'

    @classmethod
    def cl(cls, a):
        return 'Takes.cl'

    def pl(self, a):
        return 'Takes.pl'


class TakesNone(Takes):
    def st(self):
        return 'TakesNone.st'

    def cl(self):
        return 'TakesNone.cl'

    @staticmethod
    def pl():
        return 'TakesNone.pl'


none = TakesNone()
check('no arguments now', lambda: (none.st(), none.cl(), none.pl()),
      ('TakesNone.st', 'TakesNone.cl', 'TakesNone.pl'))
check('no arguments now, read first', lambda: (call(none.st), call(none.cl), call(none.pl)),
      ('TakesNone.st', 'TakesNone.cl', 'TakesNone.pl'))
check('one too many', lambda: [kind(lambda: none.st(1)), kind(lambda: none.cl(1)),
                               kind(lambda: none.pl(1))], ['TypeError'] * 3)
check('one too many, read first',
      lambda: [kind(lambda: call(none.st, 1)), kind(lambda: call(none.cl, 1)),
               kind(lambda: call(none.pl, 1))], ['TypeError'] * 3)


# --- several bases ------------------------------------------------------------

class Left:
    def m(self):
        return 'Left.m'

    @staticmethod
    def n():
        return 'Left.n'


class Right:
    @staticmethod
    def m():
        return 'Right.m'

    def n(self):
        return 'Right.n'


class LeftRight(Left, Right):
    pass


class RightLeft(Right, Left):
    pass


class Root:
    @staticmethod
    def m():
        return 'Root.m'

    def n(self):
        return 'Root.n'


class Arm(Root):
    pass


class OtherArm(Root):
    def m(self):
        return 'OtherArm.m'

    @classmethod
    def n(cls):
        return 'OtherArm.n'


class Diamond(Arm, OtherArm):
    pass


def through(o):
    m, n = o.m, o.n
    return m(), n(), o.m(), o.n(), getattr(o, 'm')(), getattr(o, 'n')()


check('the first base wins', lambda: through(LeftRight()), ('Left.m', 'Left.n') * 3)
check('the first base wins, swapped', lambda: through(RightLeft()), ('Right.m', 'Right.n') * 3)
check('a diamond', lambda: through(Diamond()), ('OtherArm.m', 'OtherArm.n') * 3)
check('a diamond, through the class',
      lambda: (Diamond.m(Diamond()), Diamond.n()), ('OtherArm.m', 'OtherArm.n'))



class Plain:
    pass


class Shared:
    @classmethod
    def cm(cls):
        return 'Shared.cm', cls.__name__

    @staticmethod
    def sm():
        return 'Shared.sm'


class SharedSecond(Plain, Shared):
    pass


class DictShared(dict, Shared):
    pass


class DictStored(dict, Shared):
    pass


DictStored.cm = 'a value'

for K in (SharedSecond, DictShared):
    check('from the second base of ' + K.__name__,
          lambda: (K().cm(), K().sm(), call(K().cm), call(K().sm), K.cm(), K.sm()),
          (('Shared.cm', K.__name__), 'Shared.sm') * 3)
check('a value stored over a classmethod of a dict subclass', lambda: DictStored().cm, 'a value')


def noting(f):
    @functools.wraps(f)
    def wrapper(*a, **k):
        return 'noted', f(*a, **k)
    return wrapper


def decorated(root):
    class K(root):
        @classmethod
        @noting
        def c(cls, x):
            return cls.__name__, x

        @staticmethod
        @noting
        def s(x):
            return x

        def own(self):
            return self.c(1), self.s(1)

    k = K()
    return (k.c(1), k.s(1)), (call(k.c, 1), call(k.s, 1)), k.own(), (K.c(1), K.s(1))


for root in (list, dict, Exception):
    check('decorated, in a subclass of ' + root.__name__, lambda: decorated(root),
          ((('noted', ('K', 1)), ('noted', 1)),) * 4)


# --- two defs of the name in one body: the last one -------------------------

class StaticThenPlain:
    @staticmethod
    def m(*a):
        return 'static'

    def m(self):
        return 'plain'


class PlainThenStatic:
    def m(self):
        return 'plain'

    @staticmethod
    def m(*a):
        return 'static'


class ClassThenPlain:
    @classmethod
    def m(cls):
        return 'class'

    def m(self, x=1):
        return 'plain'


class PlainThenClass:
    def m(self, x=1):
        return 'plain'

    @classmethod
    def m(cls):
        return 'class'


class ClassThenStatic:
    @classmethod
    def m(cls, a):
        return 'class'

    @staticmethod
    def m():
        return 'static'


class FewerThenMore:
    def m(self):
        return 'fewer'

    def m(self, a):
        return 'more'


class MoreThenFewer:
    def m(self, a):
        return 'more'

    def m(self):
        return 'fewer'


def last(K):
    o = K()
    return call(o.m), o.m()


check('static then plain', lambda: last(StaticThenPlain), ('plain', 'plain'))
check('plain then static', lambda: last(PlainThenStatic), ('static', 'static'))
check('class then plain', lambda: last(ClassThenPlain), ('plain', 'plain'))
check('plain then class', lambda: last(PlainThenClass), ('class', 'class'))
check('class then static', lambda: last(ClassThenStatic), ('static', 'static'))
check('fewer then more', lambda: (FewerThenMore().m(1), kind(lambda: FewerThenMore().m())),
      ('more', 'TypeError'))
check('more then fewer', lambda: last(MoreThenFewer), ('fewer', 'fewer'))


calls = []


def noted(value):
    calls.append(value)
    return value


class DefaultsRun:
    """A replaced def's defaults are still evaluated."""

    def m(self, a=noted('first')):
        return a

    def m(self, a=noted('second')):
        return a


check('a replaced def evaluates its defaults',
      lambda: (DefaultsRun().m(), calls), ('second', ['first', 'second']))


# --- stores and deletes -------------------------------------------------------

def stores():
    class A:
        @staticmethod
        def m(x=None):
            return 'A.m'

    class B(A):
        def m(self):
            return 'B.m'

    b = B()
    seen = [call(b.m)]
    B.m = lambda self: 'stored'
    seen += [call(b.m), b.m()]
    del B.m
    seen += [call(b.m), b.m()]
    A.m = staticmethod(lambda: 'A stored')
    seen += [call(b.m), b.m()]
    return seen


check('stores and deletes', stores,
      ['B.m', 'stored', 'stored', 'A.m', 'A.m', 'A stored', 'A stored'])


def stored_on_the_instance():
    class A:
        @staticmethod
        def own():
            return 'A.own'

    class B(A):
        def own(self):
            return 'B.own'

    b = B()
    seen = [call(b.own)]
    b.own = lambda: 'instance'
    seen += [call(b.own), b.own(), call(B().own)]
    del b.own
    return seen + [call(b.own), b.own()]


check('stored on the instance', stored_on_the_instance,
      ['B.own', 'instance', 'instance', 'B.own', 'B.own', 'B.own'])


def stored_over():
    class A:
        def m(self):
            return 'A.m'

    class B(A):
        @classmethod
        def m(cls):
            return 'B.m'

    class C(B):
        pass

    c = C()
    seen = [call(c.m)]
    C.m = lambda self: 'C stored'
    seen += [call(c.m), c.m()]
    del C.m
    seen += [call(c.m), c.m()]
    return seen


check('stored over a classmethod', stored_over, ['B.m', 'C stored', 'C stored', 'B.m', 'B.m'])


# --- super(), functools and attributes of the method --------------------------

class Up:
    @staticmethod
    def m():
        return 'Up.m'

    def n(self):
        return 'Up.n'


class Down(Up):
    def m(self):
        """Down's"""
        f = super().m
        return 'Down.m', f(), super().m()

    @classmethod
    def n(cls):
        return 'Down.n'


check('super()', lambda: (call(Down().m), Down().m()), (('Down.m', 'Up.m', 'Up.m'),) * 2)
check('attributes of the method',
      lambda: (Down().m.__qualname__, Down().m.__doc__, Down().n.__qualname__),
      ('Down.m', "Down's", 'Down.n'))
check('partial and map',
      lambda: (functools.partial(Down().m)()[0], list(map(lambda f: f(), [Down().n]))),
      ('Down.m', ['Down.n']))
check('one method object equals another', lambda: (lambda d: d.m == d.m)(Down()), True)


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)

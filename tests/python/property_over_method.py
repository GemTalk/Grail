"""A property over a base's METHOD is what the base's own calls call.

    class A:
        def k(self): ...
        def run(self): return self.k()

    class B(A):
        @property
        def k(self): return f

    B().run()        # calls f

In A, where k is a method, ``self.k()`` was compiled to a plain send of the
method's selector, and B's getter answers to that selector: the call answered f
UNCALLED.  With arguments it ran the getter's own argument check (``B.k() takes
1 positional argument but 2 were given'') or A's method.  The same went for a
classmethod in A, and for ``k = property(get)`` or a property under another
decorator in B, which ran A's method every time.  A staticmethod in A was right.

Every expectation is what calling the property's value directly answers, and
the whole file was run under CPython 3.14.
"""

import functools
import traceback

RESULTS = {}


def outcome(thunk):
    try:
        return thunk()
    except Exception as e:
        return type(e).__name__


def check(name, thunk, want):
    got = outcome(thunk)
    RESULTS[name] = True if got == want else 'got: ' + repr(got) + ', want: ' + repr(want)


def func(*args, **kw):
    return ('func', tuple(a if isinstance(a, (int, str)) else type(a).__name__ for a in args),
            sorted(kw.items()))


def wrap(f):
    @functools.wraps(f)
    def wrapper(*args, **kw):
        return f(*args, **kw)
    return wrapper


class Descriptor:
    def __get__(self, obj, owner=None):
        return func


# What the base class defines under the name.  Its calls of the name are
# compiled in it, which is where the bug was.
BASES = {
    'def k(self)': 'def k(self): return "A"',
    'def k(self, x)': 'def k(self, x): return "A"',
    'def k(self, x, y)': 'def k(self, x, y): return "A"',
    'def k(self, x=1)': 'def k(self, x=1): return "A"',
    'def k(self, *a)': 'def k(self, *a): return "A"',
    'def k(self, *a, **kw)': 'def k(self, *a, **kw): return "A"',
    'def k(self, x, *, y=2)': 'def k(self, x, *, y=2): return "A"',
    '@classmethod def k(cls)': '@classmethod\n    def k(cls): return "A"',
    '@classmethod def k(cls, *a)': '@classmethod\n    def k(cls, *a): return "A"',
    '@staticmethod def k(*a)': '@staticmethod\n    def k(*a): return "A"',
}

BASE_TYPES = {'object': '', 'Exception': '(Exception)', 'list': '(list)'}

# What the subclass puts over it, and the value its instances read.
OVERRIDES = {
    '@property': ('@property\n    def k(self): return func', func),
    '@property with a setter': (
        '@property\n    def k(self): return func\n'
        '    @k.setter\n    def k(self, v): self.stored = v', func),
    'k = property(get)': ('k = property(lambda self: func)', func),
    '@property over another decorator': ('@property\n    @wrap\n    def k(self): return func', func),
    '@property answering 5': ('@property\n    def k(self): return 5', 5),
    '@cached_property': ('@functools.cached_property\n    def k(self): return func', func),
    'k = Descriptor()': ('k = Descriptor()', func),
}

CALLS = ['()', '(1)', '(1, 2)', '(1, y=3)', '(*(1, 2))', '(**{"y": 4})', '(1, 2, 3, 4, 5, 6)']

# Not this bug: a VALUE the class holds over a CLASSMETHOD.  Over one of no
# arguments it is read as a call of it, so ``B.k'' answers ``func()'' (the same
# for ``k = func''); over ``k(cls, *a)'' the base's call misses B, and what
# recovers the miss runs the classmethod instead of reading the attribute.
ELSEWHERE = {(base, over)
             for base in ('@classmethod def k(cls)', '@classmethod def k(cls, *a)')
             for over in ('k = property(get)', '@property over another decorator', 'k = Descriptor()')}

TEMPLATE = '''
class A{base}:
    {k}
{calls}
    def read(self):
        return self.k

class B(A):
    {override}
'''

CALL_METHODS = ''.join('    def c%d(self):\n        return self.k%s\n' % (i, call)
                       for i, call in enumerate(CALLS))


def expected(value, call):
    return outcome(lambda: eval('value' + call, {'value': value}))


for base_name, base_src in BASES.items():
    for type_name, type_src in BASE_TYPES.items():
        for over_name, (over_src, value) in OVERRIDES.items():
            if (base_name, over_name) in ELSEWHERE:
                continue
            scope = {'func': func, 'wrap': wrap, 'functools': functools, 'Descriptor': Descriptor}
            exec(TEMPLATE.format(base=type_src, k=base_src, calls=CALL_METHODS, override=over_src), scope)
            B = scope['B']
            where = '%s, base %s, %s: ' % (base_name, type_name, over_name)
            for i, call in enumerate(CALLS):
                check(where + 'self.k' + call, lambda: getattr(B(), 'c%d' % i)(), expected(value, call))
            check(where + 'self.k', lambda: B().read() is value or B().read() == value, True)
            check(where + 'obj.k(1) from outside', lambda: B().k(1), expected(value, '(1)'))


# The shape a program has: module-level classes.
class Base:
    def k(self):
        return 'Base.k'

    def call(self):
        return self.k()

    def call1(self, x):
        return self.k(x)

    def read(self):
        return self.k

    @classmethod
    def class_call(cls):
        return cls.k()


class Over(Base):
    @property
    def k(self):
        return func

    def own(self):
        return self.k is func, self.k(), self.k(2)


class Stored(Base):
    @property
    def k(self):
        return func

    @k.setter
    def k(self, v):
        self.stored = v

    @k.deleter
    def k(self):
        self.deleted = True


class Sub(Over):
    def sub(self):
        return self.k is func, self.k(), self.k(3)


class Back(Over):
    def k(self):
        return ('Back.k', super().k())


class Raising(Base):
    @property
    def k(self):
        raise ValueError('from the getter')


class ClassBase:
    @classmethod
    def k(cls):
        return 'ClassBase.k'

    def call(self):
        return self.k()


class OverClassmethod(ClassBase):
    @property
    def k(self):
        return func


check('self.k() in the base', lambda: Over().call(), func())
check('self.k(7) in the base', lambda: Over().call1(7), func(7))
check('self.k read in the base', lambda: Over().read() is func, True)
check('a classmethod in the base', lambda: OverClassmethod().call(), func())
check("cls.k() in the base's classmethod", lambda: Over.class_call(), 'TypeError')
check('obj.k read', lambda: Over().k is func, True)
check('getattr(obj, "k")', lambda: getattr(Over(), 'k') is func, True)
check('obj.k()', lambda: Over().k(), func())
check('hasattr', lambda: hasattr(Over(), 'k'), True)
check('the class reads a property', lambda: type(Over.k) is property, True)
check('vars() holds the same property', lambda: vars(Over)['k'] is Over.k, True)
check('fget is named k', lambda: Over.k.fget.__name__, 'k')
check('fget reads', lambda: Over.k.fget(Over()) is func, True)
check('__get__ reads', lambda: Over.k.__get__(Over()) is func, True)
check('dir() lists no private selector', lambda: [n for n in dir(Over) if n.endswith('_k')], [])
check('vars() lists only k', lambda: [n for n in vars(Over) if 'k' in n and not n.startswith('__')], ['k'])
check('a read-only property refuses a store', lambda: setattr(Over(), 'k', 1), 'AttributeError')


def stored():
    o = Stored()
    o.k = 9
    del o.k
    return o.stored, o.deleted, o.call()


check('the setter and deleter still run', stored, (9, True, func()))
check('a subclass inherits it', lambda: Sub().call(), func())
check("the class's own reads and calls", lambda: Over().own(), (True, func(), func(2)))
check("a subclass's reads and calls", lambda: Sub().sub(), (True, func(), func(3)))
check('a subclass that defines k again', lambda: Back().call(), ('Back.k', func()))
check("a getter's error comes from k",
      lambda: outcome(lambda: Raising().call()), 'ValueError')


def frames():
    try:
        Raising().call()
    except ValueError as e:
        return [f.name for f in traceback.extract_tb(e.__traceback__)][-2:]


check("the getter's frame is named k", frames, ['call', 'k'])

Typed = type('Typed', (Base,), {'k': property(lambda self: func)})
check('a class type() builds', lambda: Typed().call1(5), func(5))


# Not over a method: a property over a base's PROPERTY, whose selectors every
# read and store goes through.
class PropertyBase:
    @property
    def k(self):
        return 'PropertyBase.k'

    @k.setter
    def k(self, v):
        self.base_stored = v

    def read(self):
        return self.k

    def store(self, v):
        self.k = v


class PropertyOver(PropertyBase):
    def _get(self):
        return 'PropertyOver.k'

    def _set(self, v):
        self.over_stored = v

    k = property(_get, _set)


def over_property():
    o = PropertyOver()
    o.store(3)
    return o.read(), o.k, o.over_stored, hasattr(o, 'base_stored')


check('a property over a property', over_property, ('PropertyOver.k', 'PropertyOver.k', 3, False))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)

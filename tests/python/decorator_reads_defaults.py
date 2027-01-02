"""A decorator in a class body reads the defaults of the def it is given.

SQLAlchemy's decorators build a wrapper with the same signature from them.
"""

import functools
import inspect

seen = {}


def spy(key):
    def decorate(f):
        seen[key] = [f.__defaults__, f.__kwdefaults__, str(inspect.signature(f))]
        return f

    return decorate


def with_same_defaults(f):
    """What sqlalchemy.util.decorator does, in short."""
    spec = inspect.getfullargspec(f)
    required = len(spec.args) - len(spec.defaults or ())
    names = ', '.join(spec.args)
    params = ', '.join(n + '=None' * (i >= required) for i, n in enumerate(spec.args))
    env = {'f': f}
    exec('def wrapper(%s, *, kw=None): return f(%s, kw=kw)' % (params, names), env)
    wrapper = env['wrapper']
    wrapper.__defaults__ = f.__defaults__
    wrapper.__kwdefaults__ = f.__kwdefaults__
    return functools.update_wrapper(wrapper, f)


SHARED = []
ORDER = []


def noted(value):
    ORDER.append(value)
    return value


class C:
    limit = 10

    @spy('method')
    def method(self, a=None, b: int = 2, *, c='x', **k):
        pass

    @spy('class name')
    def class_name(self, a=limit, *, b=limit + 1):
        pass

    limit = 20

    @spy('shared object')
    def shared(self, a=SHARED):
        a.append(1)
        return a

    @spy('no defaults')
    def none(self, a, *, b):
        pass

    @staticmethod
    @spy('static')
    def static(a=5):
        return a

    @classmethod
    @spy('class')
    def klass(cls, a=6, *, z=1):
        return a, z

    @property
    @spy('property')
    def prop(self, a=7):
        return a

    @prop.setter
    @spy('setter')
    def prop(self, value, b=8):
        pass

    @functools.cached_property
    @spy('cached property')
    def cached(self, a=9):
        return a

    @spy('coroutine')
    async def coroutine(self, a=1):
        pass

    @spy('generator')
    def generator(self, a=1):
        yield a

    @spy('outer')
    @with_same_defaults
    @spy('inner')
    def wrapped(self, a=1, b=2, *, kw=3):
        return a, b, kw

    @spy('order')
    def order(self, a=noted('first')):
        noted('called')

    noted('after the def')

    if limit:

        @spy('in an if')
        def in_an_if(self, a=11):
            pass

    @with_same_defaults
    def __init__(self, v=(4, 5), *, kw='w'):
        self.v = v, kw


def local(default):
    class Local:
        @spy('local %s' % default)
        def method(self, a=default, *, b=default + 1):
            pass

    return Local


local(1)
local(2)


def told(name):
    """A decorator whose expression and whose call are both noted."""
    noted('eval ' + name)

    def apply(f):
        noted('apply %s %r' % (name, getattr(f, '__defaults__', '-')))
        return f

    return apply


ORDER_OF = {}


def since(name):
    ORDER_OF[name] = ORDER[since.start :]
    del ORDER[since.start :]


since.start = len(ORDER)


class Order:
    @told('a')
    @told('b')
    def two(self, x=noted('x'), *, y=noted('y')):
        pass

    since('two decorators')

    @staticmethod
    @told('s')
    def static(x=noted('static x')):
        pass

    since('staticmethod')

    @classmethod
    @told('c')
    def klass(cls, x=noted('class x')):
        pass

    since('classmethod')

    @told('o')
    @classmethod
    def outside(cls, x=noted('outside x')):
        pass

    since('over a classmethod')

    @property
    @told('g')
    def prop(self, x=noted('prop x')):
        return x

    since('property')

    @prop.setter
    @told('set')
    def prop(self, value, y=noted('setter y')):
        pass

    since('setter')

    value = 1

    @told(str(value))
    def reads(self, x=noted(value)):
        return x

    value = 2
    since('reads a class name')


class Sub(C):
    def __init__(self, **k):
        super().__init__(**k)


r = dict(seen)
r['wrapped call'] = [C().wrapped(), C().wrapped(7), C().wrapped(b=8, kw=9)]
r['wrapped __init__'] = [C().v, C(1).v, Sub().v, Sub(kw=2).v]
r['shared is the same object'] = [C().shared(), C().shared() is SHARED]
r['evaluated once, in order'] = ORDER
r['static and class calls'] = [C.static(), C.klass(), C().prop, C().cached]
r['after the class'] = [C.method.__defaults__, C.method.__kwdefaults__, C.in_an_if.__defaults__]
r['order'] = ORDER_OF
r['the defaults are kept'] = [Order().reads(), Order().prop, Order.two.__kwdefaults__]

# CPython 3.14.
EXPECTED = {
    'method': [(None, 2), {'c': 'x'}, "(self, a=None, b: int = 2, *, c='x', **k)"],
    'class name': [(10,), {'b': 11}, '(self, a=10, *, b=11)'],
    'shared object': [([1, 1],), None, '(self, a=[])'],
    'no defaults': [None, None, '(self, a, *, b)'],
    'static': [(5,), None, '(a=5)'],
    'class': [(6,), {'z': 1}, '(cls, a=6, *, z=1)'],
    'property': [(7,), None, '(self, a=7)'],
    'setter': [(8,), None, '(self, value, b=8)'],
    'cached property': [(9,), None, '(self, a=9)'],
    'coroutine': [(1,), None, '(self, a=1)'],
    'generator': [(1,), None, '(self, a=1)'],
    'inner': [(1, 2), {'kw': 3}, '(self, a=1, b=2, *, kw=3)'],
    'outer': [(1, 2), {'kw': 3}, '(self, a=1, b=2, *, kw=3)'],
    'order': {
        'two decorators': ['eval a', 'eval b', 'x', 'y', "apply b ('x',)", "apply a ('x',)"],
        'staticmethod': ['eval s', 'static x', "apply s ('static x',)"],
        'classmethod': ['eval c', 'class x', "apply c ('class x',)"],
        'over a classmethod': ['eval o', 'outside x', "apply o '-'"],
        'property': ['eval g', 'prop x', "apply g ('prop x',)"],
        'setter': ['eval set', 'setter y', "apply set ('setter y',)"],
        'reads a class name': ['eval 1', 1, 'apply 1 (1,)'],
    },
    'in an if': [(11,), None, '(self, a=11)'],
    'local 1': [(1,), {'b': 2}, '(self, a=1, *, b=2)'],
    'local 2': [(2,), {'b': 3}, '(self, a=2, *, b=3)'],
    'wrapped call': [(1, 2, 3), (7, 2, 3), (1, 8, 9)],
    'wrapped __init__': [((4, 5), 'w'), (1, 'w'), ((4, 5), 'w'), ((4, 5), 2)],
    'shared is the same object': [[1, 1], True],
    'evaluated once, in order': ['first', 'after the def'],
    'static and class calls': [5, (6, 1), 7, 9],
    'after the class': [(None, 2), {'c': 'x'}, (11,)],
    'the defaults are kept': [1, 'prop x', {'y': 'y'}],
}


def mismatches():
    """The names of the checks whose result is not CPython's."""
    return sorted(
        k for k in set(r) | set(EXPECTED) if k not in r or k not in EXPECTED or r[k] != EXPECTED[k]
    )


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k, 'missing')
        print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('FAIL %s is not in EXPECTED' % extra)

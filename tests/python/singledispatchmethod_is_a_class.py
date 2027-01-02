"""functools.singledispatchmethod is a class: isinstance, subclasses, its errors."""

import functools
from functools import singledispatchmethod


def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return type(e).__name__


class C:
    @functools.singledispatchmethod
    def m(self, x):
        return 'object', x

    @m.register
    def _(self, x: int):
        return 'int', x

    @singledispatchmethod
    @classmethod
    def k(cls, x):
        return cls.__name__, x

    @k.register(str)
    @classmethod
    def _(cls, x):
        return 'str', x


class Sub(singledispatchmethod):
    pass


class Logged(singledispatchmethod):
    def __init__(self, func, label):
        super().__init__(func)
        self.label = label

    def __get__(self, obj, cls=None):
        bound = super().__get__(obj, cls)
        return lambda *a: (self.label, bound(*a))


class D:
    @Sub
    def m(self, x):
        return 'object', x

    @m.register
    def _(self, x: int):
        return 'int', x

    def n(self, x):
        return 'n', x

    n = Logged(n, 'logged')

    @n.register(float)
    def _(self, x):
        return 'float', x


def plain(self, x):
    return 'plain', x


d = C.__dict__['m']

r = {}
r['is a class'] = [isinstance(singledispatchmethod, type), type(singledispatchmethod) is type]
r['names'] = [
    singledispatchmethod.__name__,
    singledispatchmethod.__qualname__,
    singledispatchmethod.__module__,
    repr(singledispatchmethod),
]
r['one object'] = [
    singledispatchmethod is functools.singledispatchmethod,
    getattr(functools, 'singledispatchmethod') is singledispatchmethod,
    functools.__dict__['singledispatchmethod'] is singledispatchmethod,
    'singledispatchmethod' in functools.__all__,
]
r['isinstance'] = [isinstance(d, singledispatchmethod), type(d) is singledispatchmethod]
r['not an instance'] = isinstance(plain, singledispatchmethod)
r['calls'] = [C().m('a'), C().m(1), C.k(1), C.k('a'), C().k(2)]
r['func'] = [callable(d.func), d.func.__name__, d.dispatcher.dispatch(int) is not d.func]
r['called with a function'] = type(singledispatchmethod(plain)) is singledispatchmethod
r['called with a keyword'] = singledispatchmethod(func=plain).func is plain
r['bad calls'] = [
    t(singledispatchmethod),
    t(singledispatchmethod, plain, 1),
    t(singledispatchmethod, 3),
    t(singledispatchmethod, function=plain),
    t(d, 1),
]
r['subclass'] = [
    issubclass(Sub, singledispatchmethod),
    type(D.__dict__['m']) is Sub,
    D().m('a'),
    D().m(1),
]
r['subclass with its own __init__'] = [D().n('a'), D().n(1.5), D.__dict__['n'].label]
r['mro'] = [c.__name__ for c in Sub.__mro__]

# CPython 3.14.
EXPECTED = {
    'is a class': [True, True],
    'names': [
        'singledispatchmethod',
        'singledispatchmethod',
        'functools',
        "<class 'functools.singledispatchmethod'>",
    ],
    'one object': [True, True, True, True],
    'isinstance': [True, True],
    'not an instance': False,
    'calls': [('object', 'a'), ('int', 1), ('C', 1), ('str', 'a'), ('C', 2)],
    'func': [True, 'm', True],
    'called with a function': True,
    'called with a keyword': True,
    'bad calls': ['TypeError', 'TypeError', 'TypeError', 'TypeError', 'TypeError'],
    'subclass': [True, True, ('object', 'a'), ('int', 1)],
    'subclass with its own __init__': [
        ('logged', ('n', 'a')),
        ('logged', ('float', 1.5)),
        'logged',
    ],
    'mro': ['Sub', 'singledispatchmethod', 'object'],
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

"""A class statement asks its metaclass for none of the names it binds (#2708).

A property on a metaclass outranks the class's own attribute of that name when
the class is asked for it.  Building the class asks nothing, so the property
does not run.  Grail read names back to fill the namespace: pydantic's
ModelMetaclass has a deprecated ``__fields__'' property and BaseModel one of its
own, so importing pydantic warned.

EXPECTED is CPython 3.14's.
"""

import abc

r = {}
reads = []
NAMES = ('method', 'plain', 'prop', 'wrapped', 'cached', 'klass', 'static', 'Nested')


def reading(name):
    def get(cls):
        reads.append(name)
        return 'meta ' + name

    return property(get)


def deco(f):
    def wrapper(*args):
        return f(*args)

    return wrapper


class Reads:
    """A metaclass property for every name the bodies bind."""


for _name in NAMES:
    setattr(Reads, _name, reading(_name))


class Plain(Reads, type):
    pass


class WithNew(Reads, type):
    def __new__(mcs, name, bases, ns, **kwargs):
        record(name, ns)
        return super().__new__(mcs, name, bases, ns, **kwargs)


class Abstract(Reads, abc.ABCMeta):
    def __new__(mcs, name, bases, ns, **kwargs):
        record(name, ns)
        return super().__new__(mcs, name, bases, ns, **kwargs)


class Prepares(Reads, type):
    @classmethod
    def __prepare__(mcs, name, bases, **kwargs):
        return {'seeded': 1}


class Adds(Reads, type):
    def __new__(mcs, name, bases, ns, **kwargs):
        return super().__new__(mcs, name, bases, {**ns, 'added': 2}, **kwargs)


def record(name, ns):
    r['%s: the namespace' % name] = [
        (k, type(ns[k]).__name__) for k in ns if k in NAMES or k == 'seeded'
    ]


def make(meta, base=object):
    class Made(base, metaclass=meta):
        plain = 1

        def method(self):
            return 'method'

        @property
        def prop(self):
            return 'prop'

        @property
        @deco
        def wrapped(self):
            return 'wrapped'

        @deco
        def cached(self):
            return 'cached'

        @classmethod
        def klass(cls):
            return 'klass'

        @staticmethod
        def static():
            return 'static'

        class Nested:
            pass

    return Made


for meta in Plain, WithNew, Abstract, Prepares, Adds:
    for base in object, None:
        if base is None:
            base = make(meta)
            label = '%s, a subclass' % meta.__name__
        else:
            label = meta.__name__
        reads.clear()
        C = make(meta, base)
        r['%s: reads' % label] = list(reads)
        c = C()
        r['%s: an instance' % label] = (
            c.plain,
            c.method(),
            c.prop,
            c.wrapped,
            c.cached(),
            c.klass(),
            c.static(),
            c.Nested.__name__,
        )
        r['%s: __dict__' % label] = [(k, type(C.__dict__[k]).__name__) for k in NAMES]
        r['%s: added' % label] = getattr(C, 'added', None), getattr(C, 'seeded', None)
        r['%s: the class' % label] = C.method, C.wrapped


class NoMeta:
    def method(self):
        pass

    @staticmethod
    def static():
        pass

    @classmethod
    def klass(cls):
        pass

    alias = static
    sibling = klass


d = NoMeta.__dict__
r['the functions'] = (
    d['method'] is NoMeta.method,
    d['static'].__func__ is NoMeta.static,
    d['klass'].__func__ is NoMeta.klass.__func__,
    d['alias'] is d['static'],
    d['sibling'] is d['klass'],
    NoMeta.static.__qualname__,
)


EXPECTED = {
    'Plain: reads': [],
    'Plain: an instance': (1, 'method', 'prop', 'wrapped', 'cached', 'klass', 'static', 'Nested'),
    'Plain: __dict__': [
        ('method', 'function'),
        ('plain', 'int'),
        ('prop', 'property'),
        ('wrapped', 'property'),
        ('cached', 'function'),
        ('klass', 'classmethod'),
        ('static', 'staticmethod'),
        ('Nested', 'type'),
    ],
    'Plain: added': (None, None),
    'Plain: the class': ('meta method', 'meta wrapped'),
    'Plain, a subclass: reads': [],
    'Plain, a subclass: an instance': (
        1,
        'method',
        'prop',
        'wrapped',
        'cached',
        'klass',
        'static',
        'Nested',
    ),
    'Plain, a subclass: __dict__': [
        ('method', 'function'),
        ('plain', 'int'),
        ('prop', 'property'),
        ('wrapped', 'property'),
        ('cached', 'function'),
        ('klass', 'classmethod'),
        ('static', 'staticmethod'),
        ('Nested', 'type'),
    ],
    'Plain, a subclass: added': (None, None),
    'Plain, a subclass: the class': ('meta method', 'meta wrapped'),
    'Made: the namespace': [
        ('plain', 'int'),
        ('method', 'function'),
        ('prop', 'property'),
        ('wrapped', 'property'),
        ('cached', 'function'),
        ('klass', 'classmethod'),
        ('static', 'staticmethod'),
        ('Nested', 'type'),
    ],
    'WithNew: reads': [],
    'WithNew: an instance': (1, 'method', 'prop', 'wrapped', 'cached', 'klass', 'static', 'Nested'),
    'WithNew: __dict__': [
        ('method', 'function'),
        ('plain', 'int'),
        ('prop', 'property'),
        ('wrapped', 'property'),
        ('cached', 'function'),
        ('klass', 'classmethod'),
        ('static', 'staticmethod'),
        ('Nested', 'type'),
    ],
    'WithNew: added': (None, None),
    'WithNew: the class': ('meta method', 'meta wrapped'),
    'WithNew, a subclass: reads': [],
    'WithNew, a subclass: an instance': (
        1,
        'method',
        'prop',
        'wrapped',
        'cached',
        'klass',
        'static',
        'Nested',
    ),
    'WithNew, a subclass: __dict__': [
        ('method', 'function'),
        ('plain', 'int'),
        ('prop', 'property'),
        ('wrapped', 'property'),
        ('cached', 'function'),
        ('klass', 'classmethod'),
        ('static', 'staticmethod'),
        ('Nested', 'type'),
    ],
    'WithNew, a subclass: added': (None, None),
    'WithNew, a subclass: the class': ('meta method', 'meta wrapped'),
    'Abstract: reads': [],
    'Abstract: an instance': (
        1,
        'method',
        'prop',
        'wrapped',
        'cached',
        'klass',
        'static',
        'Nested',
    ),
    'Abstract: __dict__': [
        ('method', 'function'),
        ('plain', 'int'),
        ('prop', 'property'),
        ('wrapped', 'property'),
        ('cached', 'function'),
        ('klass', 'classmethod'),
        ('static', 'staticmethod'),
        ('Nested', 'type'),
    ],
    'Abstract: added': (None, None),
    'Abstract: the class': ('meta method', 'meta wrapped'),
    'Abstract, a subclass: reads': [],
    'Abstract, a subclass: an instance': (
        1,
        'method',
        'prop',
        'wrapped',
        'cached',
        'klass',
        'static',
        'Nested',
    ),
    'Abstract, a subclass: __dict__': [
        ('method', 'function'),
        ('plain', 'int'),
        ('prop', 'property'),
        ('wrapped', 'property'),
        ('cached', 'function'),
        ('klass', 'classmethod'),
        ('static', 'staticmethod'),
        ('Nested', 'type'),
    ],
    'Abstract, a subclass: added': (None, None),
    'Abstract, a subclass: the class': ('meta method', 'meta wrapped'),
    'Prepares: reads': [],
    'Prepares: an instance': (
        1,
        'method',
        'prop',
        'wrapped',
        'cached',
        'klass',
        'static',
        'Nested',
    ),
    'Prepares: __dict__': [
        ('method', 'function'),
        ('plain', 'int'),
        ('prop', 'property'),
        ('wrapped', 'property'),
        ('cached', 'function'),
        ('klass', 'classmethod'),
        ('static', 'staticmethod'),
        ('Nested', 'type'),
    ],
    'Prepares: added': (None, 1),
    'Prepares: the class': ('meta method', 'meta wrapped'),
    'Prepares, a subclass: reads': [],
    'Prepares, a subclass: an instance': (
        1,
        'method',
        'prop',
        'wrapped',
        'cached',
        'klass',
        'static',
        'Nested',
    ),
    'Prepares, a subclass: __dict__': [
        ('method', 'function'),
        ('plain', 'int'),
        ('prop', 'property'),
        ('wrapped', 'property'),
        ('cached', 'function'),
        ('klass', 'classmethod'),
        ('static', 'staticmethod'),
        ('Nested', 'type'),
    ],
    'Prepares, a subclass: added': (None, 1),
    'Prepares, a subclass: the class': ('meta method', 'meta wrapped'),
    'Adds: reads': [],
    'Adds: an instance': (1, 'method', 'prop', 'wrapped', 'cached', 'klass', 'static', 'Nested'),
    'Adds: __dict__': [
        ('method', 'function'),
        ('plain', 'int'),
        ('prop', 'property'),
        ('wrapped', 'property'),
        ('cached', 'function'),
        ('klass', 'classmethod'),
        ('static', 'staticmethod'),
        ('Nested', 'type'),
    ],
    'Adds: added': (2, None),
    'Adds: the class': ('meta method', 'meta wrapped'),
    'Adds, a subclass: reads': [],
    'Adds, a subclass: an instance': (
        1,
        'method',
        'prop',
        'wrapped',
        'cached',
        'klass',
        'static',
        'Nested',
    ),
    'Adds, a subclass: __dict__': [
        ('method', 'function'),
        ('plain', 'int'),
        ('prop', 'property'),
        ('wrapped', 'property'),
        ('cached', 'function'),
        ('klass', 'classmethod'),
        ('static', 'staticmethod'),
        ('Nested', 'type'),
    ],
    'Adds, a subclass: added': (2, None),
    'Adds, a subclass: the class': ('meta method', 'meta wrapped'),
    'the functions': (True, True, True, True, True, 'NoMeta.static'),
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

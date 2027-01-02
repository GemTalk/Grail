"""getattr, hasattr and delattr with a name of more than 1,000 characters.

Nothing has such an attribute, unless a __getattr__ makes one.  Grail cannot
store one either, which is where it differs from CPython; that is not checked
here.
"""

import sys
import types


def t(f, *a):
    try:
        return f(*a)
    except Exception as e:
        return type(e).__name__


class Plain:
    here = 1


class Slots:
    __slots__ = ('a',)


class Hook:
    def __getattr__(self, name):
        if name.startswith('no'):
            raise AttributeError(name)
        return 'made', len(name)


class Everything:
    def __setattr__(self, name, value):
        SEEN.append(('set', len(name), value))

    def __delattr__(self, name):
        SEEN.append(('del', len(name)))


SEEN = []
LONG = 'n' * 3000
LONGER = 'n' * 9000
WIDE = 'é' * 3000
EDGE = 'e' * 1000
OBJECTS = {
    'instance': Plain(),
    'slots': Slots(),
    'class': Plain,
    'int': 3,
    'str': 'abc',
    'list': [],
    'function': t,
    'module': sys,
    'new module': types.ModuleType('m'),
    'exception': ValueError('x'),
}

r = {}
# Twice: the second call is answered from what the first one learned.
for name, o in OBJECTS.items():
    r['hasattr of ' + name] = [t(hasattr, o, n) for n in (LONG, WIDE, 'nosuch', LONGER, 'nosuch')]
    r['getattr of ' + name] = [t(getattr, o, LONG, 'default'), t(getattr, o, LONG)]
    r['delattr of ' + name] = t(delattr, o, LONG)
r['a __getattr__'] = [
    t(hasattr, Hook(), LONG),
    t(getattr, Hook(), LONG),
    t(getattr, Hook(), 'no' + LONG),
    t(getattr, Hook(), 'no' + LONG, 'default'),
]
r['object.__getattribute__'] = t(object.__getattribute__, Hook(), LONG)
e = Everything()
setattr(e, LONG, 1)
delattr(e, LONG)
r['a __setattr__ and a __delattr__'] = SEEN
p = Plain()
setattr(p, 'x', 1)
setattr(p, EDGE, 2)
r['1,000 characters'] = [getattr(p, EDGE), hasattr(p, EDGE), sorted(vars(p)) == [EDGE, 'x']]
delattr(p, EDGE)
r['and deleted'] = hasattr(p, EDGE)
r['the error names it'] = None
try:
    getattr(p, LONG)
except AttributeError as error:
    r['the error names it'] = [error.name == LONG, error.obj is p, LONG in str(error)]

# CPython 3.14.
EXPECTED = {
    'hasattr of instance': [False, False, False, False, False],
    'getattr of instance': ['default', 'AttributeError'],
    'delattr of instance': 'AttributeError',
    'hasattr of slots': [False, False, False, False, False],
    'getattr of slots': ['default', 'AttributeError'],
    'delattr of slots': 'AttributeError',
    'hasattr of class': [False, False, False, False, False],
    'getattr of class': ['default', 'AttributeError'],
    'delattr of class': 'AttributeError',
    'hasattr of int': [False, False, False, False, False],
    'getattr of int': ['default', 'AttributeError'],
    'delattr of int': 'AttributeError',
    'hasattr of str': [False, False, False, False, False],
    'getattr of str': ['default', 'AttributeError'],
    'delattr of str': 'AttributeError',
    'hasattr of list': [False, False, False, False, False],
    'getattr of list': ['default', 'AttributeError'],
    'delattr of list': 'AttributeError',
    'hasattr of function': [False, False, False, False, False],
    'getattr of function': ['default', 'AttributeError'],
    'delattr of function': 'AttributeError',
    'hasattr of module': [False, False, False, False, False],
    'getattr of module': ['default', 'AttributeError'],
    'delattr of module': 'AttributeError',
    'hasattr of new module': [False, False, False, False, False],
    'getattr of new module': ['default', 'AttributeError'],
    'delattr of new module': 'AttributeError',
    'hasattr of exception': [False, False, False, False, False],
    'getattr of exception': ['default', 'AttributeError'],
    'delattr of exception': 'AttributeError',
    'a __getattr__': [True, ('made', 3000), 'AttributeError', 'default'],
    'object.__getattribute__': 'AttributeError',
    'a __setattr__ and a __delattr__': [('set', 3000, 1), ('del', 3000)],
    '1,000 characters': [2, True, True],
    'and deleted': False,
    'the error names it': [True, True, True],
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

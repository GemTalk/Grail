"""vars(), __dict__ and dir() of an instance of a Python subclass of a built-in
type, and the refusals of an instance of the type itself.

EXPECTED is CPython 3.14's: run this file under it to check.
"""
r = {}


def says(call, *args, **kw):
    try:
        return call(*args, **kw)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def subclass(base, **ns):
    return type('S', (base,), ns)


def stated(base):
    class S(base):
        pass
    return S


def one(self=None):
    """The getter's doc."""
    return 1


CASES = [
    ('int', int, (3,)), ('float', float, (1.5,)), ('str', str, ('a',)),
    ('bytes', bytes, (b'a',)), ('bytearray', bytearray, (b'a',)),
    ('set', set, ()), ('frozenset', frozenset, ()), ('list', list, ()),
    ('tuple', tuple, ()), ('dict', dict, ()), ('complex', complex, ()),
    ('Exception', Exception, ()), ('property', property, ()),
    ('property with a getter', property, (one,)),
]

for label, base, args in CASES:
    made = subclass(base)(*args)
    r[label + ': empty'] = says(lambda: dict(made.__dict__))
    made.extra = 7
    r[label + ': __dict__'] = says(lambda: dict(made.__dict__))
    r[label + ': vars'] = says(lambda: dict(vars(made)))
    r[label + ': dir'] = 'extra' in dir(made)
    r[label + ': hasattr'] = hasattr(made, '__dict__')

    def write():
        vars(made)['z'] = 1
        made.__dict__['y'] = 2
        return made.z, made.y

    r[label + ': a write through it'] = says(write)

    def delete():
        del made.__dict__['extra']
        return hasattr(made, 'extra')

    r[label + ': a delete through it'] = says(delete)
    made = stated(base)(*args)
    made.extra = 7
    r[label + ': in a class statement'] = says(lambda: (dict(made.__dict__), dict(vars(made)), 'extra' in dir(made)))
    if label != 'Exception':
        plain = base(*args)
        r[label + ': vars of a plain one'] = says(vars, plain)
        r[label + ': __dict__ of a plain one'] = says(lambda: plain.__dict__)
        r[label + ': hasattr of a plain one'] = hasattr(plain, '__dict__')
    no_dict = subclass(base, __slots__=())
    if label != 'Exception' and not label.startswith('property'):
        r[label + ': vars with __slots__'] = says(vars, no_dict(*args))


# A property subclass: what is an entry of its __dict__ and what is not.
class P(property):
    pass


class Holder:
    p = P(one)


held = Holder.__dict__['p']
r['a named property: __name__'] = held.__name__
r['a named property: __dict__'] = dict(held.__dict__)
held.__name__ = 'other'
r['a renamed property: __name__'] = held.__name__
r['a renamed property: __dict__'] = dict(held.__dict__)
held.__doc__ = 'assigned'
r['an assigned __doc__'] = dict(held.__dict__)
held.__dict__['__doc__'] = 'stored'
r['a __doc__ stored in the dict'] = held.__doc__
held.extra = 1
r['it still works'] = Holder().p
r['a copy made by setter()'] = dict(held.setter(lambda s, v: None).__dict__)


class WithInit(property):
    def __init__(self, f, tag):
        super().__init__(f)
        self.tag = tag


r['a subclass with __init__'] = vars(WithInit(one, 'T'))


class Mine(int):
    @property
    def __dict__(self):
        return {'mine': 1}


r['a __dict__ property'] = vars(Mine(3))


EXPECTED = {
    'int: empty':
        {},
    'int: __dict__':
        {'extra': 7},
    'int: vars':
        {'extra': 7},
    'int: dir':
        True,
    'int: hasattr':
        True,
    'int: a write through it':
        (1, 2),
    'int: a delete through it':
        False,
    'int: in a class statement':
        ({'extra': 7}, {'extra': 7}, True),
    'int: vars of a plain one':
        'TypeError: vars() argument must have __dict__ attribute',
    'int: __dict__ of a plain one':
        "AttributeError: 'int' object has no attribute '__dict__'",
    'int: hasattr of a plain one':
        False,
    'int: vars with __slots__':
        'TypeError: vars() argument must have __dict__ attribute',
    'float: empty':
        {},
    'float: __dict__':
        {'extra': 7},
    'float: vars':
        {'extra': 7},
    'float: dir':
        True,
    'float: hasattr':
        True,
    'float: a write through it':
        (1, 2),
    'float: a delete through it':
        False,
    'float: in a class statement':
        ({'extra': 7}, {'extra': 7}, True),
    'float: vars of a plain one':
        'TypeError: vars() argument must have __dict__ attribute',
    'float: __dict__ of a plain one':
        "AttributeError: 'float' object has no attribute '__dict__'",
    'float: hasattr of a plain one':
        False,
    'float: vars with __slots__':
        'TypeError: vars() argument must have __dict__ attribute',
    'str: empty':
        {},
    'str: __dict__':
        {'extra': 7},
    'str: vars':
        {'extra': 7},
    'str: dir':
        True,
    'str: hasattr':
        True,
    'str: a write through it':
        (1, 2),
    'str: a delete through it':
        False,
    'str: in a class statement':
        ({'extra': 7}, {'extra': 7}, True),
    'str: vars of a plain one':
        'TypeError: vars() argument must have __dict__ attribute',
    'str: __dict__ of a plain one':
        "AttributeError: 'str' object has no attribute '__dict__'",
    'str: hasattr of a plain one':
        False,
    'str: vars with __slots__':
        'TypeError: vars() argument must have __dict__ attribute',
    'bytes: empty':
        {},
    'bytes: __dict__':
        {'extra': 7},
    'bytes: vars':
        {'extra': 7},
    'bytes: dir':
        True,
    'bytes: hasattr':
        True,
    'bytes: a write through it':
        (1, 2),
    'bytes: a delete through it':
        False,
    'bytes: in a class statement':
        ({'extra': 7}, {'extra': 7}, True),
    'bytes: vars of a plain one':
        'TypeError: vars() argument must have __dict__ attribute',
    'bytes: __dict__ of a plain one':
        "AttributeError: 'bytes' object has no attribute '__dict__'",
    'bytes: hasattr of a plain one':
        False,
    'bytes: vars with __slots__':
        'TypeError: vars() argument must have __dict__ attribute',
    'bytearray: empty':
        {},
    'bytearray: __dict__':
        {'extra': 7},
    'bytearray: vars':
        {'extra': 7},
    'bytearray: dir':
        True,
    'bytearray: hasattr':
        True,
    'bytearray: a write through it':
        (1, 2),
    'bytearray: a delete through it':
        False,
    'bytearray: in a class statement':
        ({'extra': 7}, {'extra': 7}, True),
    'bytearray: vars of a plain one':
        'TypeError: vars() argument must have __dict__ attribute',
    'bytearray: __dict__ of a plain one':
        "AttributeError: 'bytearray' object has no attribute '__dict__'",
    'bytearray: hasattr of a plain one':
        False,
    'bytearray: vars with __slots__':
        'TypeError: vars() argument must have __dict__ attribute',
    'set: empty':
        {},
    'set: __dict__':
        {'extra': 7},
    'set: vars':
        {'extra': 7},
    'set: dir':
        True,
    'set: hasattr':
        True,
    'set: a write through it':
        (1, 2),
    'set: a delete through it':
        False,
    'set: in a class statement':
        ({'extra': 7}, {'extra': 7}, True),
    'set: vars of a plain one':
        'TypeError: vars() argument must have __dict__ attribute',
    'set: __dict__ of a plain one':
        "AttributeError: 'set' object has no attribute '__dict__'",
    'set: hasattr of a plain one':
        False,
    'set: vars with __slots__':
        'TypeError: vars() argument must have __dict__ attribute',
    'frozenset: empty':
        {},
    'frozenset: __dict__':
        {'extra': 7},
    'frozenset: vars':
        {'extra': 7},
    'frozenset: dir':
        True,
    'frozenset: hasattr':
        True,
    'frozenset: a write through it':
        (1, 2),
    'frozenset: a delete through it':
        False,
    'frozenset: in a class statement':
        ({'extra': 7}, {'extra': 7}, True),
    'frozenset: vars of a plain one':
        'TypeError: vars() argument must have __dict__ attribute',
    'frozenset: __dict__ of a plain one':
        "AttributeError: 'frozenset' object has no attribute '__dict__'",
    'frozenset: hasattr of a plain one':
        False,
    'frozenset: vars with __slots__':
        'TypeError: vars() argument must have __dict__ attribute',
    'list: empty':
        {},
    'list: __dict__':
        {'extra': 7},
    'list: vars':
        {'extra': 7},
    'list: dir':
        True,
    'list: hasattr':
        True,
    'list: a write through it':
        (1, 2),
    'list: a delete through it':
        False,
    'list: in a class statement':
        ({'extra': 7}, {'extra': 7}, True),
    'list: vars of a plain one':
        'TypeError: vars() argument must have __dict__ attribute',
    'list: __dict__ of a plain one':
        "AttributeError: 'list' object has no attribute '__dict__'",
    'list: hasattr of a plain one':
        False,
    'list: vars with __slots__':
        'TypeError: vars() argument must have __dict__ attribute',
    'tuple: empty':
        {},
    'tuple: __dict__':
        {'extra': 7},
    'tuple: vars':
        {'extra': 7},
    'tuple: dir':
        True,
    'tuple: hasattr':
        True,
    'tuple: a write through it':
        (1, 2),
    'tuple: a delete through it':
        False,
    'tuple: in a class statement':
        ({'extra': 7}, {'extra': 7}, True),
    'tuple: vars of a plain one':
        'TypeError: vars() argument must have __dict__ attribute',
    'tuple: __dict__ of a plain one':
        "AttributeError: 'tuple' object has no attribute '__dict__'",
    'tuple: hasattr of a plain one':
        False,
    'tuple: vars with __slots__':
        'TypeError: vars() argument must have __dict__ attribute',
    'dict: empty':
        {},
    'dict: __dict__':
        {'extra': 7},
    'dict: vars':
        {'extra': 7},
    'dict: dir':
        True,
    'dict: hasattr':
        True,
    'dict: a write through it':
        (1, 2),
    'dict: a delete through it':
        False,
    'dict: in a class statement':
        ({'extra': 7}, {'extra': 7}, True),
    'dict: vars of a plain one':
        'TypeError: vars() argument must have __dict__ attribute',
    'dict: __dict__ of a plain one':
        "AttributeError: 'dict' object has no attribute '__dict__'",
    'dict: hasattr of a plain one':
        False,
    'dict: vars with __slots__':
        'TypeError: vars() argument must have __dict__ attribute',
    'complex: empty':
        {},
    'complex: __dict__':
        {'extra': 7},
    'complex: vars':
        {'extra': 7},
    'complex: dir':
        True,
    'complex: hasattr':
        True,
    'complex: a write through it':
        (1, 2),
    'complex: a delete through it':
        False,
    'complex: in a class statement':
        ({'extra': 7}, {'extra': 7}, True),
    'complex: vars of a plain one':
        'TypeError: vars() argument must have __dict__ attribute',
    'complex: __dict__ of a plain one':
        "AttributeError: 'complex' object has no attribute '__dict__'",
    'complex: hasattr of a plain one':
        False,
    'complex: vars with __slots__':
        'TypeError: vars() argument must have __dict__ attribute',
    'Exception: empty':
        {},
    'Exception: __dict__':
        {'extra': 7},
    'Exception: vars':
        {'extra': 7},
    'Exception: dir':
        True,
    'Exception: hasattr':
        True,
    'Exception: a write through it':
        (1, 2),
    'Exception: a delete through it':
        False,
    'Exception: in a class statement':
        ({'extra': 7}, {'extra': 7}, True),
    'property: empty':
        {'__doc__': None},
    'property: __dict__':
        {'__doc__': None, 'extra': 7},
    'property: vars':
        {'__doc__': None, 'extra': 7},
    'property: dir':
        True,
    'property: hasattr':
        True,
    'property: a write through it':
        (1, 2),
    'property: a delete through it':
        False,
    'property: in a class statement':
        ({'__doc__': None, 'extra': 7}, {'__doc__': None, 'extra': 7}, True),
    'property: vars of a plain one':
        'TypeError: vars() argument must have __dict__ attribute',
    'property: __dict__ of a plain one':
        "AttributeError: 'property' object has no attribute '__dict__'",
    'property: hasattr of a plain one':
        False,
    'property with a getter: empty':
        {'__doc__': "The getter's doc."},
    'property with a getter: __dict__':
        {'__doc__': "The getter's doc.", 'extra': 7},
    'property with a getter: vars':
        {'__doc__': "The getter's doc.", 'extra': 7},
    'property with a getter: dir':
        True,
    'property with a getter: hasattr':
        True,
    'property with a getter: a write through it':
        (1, 2),
    'property with a getter: a delete through it':
        False,
    'property with a getter: in a class statement':
        ({'__doc__': "The getter's doc.", 'extra': 7}, {'__doc__': "The getter's doc.", 'extra': 7}, True),
    'property with a getter: vars of a plain one':
        'TypeError: vars() argument must have __dict__ attribute',
    'property with a getter: __dict__ of a plain one':
        "AttributeError: 'property' object has no attribute '__dict__'",
    'property with a getter: hasattr of a plain one':
        False,
    'a named property: __name__':
        'p',
    'a named property: __dict__':
        {'__doc__': "The getter's doc."},
    'a renamed property: __name__':
        'other',
    'a renamed property: __dict__':
        {'__doc__': "The getter's doc."},
    'an assigned __doc__':
        {'__doc__': 'assigned'},
    'a __doc__ stored in the dict':
        'stored',
    'it still works':
        1,
    'a copy made by setter()':
        {'__doc__': "The getter's doc."},
    'a subclass with __init__':
        {'__doc__': "The getter's doc.", 'tag': 'T'},
    'a __dict__ property':
        {'mine': 1},
}


def mismatches():
    return [(k, r.get(k, 'missing'), EXPECTED.get(k, 'unexpected'))
            for k in {**EXPECTED, **r} if k not in r or k not in EXPECTED or r[k] != EXPECTED[k]]


if __name__ == '__main__':
    bad = {k: (got, want) for k, got, want in mismatches()}
    for name in EXPECTED:
        if name in bad:
            print('FAIL', name, 'got %r, want %r' % bad[name])
        else:
            print('OK  ', name)

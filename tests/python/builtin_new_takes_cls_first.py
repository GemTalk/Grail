"""``X.__new__(cls, *args)'' of a built-in type X, read off the type or reached through
super() (#3845, #3672, #3323, #2793).

The arguments after cls went wrong in three ways.  weakref.ref, enumerate and super
took cls itself as the first of them.  list, set, dict and bytearray filled the object
from them, which is __init__'s work.  property answered a property and not a cls, and
StringIO and BytesIO refused more than a few.  Also a plain subclass of struct.Struct
never got its format, and Struct took a format that is no string.  EXPECTED is CPython
3.14's answers.  Run this file to compare.
"""

import collections
import copy
import io
import itertools
import pickle
import struct
import weakref

r = {}


def show(label, f):
    try: v = f()
    except Exception as e: v = '%s: %s' % (type(e).__name__, e)
    r[label] = v


class R: pass


class E: pass


class N:
    def __new__(cls, *a, **k): return super().__new__(cls, *a, **k)


def own_new(b):
    class S(b):
        def __new__(cls, *a, **k): return super().__new__(cls, *a, **k)
    return S


def own_both(b):
    class S(b):
        def __new__(cls, *a, **k): return super().__new__(cls, *a, **k)
        def __init__(self, *a, **k): self.seen = len(a) + len(k)
    return S


def plain(b):
    class S(b): pass
    return S


def after_new(b):
    class S(N, b): pass
    return S


def after_mixin(b):
    class S(E, b): pass
    return S


MAKERS = own_new, own_both, plain, after_new, after_mixin


def val(x):
    return type(x).__name__, len(x) if hasattr(x, '__len__') else complex(x)


for b, v in ((list, 'ab'), (set, 'a'), (dict, [(1, 2)]), (bytearray, b'ab'), (frozenset, 'a'),
             (tuple, 'ab'), (bytes, b'ab'), (str, 'ab'), (int, 3), (float, 1.5), (complex, 1j),
             (collections.OrderedDict, [(1, 2)]), (collections.Counter, 'a')):
    n = b.__name__
    S = plain(b)
    show(n + ', read off the type', lambda: (val(b.__new__(b, v)), val(b.__new__(S, v)), val(S.__new__(S, v))))
    for mk in MAKERS: show('%s, %s' % (n, mk.__name__), lambda: val(mk(b)(v)))
    show(n + ', one object', lambda: (b.__new__ is b.__new__, S.__new__ is b.__new__))
    show(n + ', not a class', lambda: b.__new__(3))
    show(n + ', another class', lambda: b.__new__(R))


class L(list):
    def __new__(cls, *a): return super().__new__(cls, *a)


class T(set):
    def __new__(cls, *a): return super().__new__(cls, *a)


class D(dict):
    def __new__(cls, *a): return super().__new__(cls, *a)


class B(bytearray):
    def __new__(cls, *a): return super().__new__(cls, *a)


for S, v in (L, 'ab'), (T, 'a'), (D, [(1, 2)]), (B, b'ab'):
    b = S.__base__; n = b.__name__
    show(n + ', keywords', lambda: val(b.__new__(S, 1, 2, 3, x=1)))
    show(n + ', no class', lambda: b.__new__())
    show(n + ', pickled', lambda: [pickle.loads(pickle.dumps(S(v), p)) == S(v) for p in (0, 2, 5)])
    show(n + ', copied', lambda: (val(copy.copy(S(v))), val(copy.deepcopy(S(v)))))
show('set.__new__ of a frozenset', lambda: set.__new__(plain(frozenset)))


def getter(self): return 5


def read(mk):
    class H: v = mk(property)(getter)
    return H().v


class P(property): pass


show('property', lambda: (type(property.__new__(P)).__name__, property.__new__(P, getter, 2, 3, 4, 5, x=1).fget))
for b, v in ((io.StringIO, 'ab'), (io.BytesIO, b'ab')):
    show(b.__name__, lambda: (type(b.__new__(b, 5, 6, 7, 8)).__name__, type(b.__new__(plain(b), x=8)).__name__))
for mk in MAKERS:
    n = mk.__name__
    def case(label, f): show('%s, %s' % (label, n), f)
    if mk is not own_both:
        case('property', lambda: read(mk))
        case('StringIO', lambda: mk(io.StringIO)('ab').getvalue())
        case('TextIOWrapper', lambda: mk(io.TextIOWrapper)(io.BytesIO(b'q')).read())
    case('BytesIO', lambda: mk(io.BytesIO)(b'ab').getvalue())
    ref = mk(weakref.ref)
    case('ref', lambda: (ref(R)() is R, ref(R, print)() is R, ref(R) is ref(R), type(ref(R)) is ref))
    case('ref, too few', lambda: ref())
    case('ref, too many', lambda: ref(R, None, 3))
    case('enumerate', lambda: (list(mk(enumerate)([7], 3)), list(mk(enumerate)(iterable=[7], start=4))))
    case('enumerate, too few', lambda: list(mk(enumerate)()))
    St = mk(struct.Struct)
    case('Struct', lambda: (St('i').size, St('i').pack(1), St(b'h').size))
    case('Struct, keyword', lambda: St(format='i').size)
    if mk is not own_both:
        case('Struct, too few', lambda: St())
        case('Struct, too many', lambda: St('i', 'j'))
        case('Struct, not a string', lambda: St(5))
    case('Struct, bad', lambda: St('$').size)
    Su = mk(super)
    case('super', lambda: '%r %r %r %r' % (Su(int, 5).__thisclass__, Su(int, 5).__self__, Su(int).__thisclass__, Su(int).__self__))
    if mk is not own_both:
        case('super, too few', lambda: Su())
        case('super, too many', lambda: Su(int, 5, 6))
        case('super, keyword', lambda: Su(x=6))
        case('super, not a class', lambda: Su(5))
        case('super, not an instance', lambda: Su(int, 'a'))
show('ref, read off the type', lambda: (
    weakref.ref.__new__ is weakref.ref.__new__, weakref.ref.__new__(weakref.ref, R)() is R,
    type(weakref.ref.__new__(plain(weakref.ref), R)).__name__))
show('enumerate, read off the type', lambda: (
    list(enumerate.__new__(enumerate, [7])), type(enumerate.__new__(plain(enumerate), [7])).__name__))
show('Struct, read off the type', lambda: struct.Struct.__new__(struct.Struct, 'i', 2).size)
show('Struct, no string', lambda: struct.Struct(None))
show('calcsize, no string', lambda: struct.calcsize(5))


# The types of itertools, whose __new__ reads the arguments after cls.
def first(it):
    return type(it).__name__, list(itertools.islice(it, 3))


for b, a in ((itertools.count, (5, 2)), (itertools.chain, ('ab', 'c')), (itertools.cycle, ('ab',)),
             (itertools.repeat, (7, 2)), (itertools.product, ('ab', 'c')), (itertools.permutations, ('abc', 2)),
             (itertools.combinations, ('abc', 2)), (itertools.combinations_with_replacement, ('ab', 2)),
             (itertools.accumulate, ([1, 2, 3],)), (itertools.batched, ('abc', 2)),
             (itertools.compress, ('abc', [1, 0, 1])), (itertools.dropwhile, (str.isupper, 'Abc')),
             (itertools.takewhile, (str.isupper, 'ABc')), (itertools.filterfalse, (str.isupper, 'Abc')),
             (itertools.islice, ('abcd', 1, 3)), (itertools.pairwise, ('abc',)),
             (itertools.starmap, (pow, [(2, 3)])), (itertools.zip_longest, ('ab', 'c'))):
    show('itertools.%s.__new__' % b.__name__, lambda: first(b.__new__(b, *a)))
    show('itertools.%s.__new__ of a subclass' % b.__name__, lambda: first(b.__new__(plain(b), *a)))
    for mk in MAKERS:
        show('itertools.%s %s' % (b.__name__, mk.__name__), lambda: first(mk(b)(*a)))
    show('itertools.%s.__new__ of nothing' % b.__name__, lambda: b.__new__())
    show('itertools.%s.__new__ of int' % b.__name__, lambda: b.__new__(int, *a))
show('itertools.groupby', lambda: [(k, list(g)) for k, g in own_new(itertools.groupby)('aab')])
show('itertools.zip_longest keyword', lambda: first(own_new(itertools.zip_longest)('ab', 'c', fillvalue='-')))
show('itertools.count keyword', lambda: first(own_new(itertools.count)(start=3)))

EXPECTED = {
    'list, read off the type': (('list', 0), ('S', 0), ('S', 0)),
    'list, own_new': ('S', 2),
    'list, own_both': ('S', 0),
    'list, plain': ('S', 2),
    'list, after_new': ('S', 2),
    'list, after_mixin': ('S', 2),
    'list, one object': (True, True),
    'list, not a class': 'TypeError: list.__new__(X): X is not a type object (int)',
    'list, another class': 'TypeError: list.__new__(R): R is not a subtype of list',
    'set, read off the type': (('set', 0), ('S', 0), ('S', 0)),
    'set, own_new': ('S', 1),
    'set, own_both': ('S', 0),
    'set, plain': ('S', 1),
    'set, after_new': ('S', 1),
    'set, after_mixin': ('S', 1),
    'set, one object': (True, True),
    'set, not a class': 'TypeError: set.__new__(X): X is not a type object (int)',
    'set, another class': 'TypeError: set.__new__(R): R is not a subtype of set',
    'dict, read off the type': (('dict', 0), ('S', 0), ('S', 0)),
    'dict, own_new': ('S', 1),
    'dict, own_both': ('S', 0),
    'dict, plain': ('S', 1),
    'dict, after_new': ('S', 1),
    'dict, after_mixin': ('S', 1),
    'dict, one object': (True, True),
    'dict, not a class': 'TypeError: dict.__new__(X): X is not a type object (int)',
    'dict, another class': 'TypeError: dict.__new__(R): R is not a subtype of dict',
    'bytearray, read off the type': (('bytearray', 0), ('S', 0), ('S', 0)),
    'bytearray, own_new': ('S', 2),
    'bytearray, own_both': ('S', 0),
    'bytearray, plain': ('S', 2),
    'bytearray, after_new': ('S', 2),
    'bytearray, after_mixin': ('S', 2),
    'bytearray, one object': (True, True),
    'bytearray, not a class': 'TypeError: bytearray.__new__(X): X is not a type object (int)',
    'bytearray, another class': 'TypeError: bytearray.__new__(R): R is not a subtype of bytearray',
    'frozenset, read off the type': (('frozenset', 1), ('S', 1), ('S', 1)),
    'frozenset, own_new': ('S', 1),
    'frozenset, own_both': ('S', 1),
    'frozenset, plain': ('S', 1),
    'frozenset, after_new': ('S', 1),
    'frozenset, after_mixin': ('S', 1),
    'frozenset, one object': (True, True),
    'frozenset, not a class': 'TypeError: frozenset.__new__(X): X is not a type object (int)',
    'frozenset, another class': 'TypeError: frozenset.__new__(R): R is not a subtype of frozenset',
    'tuple, read off the type': (('tuple', 2), ('S', 2), ('S', 2)),
    'tuple, own_new': ('S', 2),
    'tuple, own_both': ('S', 2),
    'tuple, plain': ('S', 2),
    'tuple, after_new': ('S', 2),
    'tuple, after_mixin': ('S', 2),
    'tuple, one object': (True, True),
    'tuple, not a class': 'TypeError: tuple.__new__(X): X is not a type object (int)',
    'tuple, another class': 'TypeError: tuple.__new__(R): R is not a subtype of tuple',
    'bytes, read off the type': (('bytes', 2), ('S', 2), ('S', 2)),
    'bytes, own_new': ('S', 2),
    'bytes, own_both': ('S', 2),
    'bytes, plain': ('S', 2),
    'bytes, after_new': ('S', 2),
    'bytes, after_mixin': ('S', 2),
    'bytes, one object': (True, True),
    'bytes, not a class': 'TypeError: bytes.__new__(X): X is not a type object (int)',
    'bytes, another class': 'TypeError: bytes.__new__(R): R is not a subtype of bytes',
    'str, read off the type': (('str', 2), ('S', 2), ('S', 2)),
    'str, own_new': ('S', 2),
    'str, own_both': ('S', 2),
    'str, plain': ('S', 2),
    'str, after_new': ('S', 2),
    'str, after_mixin': ('S', 2),
    'str, one object': (True, True),
    'str, not a class': 'TypeError: str.__new__(X): X is not a type object (int)',
    'str, another class': 'TypeError: str.__new__(R): R is not a subtype of str',
    'int, read off the type': (('int', (3+0j)), ('S', (3+0j)), ('S', (3+0j))),
    'int, own_new': ('S', (3+0j)),
    'int, own_both': ('S', (3+0j)),
    'int, plain': ('S', (3+0j)),
    'int, after_new': ('S', (3+0j)),
    'int, after_mixin': ('S', (3+0j)),
    'int, one object': (True, True),
    'int, not a class': 'TypeError: int.__new__(X): X is not a type object (int)',
    'int, another class': 'TypeError: int.__new__(R): R is not a subtype of int',
    'float, read off the type': (('float', (1.5+0j)), ('S', (1.5+0j)), ('S', (1.5+0j))),
    'float, own_new': ('S', (1.5+0j)),
    'float, own_both': ('S', (1.5+0j)),
    'float, plain': ('S', (1.5+0j)),
    'float, after_new': ('S', (1.5+0j)),
    'float, after_mixin': ('S', (1.5+0j)),
    'float, one object': (True, True),
    'float, not a class': 'TypeError: float.__new__(X): X is not a type object (int)',
    'float, another class': 'TypeError: float.__new__(R): R is not a subtype of float',
    'complex, read off the type': (('complex', 1j), ('S', 1j), ('S', 1j)),
    'complex, own_new': ('S', 1j),
    'complex, own_both': ('S', 1j),
    'complex, plain': ('S', 1j),
    'complex, after_new': ('S', 1j),
    'complex, after_mixin': ('S', 1j),
    'complex, one object': (True, True),
    'complex, not a class': 'TypeError: complex.__new__(X): X is not a type object (int)',
    'complex, another class': 'TypeError: complex.__new__(R): R is not a subtype of complex',
    'OrderedDict, read off the type': (('OrderedDict', 0), ('S', 0), ('S', 0)),
    'OrderedDict, own_new': ('S', 1),
    'OrderedDict, own_both': ('S', 0),
    'OrderedDict, plain': ('S', 1),
    'OrderedDict, after_new': ('S', 1),
    'OrderedDict, after_mixin': ('S', 1),
    'OrderedDict, one object': (True, True),
    'OrderedDict, not a class': 'TypeError: dict.__new__(X): X is not a type object (int)',
    'OrderedDict, another class': 'TypeError: dict.__new__(R): R is not a subtype of dict',
    'Counter, read off the type': (('Counter', 0), ('S', 0), ('S', 0)),
    'Counter, own_new': ('S', 1),
    'Counter, own_both': ('S', 0),
    'Counter, plain': ('S', 1),
    'Counter, after_new': ('S', 1),
    'Counter, after_mixin': ('S', 1),
    'Counter, one object': (True, True),
    'Counter, not a class': 'TypeError: dict.__new__(X): X is not a type object (int)',
    'Counter, another class': 'TypeError: dict.__new__(R): R is not a subtype of dict',
    'list, keywords': ('L', 0),
    'list, no class': 'TypeError: list.__new__(): not enough arguments',
    'list, pickled': [True, True, True],
    'list, copied': (('L', 2), ('L', 2)),
    'set, keywords': ('T', 0),
    'set, no class': 'TypeError: set.__new__(): not enough arguments',
    'set, pickled': [True, True, True],
    'set, copied': (('T', 1), ('T', 1)),
    'dict, keywords': ('D', 0),
    'dict, no class': 'TypeError: dict.__new__(): not enough arguments',
    'dict, pickled': [True, True, True],
    'dict, copied': (('D', 1), ('D', 1)),
    'bytearray, keywords': ('B', 0),
    'bytearray, no class': 'TypeError: bytearray.__new__(): not enough arguments',
    'bytearray, pickled': [True, True, True],
    'bytearray, copied': (('B', 2), ('B', 2)),
    'set.__new__ of a frozenset': 'TypeError: set.__new__(S): S is not a subtype of set',
    'property': ('P', None),
    'StringIO': ('StringIO', 'S'),
    'BytesIO': ('BytesIO', 'S'),
    'property, own_new': 5,
    'StringIO, own_new': 'ab',
    'TextIOWrapper, own_new': 'TypeError: object.__new__() takes exactly one argument (the type to instantiate)',
    'BytesIO, own_new': b'ab',
    'ref, own_new': (True, True, False, True),
    'ref, too few, own_new': 'TypeError: __new__ expected at least 1 argument, got 0',
    'ref, too many, own_new': 'TypeError: __new__ expected at most 2 arguments, got 3',
    'enumerate, own_new': ([(3, 7)], [(4, 7)]),
    'enumerate, too few, own_new': "TypeError: enumerate() missing required argument 'iterable' (pos 1)",
    'Struct, own_new': (4, b'\x01\x00\x00\x00', 2),
    'Struct, keyword, own_new': 4,
    'Struct, too few, own_new': "TypeError: Struct() missing required argument 'format' (pos 1)",
    'Struct, too many, own_new': 'TypeError: Struct() takes at most 1 argument (2 given)',
    'Struct, not a string, own_new': 'TypeError: Struct() argument 1 must be a str or bytes object, not int',
    'Struct, bad, own_new': 'error: bad char in struct format',
    'super, own_new': "<class 'int'> 5 <class 'int'> None",
    'super, too few, own_new': 'RuntimeError: super(): no arguments',
    'super, too many, own_new': 'TypeError: super() takes at most 2 arguments (3 given)',
    'super, keyword, own_new': 'TypeError: super() takes no keyword arguments',
    'super, not a class, own_new': 'TypeError: super() argument 1 must be type, not int',
    'super, not an instance, own_new': 'TypeError: super(type, obj): obj (instance of str) is not an instance '
                                       'or subtype of type (int).',
    'BytesIO, own_both': b'',
    'ref, own_both': (True, True, False, True),
    'ref, too few, own_both': 'TypeError: __new__ expected at least 1 argument, got 0',
    'ref, too many, own_both': 'TypeError: __new__ expected at most 2 arguments, got 3',
    'enumerate, own_both': ([(3, 7)], [(4, 7)]),
    'enumerate, too few, own_both': "TypeError: enumerate() missing required argument 'iterable' (pos 1)",
    'Struct, own_both': 'RuntimeError: Struct object is not initialized',
    'Struct, keyword, own_both': -1,
    'Struct, bad, own_both': -1,
    'super, own_both': 'None None None None',
    'property, plain': 5,
    'StringIO, plain': 'ab',
    'TextIOWrapper, plain': 'q',
    'BytesIO, plain': b'ab',
    'ref, plain': (True, True, False, True),
    'ref, too few, plain': 'TypeError: __new__ expected at least 1 argument, got 0',
    'ref, too many, plain': 'TypeError: __new__ expected at most 2 arguments, got 3',
    'enumerate, plain': ([(3, 7)], [(4, 7)]),
    'enumerate, too few, plain': "TypeError: enumerate() missing required argument 'iterable' (pos 1)",
    'Struct, plain': (4, b'\x01\x00\x00\x00', 2),
    'Struct, keyword, plain': 4,
    'Struct, too few, plain': "TypeError: Struct() missing required argument 'format' (pos 1)",
    'Struct, too many, plain': 'TypeError: Struct() takes at most 1 argument (2 given)',
    'Struct, not a string, plain': 'TypeError: Struct() argument 1 must be a str or bytes object, not int',
    'Struct, bad, plain': 'error: bad char in struct format',
    'super, plain': "<class 'int'> 5 <class 'int'> None",
    'super, too few, plain': 'RuntimeError: super(): no arguments',
    'super, too many, plain': 'TypeError: super() takes at most 2 arguments (3 given)',
    'super, keyword, plain': 'TypeError: super() takes no keyword arguments',
    'super, not a class, plain': 'TypeError: super() argument 1 must be type, not int',
    'super, not an instance, plain': 'TypeError: super(type, obj): obj (instance of str) is not an instance or '
                                     'subtype of type (int).',
    'property, after_new': 5,
    'StringIO, after_new': 'ab',
    'TextIOWrapper, after_new': 'TypeError: object.__new__() takes exactly one argument (the type to '
                                'instantiate)',
    'BytesIO, after_new': b'ab',
    'ref, after_new': (True, True, False, True),
    'ref, too few, after_new': 'TypeError: __new__ expected at least 1 argument, got 0',
    'ref, too many, after_new': 'TypeError: __new__ expected at most 2 arguments, got 3',
    'enumerate, after_new': ([(3, 7)], [(4, 7)]),
    'enumerate, too few, after_new': "TypeError: enumerate() missing required argument 'iterable' (pos 1)",
    'Struct, after_new': (4, b'\x01\x00\x00\x00', 2),
    'Struct, keyword, after_new': 4,
    'Struct, too few, after_new': "TypeError: Struct() missing required argument 'format' (pos 1)",
    'Struct, too many, after_new': 'TypeError: Struct() takes at most 1 argument (2 given)',
    'Struct, not a string, after_new': 'TypeError: Struct() argument 1 must be a str or bytes object, not int',
    'Struct, bad, after_new': 'error: bad char in struct format',
    'super, after_new': "<class 'int'> 5 <class 'int'> None",
    'super, too few, after_new': 'RuntimeError: super(): no arguments',
    'super, too many, after_new': 'TypeError: super() takes at most 2 arguments (3 given)',
    'super, keyword, after_new': 'TypeError: super() takes no keyword arguments',
    'super, not a class, after_new': 'TypeError: super() argument 1 must be type, not int',
    'super, not an instance, after_new': 'TypeError: super(type, obj): obj (instance of str) is not an instance '
                                         'or subtype of type (int).',
    'property, after_mixin': 5,
    'StringIO, after_mixin': 'ab',
    'TextIOWrapper, after_mixin': 'q',
    'BytesIO, after_mixin': b'ab',
    'ref, after_mixin': (True, True, False, True),
    'ref, too few, after_mixin': 'TypeError: __new__ expected at least 1 argument, got 0',
    'ref, too many, after_mixin': 'TypeError: __new__ expected at most 2 arguments, got 3',
    'enumerate, after_mixin': ([(3, 7)], [(4, 7)]),
    'enumerate, too few, after_mixin': "TypeError: enumerate() missing required argument 'iterable' (pos 1)",
    'Struct, after_mixin': (4, b'\x01\x00\x00\x00', 2),
    'Struct, keyword, after_mixin': 4,
    'Struct, too few, after_mixin': "TypeError: Struct() missing required argument 'format' (pos 1)",
    'Struct, too many, after_mixin': 'TypeError: Struct() takes at most 1 argument (2 given)',
    'Struct, not a string, after_mixin': 'TypeError: Struct() argument 1 must be a str or bytes object, not int',
    'Struct, bad, after_mixin': 'error: bad char in struct format',
    'super, after_mixin': "<class 'int'> 5 <class 'int'> None",
    'super, too few, after_mixin': 'RuntimeError: super(): no arguments',
    'super, too many, after_mixin': 'TypeError: super() takes at most 2 arguments (3 given)',
    'super, keyword, after_mixin': 'TypeError: super() takes no keyword arguments',
    'super, not a class, after_mixin': 'TypeError: super() argument 1 must be type, not int',
    'super, not an instance, after_mixin': 'TypeError: super(type, obj): obj (instance of str) is not an '
                                           'instance or subtype of type (int).',
    'ref, read off the type': (True, True, 'S'),
    'enumerate, read off the type': ([(0, 7)], 'S'),
    'Struct, read off the type': -1,
    'Struct, no string': 'TypeError: Struct() argument 1 must be a str or bytes object, not NoneType',
    'calcsize, no string': 'TypeError: Struct() argument 1 must be a str or bytes object, not int',
    'itertools.count.__new__': ('count', [5, 7, 9]),
    'itertools.count.__new__ of a subclass': ('S', [5, 7, 9]),
    'itertools.count own_new': ('S', [5, 7, 9]),
    'itertools.count own_both': ('S', [5, 7, 9]),
    'itertools.count plain': ('S', [5, 7, 9]),
    'itertools.count after_new': ('S', [5, 7, 9]),
    'itertools.count after_mixin': ('S', [5, 7, 9]),
    'itertools.count.__new__ of nothing': 'TypeError: itertools.count.__new__(): not enough arguments',
    'itertools.count.__new__ of int': 'TypeError: itertools.count.__new__(int): int is not a subtype of '
                                      'itertools.count',
    'itertools.chain.__new__': ('chain', ['a', 'b', 'c']),
    'itertools.chain.__new__ of a subclass': ('S', ['a', 'b', 'c']),
    'itertools.chain own_new': ('S', ['a', 'b', 'c']),
    'itertools.chain own_both': ('S', ['a', 'b', 'c']),
    'itertools.chain plain': ('S', ['a', 'b', 'c']),
    'itertools.chain after_new': ('S', ['a', 'b', 'c']),
    'itertools.chain after_mixin': ('S', ['a', 'b', 'c']),
    'itertools.chain.__new__ of nothing': 'TypeError: itertools.chain.__new__(): not enough arguments',
    'itertools.chain.__new__ of int': 'TypeError: itertools.chain.__new__(int): int is not a subtype of '
                                      'itertools.chain',
    'itertools.cycle.__new__': ('cycle', ['a', 'b', 'a']),
    'itertools.cycle.__new__ of a subclass': ('S', ['a', 'b', 'a']),
    'itertools.cycle own_new': ('S', ['a', 'b', 'a']),
    'itertools.cycle own_both': ('S', ['a', 'b', 'a']),
    'itertools.cycle plain': ('S', ['a', 'b', 'a']),
    'itertools.cycle after_new': ('S', ['a', 'b', 'a']),
    'itertools.cycle after_mixin': ('S', ['a', 'b', 'a']),
    'itertools.cycle.__new__ of nothing': 'TypeError: itertools.cycle.__new__(): not enough arguments',
    'itertools.cycle.__new__ of int': 'TypeError: itertools.cycle.__new__(int): int is not a subtype of '
                                      'itertools.cycle',
    'itertools.repeat.__new__': ('repeat', [7, 7]),
    'itertools.repeat.__new__ of a subclass': ('S', [7, 7]),
    'itertools.repeat own_new': ('S', [7, 7]),
    'itertools.repeat own_both': ('S', [7, 7]),
    'itertools.repeat plain': ('S', [7, 7]),
    'itertools.repeat after_new': ('S', [7, 7]),
    'itertools.repeat after_mixin': ('S', [7, 7]),
    'itertools.repeat.__new__ of nothing': 'TypeError: itertools.repeat.__new__(): not enough arguments',
    'itertools.repeat.__new__ of int': 'TypeError: itertools.repeat.__new__(int): int is not a subtype of '
                                       'itertools.repeat',
    'itertools.product.__new__': ('product', [('a', 'c'), ('b', 'c')]),
    'itertools.product.__new__ of a subclass': ('S', [('a', 'c'), ('b', 'c')]),
    'itertools.product own_new': ('S', [('a', 'c'), ('b', 'c')]),
    'itertools.product own_both': ('S', [('a', 'c'), ('b', 'c')]),
    'itertools.product plain': ('S', [('a', 'c'), ('b', 'c')]),
    'itertools.product after_new': ('S', [('a', 'c'), ('b', 'c')]),
    'itertools.product after_mixin': ('S', [('a', 'c'), ('b', 'c')]),
    'itertools.product.__new__ of nothing': 'TypeError: itertools.product.__new__(): not enough arguments',
    'itertools.product.__new__ of int': 'TypeError: itertools.product.__new__(int): int is not a subtype of '
                                        'itertools.product',
    'itertools.permutations.__new__': ('permutations', [('a', 'b'), ('a', 'c'), ('b', 'a')]),
    'itertools.permutations.__new__ of a subclass': ('S', [('a', 'b'), ('a', 'c'), ('b', 'a')]),
    'itertools.permutations own_new': ('S', [('a', 'b'), ('a', 'c'), ('b', 'a')]),
    'itertools.permutations own_both': ('S', [('a', 'b'), ('a', 'c'), ('b', 'a')]),
    'itertools.permutations plain': ('S', [('a', 'b'), ('a', 'c'), ('b', 'a')]),
    'itertools.permutations after_new': ('S', [('a', 'b'), ('a', 'c'), ('b', 'a')]),
    'itertools.permutations after_mixin': ('S', [('a', 'b'), ('a', 'c'), ('b', 'a')]),
    'itertools.permutations.__new__ of nothing': 'TypeError: itertools.permutations.__new__(): not enough '
                                                 'arguments',
    'itertools.permutations.__new__ of int': 'TypeError: itertools.permutations.__new__(int): int is not a '
                                             'subtype of itertools.permutations',
    'itertools.combinations.__new__': ('combinations', [('a', 'b'), ('a', 'c'), ('b', 'c')]),
    'itertools.combinations.__new__ of a subclass': ('S', [('a', 'b'), ('a', 'c'), ('b', 'c')]),
    'itertools.combinations own_new': ('S', [('a', 'b'), ('a', 'c'), ('b', 'c')]),
    'itertools.combinations own_both': ('S', [('a', 'b'), ('a', 'c'), ('b', 'c')]),
    'itertools.combinations plain': ('S', [('a', 'b'), ('a', 'c'), ('b', 'c')]),
    'itertools.combinations after_new': ('S', [('a', 'b'), ('a', 'c'), ('b', 'c')]),
    'itertools.combinations after_mixin': ('S', [('a', 'b'), ('a', 'c'), ('b', 'c')]),
    'itertools.combinations.__new__ of nothing': 'TypeError: itertools.combinations.__new__(): not enough '
                                                 'arguments',
    'itertools.combinations.__new__ of int': 'TypeError: itertools.combinations.__new__(int): int is not a '
                                             'subtype of itertools.combinations',
    'itertools.combinations_with_replacement.__new__': ('combinations_with_replacement',
                                                        [('a', 'a'), ('a', 'b'), ('b', 'b')]),
    'itertools.combinations_with_replacement.__new__ of a subclass': ('S', [('a', 'a'), ('a', 'b'), ('b', 'b')]),
    'itertools.combinations_with_replacement own_new': ('S', [('a', 'a'), ('a', 'b'), ('b', 'b')]),
    'itertools.combinations_with_replacement own_both': ('S', [('a', 'a'), ('a', 'b'), ('b', 'b')]),
    'itertools.combinations_with_replacement plain': ('S', [('a', 'a'), ('a', 'b'), ('b', 'b')]),
    'itertools.combinations_with_replacement after_new': ('S', [('a', 'a'), ('a', 'b'), ('b', 'b')]),
    'itertools.combinations_with_replacement after_mixin': ('S', [('a', 'a'), ('a', 'b'), ('b', 'b')]),
    'itertools.combinations_with_replacement.__new__ of nothing': 'TypeError: '
                                                                  'itertools.combinations_with_replacement.__new__(): '
                                                                  'not enough arguments',
    'itertools.combinations_with_replacement.__new__ of int': 'TypeError: '
                                                              'itertools.combinations_with_replacement.__new__(int): '
                                                              'int is not a subtype of '
                                                              'itertools.combinations_with_replacement',
    'itertools.accumulate.__new__': ('accumulate', [1, 3, 6]),
    'itertools.accumulate.__new__ of a subclass': ('S', [1, 3, 6]),
    'itertools.accumulate own_new': ('S', [1, 3, 6]),
    'itertools.accumulate own_both': ('S', [1, 3, 6]),
    'itertools.accumulate plain': ('S', [1, 3, 6]),
    'itertools.accumulate after_new': ('S', [1, 3, 6]),
    'itertools.accumulate after_mixin': ('S', [1, 3, 6]),
    'itertools.accumulate.__new__ of nothing': 'TypeError: itertools.accumulate.__new__(): not enough arguments',
    'itertools.accumulate.__new__ of int': 'TypeError: itertools.accumulate.__new__(int): int is not a subtype '
                                           'of itertools.accumulate',
    'itertools.batched.__new__': ('batched', [('a', 'b'), ('c',)]),
    'itertools.batched.__new__ of a subclass': ('S', [('a', 'b'), ('c',)]),
    'itertools.batched own_new': ('S', [('a', 'b'), ('c',)]),
    'itertools.batched own_both': ('S', [('a', 'b'), ('c',)]),
    'itertools.batched plain': ('S', [('a', 'b'), ('c',)]),
    'itertools.batched after_new': ('S', [('a', 'b'), ('c',)]),
    'itertools.batched after_mixin': ('S', [('a', 'b'), ('c',)]),
    'itertools.batched.__new__ of nothing': 'TypeError: itertools.batched.__new__(): not enough arguments',
    'itertools.batched.__new__ of int': 'TypeError: itertools.batched.__new__(int): int is not a subtype of '
                                        'itertools.batched',
    'itertools.compress.__new__': ('compress', ['a', 'c']),
    'itertools.compress.__new__ of a subclass': ('S', ['a', 'c']),
    'itertools.compress own_new': ('S', ['a', 'c']),
    'itertools.compress own_both': ('S', ['a', 'c']),
    'itertools.compress plain': ('S', ['a', 'c']),
    'itertools.compress after_new': ('S', ['a', 'c']),
    'itertools.compress after_mixin': ('S', ['a', 'c']),
    'itertools.compress.__new__ of nothing': 'TypeError: itertools.compress.__new__(): not enough arguments',
    'itertools.compress.__new__ of int': 'TypeError: itertools.compress.__new__(int): int is not a subtype of '
                                         'itertools.compress',
    'itertools.dropwhile.__new__': ('dropwhile', ['b', 'c']),
    'itertools.dropwhile.__new__ of a subclass': ('S', ['b', 'c']),
    'itertools.dropwhile own_new': ('S', ['b', 'c']),
    'itertools.dropwhile own_both': ('S', ['b', 'c']),
    'itertools.dropwhile plain': ('S', ['b', 'c']),
    'itertools.dropwhile after_new': ('S', ['b', 'c']),
    'itertools.dropwhile after_mixin': ('S', ['b', 'c']),
    'itertools.dropwhile.__new__ of nothing': 'TypeError: itertools.dropwhile.__new__(): not enough arguments',
    'itertools.dropwhile.__new__ of int': 'TypeError: itertools.dropwhile.__new__(int): int is not a subtype of '
                                          'itertools.dropwhile',
    'itertools.takewhile.__new__': ('takewhile', ['A', 'B']),
    'itertools.takewhile.__new__ of a subclass': ('S', ['A', 'B']),
    'itertools.takewhile own_new': ('S', ['A', 'B']),
    'itertools.takewhile own_both': ('S', ['A', 'B']),
    'itertools.takewhile plain': ('S', ['A', 'B']),
    'itertools.takewhile after_new': ('S', ['A', 'B']),
    'itertools.takewhile after_mixin': ('S', ['A', 'B']),
    'itertools.takewhile.__new__ of nothing': 'TypeError: itertools.takewhile.__new__(): not enough arguments',
    'itertools.takewhile.__new__ of int': 'TypeError: itertools.takewhile.__new__(int): int is not a subtype of '
                                          'itertools.takewhile',
    'itertools.filterfalse.__new__': ('filterfalse', ['b', 'c']),
    'itertools.filterfalse.__new__ of a subclass': ('S', ['b', 'c']),
    'itertools.filterfalse own_new': ('S', ['b', 'c']),
    'itertools.filterfalse own_both': ('S', ['b', 'c']),
    'itertools.filterfalse plain': ('S', ['b', 'c']),
    'itertools.filterfalse after_new': ('S', ['b', 'c']),
    'itertools.filterfalse after_mixin': ('S', ['b', 'c']),
    'itertools.filterfalse.__new__ of nothing': 'TypeError: itertools.filterfalse.__new__(): not enough '
                                                'arguments',
    'itertools.filterfalse.__new__ of int': 'TypeError: itertools.filterfalse.__new__(int): int is not a '
                                            'subtype of itertools.filterfalse',
    'itertools.islice.__new__': ('islice', ['b', 'c']),
    'itertools.islice.__new__ of a subclass': ('S', ['b', 'c']),
    'itertools.islice own_new': ('S', ['b', 'c']),
    'itertools.islice own_both': ('S', ['b', 'c']),
    'itertools.islice plain': ('S', ['b', 'c']),
    'itertools.islice after_new': ('S', ['b', 'c']),
    'itertools.islice after_mixin': ('S', ['b', 'c']),
    'itertools.islice.__new__ of nothing': 'TypeError: itertools.islice.__new__(): not enough arguments',
    'itertools.islice.__new__ of int': 'TypeError: itertools.islice.__new__(int): int is not a subtype of '
                                       'itertools.islice',
    'itertools.pairwise.__new__': ('pairwise', [('a', 'b'), ('b', 'c')]),
    'itertools.pairwise.__new__ of a subclass': ('S', [('a', 'b'), ('b', 'c')]),
    'itertools.pairwise own_new': ('S', [('a', 'b'), ('b', 'c')]),
    'itertools.pairwise own_both': ('S', [('a', 'b'), ('b', 'c')]),
    'itertools.pairwise plain': ('S', [('a', 'b'), ('b', 'c')]),
    'itertools.pairwise after_new': ('S', [('a', 'b'), ('b', 'c')]),
    'itertools.pairwise after_mixin': ('S', [('a', 'b'), ('b', 'c')]),
    'itertools.pairwise.__new__ of nothing': 'TypeError: itertools.pairwise.__new__(): not enough arguments',
    'itertools.pairwise.__new__ of int': 'TypeError: itertools.pairwise.__new__(int): int is not a subtype of '
                                         'itertools.pairwise',
    'itertools.starmap.__new__': ('starmap', [8]),
    'itertools.starmap.__new__ of a subclass': ('S', [8]),
    'itertools.starmap own_new': ('S', [8]),
    'itertools.starmap own_both': ('S', [8]),
    'itertools.starmap plain': ('S', [8]),
    'itertools.starmap after_new': ('S', [8]),
    'itertools.starmap after_mixin': ('S', [8]),
    'itertools.starmap.__new__ of nothing': 'TypeError: itertools.starmap.__new__(): not enough arguments',
    'itertools.starmap.__new__ of int': 'TypeError: itertools.starmap.__new__(int): int is not a subtype of '
                                        'itertools.starmap',
    'itertools.zip_longest.__new__': ('zip_longest', [('a', 'c'), ('b', None)]),
    'itertools.zip_longest.__new__ of a subclass': ('S', [('a', 'c'), ('b', None)]),
    'itertools.zip_longest own_new': ('S', [('a', 'c'), ('b', None)]),
    'itertools.zip_longest own_both': ('S', [('a', 'c'), ('b', None)]),
    'itertools.zip_longest plain': ('S', [('a', 'c'), ('b', None)]),
    'itertools.zip_longest after_new': ('S', [('a', 'c'), ('b', None)]),
    'itertools.zip_longest after_mixin': ('S', [('a', 'c'), ('b', None)]),
    'itertools.zip_longest.__new__ of nothing': 'TypeError: itertools.zip_longest.__new__(): not enough '
                                                'arguments',
    'itertools.zip_longest.__new__ of int': 'TypeError: itertools.zip_longest.__new__(int): int is not a '
                                            'subtype of itertools.zip_longest',
    'itertools.groupby': [('a', ['a', 'a']), ('b', ['b'])],
    'itertools.zip_longest keyword': ('S', [('a', 'c'), ('b', '-')]),
    'itertools.count keyword': ('S', [3, 4, 5]),
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

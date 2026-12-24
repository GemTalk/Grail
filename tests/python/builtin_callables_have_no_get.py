"""A built-in function and a method-wrapper have no ``__get__``, as in CPython.

CPython's ``builtin_function_or_method`` and ``method-wrapper`` types define no
``__get__``.  ``len``, ``'x'.join``, ``dict.fromkeys``, ``'x'.__add__`` and
``f.__call__`` are not descriptors: ``hasattr(len, '__get__')`` is False, and a
built-in stored on a class is read back unbound.  Grail carries all of them,
and functions and bound methods too, as one class whose ``__get__`` serves the
functions and methods, so every one answered True (#3105).

enum asks the same question (``hasattr(obj, '__get__')``) to decide what is a
member.  Grail's version of it took ``math.sqrt``, ``sys.getrecursionlimit``
and ``int.from_bytes`` for descriptors, so they were left out of the enum.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import enum
import functools
import math
import sys

r = {}


def err(thunk):
    try:
        return thunk()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def f():
    pass


class D:
    def m(self):
        pass

    @classmethod
    def cm(cls):
        pass

    @staticmethod
    def sm():
        pass


d = D()

# Built-in functions, built-in methods and method-wrappers: no __get__.
NO_GET = [
    ('len', len),
    ('math.sqrt', math.sqrt),
    ('sys.getrecursionlimit', sys.getrecursionlimit),
    ("'x'.join", 'x'.join),
    ('[].append', [].append),
    ('dict.fromkeys', dict.fromkeys),
    ('int.from_bytes', int.from_bytes),
    ('str.maketrans', str.maketrans),
    ('object.__new__', object.__new__),
    ('D.__init_subclass__', D.__init_subclass__),
    ('d.__reduce_ex__', d.__reduce_ex__),
    ('(1).__add__', (1).__add__),
    ("'x'.__add__", 'x'.__add__),
    ('f.__call__', f.__call__),
    ('d.__init__', d.__init__),
    ('d.__repr__', d.__repr__),
    ('len.__call__', len.__call__),
    ('int.__add__.__get__(1)', int.__add__.__get__(1)),
    ("vars(str)['join'].__get__('x')", vars(str)['join'].__get__('x')),
    ('object.__init__.__get__(1)', object.__init__.__get__(1)),
    ('object.__subclasshook__', object.__subclasshook__),
]

for name, o in NO_GET:
    r['type(%s).__name__' % name] = type(o).__name__
    r["hasattr(%s, '__get__')" % name] = hasattr(o, '__get__')
    r["'__get__' in dir(%s)" % name] = '__get__' in dir(o)
    r["getattr(%s, '__get__', 0)" % name] = getattr(o, '__get__', 0)
    r['%s.__get__(1)' % name] = err(lambda: o.__get__(1))
    try:
        o.__get__
    except AttributeError as e:
        r['%s.__get__: name, obj' % name] = (e.name, e.obj is o)

# Functions, methods and descriptors keep theirs.
HAS_GET = [
    ('f', f),
    ('lambda', lambda: 0),
    ('d.m', d.m),
    ('D.m', D.m),
    ('D.cm', D.cm),
    ('D.sm', D.sm),
    ('object.__init__', object.__init__),
    ('str.join', str.join),
    ("vars(D)['cm']", vars(D)['cm']),
    ('functools.partial(len)', functools.partial(len)),
]

for name, o in HAS_GET:
    r["hasattr(%s, '__get__')" % name] = hasattr(o, '__get__')


# A class reads its own MRO before its metaclass's, so a slot its instances
# have is its own slot wrapper, a descriptor, though the metaclass has the
# slot too.  Grail binds the metaclass's method to the class.
class P:
    pass


OWN_SLOTS = [
    ('object.__setattr__', object.__setattr__),
    ('int.__setattr__', int.__setattr__),
    ('P.__setattr__', P.__setattr__),
    ('type.__setattr__', type.__setattr__),
    ('type.__or__', type.__or__),
    ('type.__ror__', type.__ror__),
]

for name, o in OWN_SLOTS:
    r["hasattr(%s, '__get__')" % name] = hasattr(o, '__get__')
    r["'__get__' in dir(%s)" % name] = '__get__' in dir(o)

p = P()
r["object.__setattr__.__get__(p)('a', 1)"] = err(lambda: object.__setattr__.__get__(p)('a', 1))
r['p.a'] = err(lambda: p.a)

# Where the class's instances have no such slot, the metaclass's is bound to
# the class: a method-wrapper, with no __get__.
for name, o in [('str.__or__', str.__or__), ('object.__or__', object.__or__)]:
    r["hasattr(%s, '__get__')" % name] = hasattr(o, '__get__')


# A built-in stored on a class is read back as it is, unbound.
class H:
    b = len
    j = 'x'.join
    a = (1).__add__
    s = math.sqrt
    fb = int.from_bytes
    w = f.__call__


h = H()
r['h.b is len'] = h.b is len
r['H.b is len'] = H.b is len
r['h.b([1, 2])'] = err(lambda: h.b([1, 2]))
r["h.j(['a', 'b'])"] = err(lambda: h.j(['a', 'b']))
r['h.a(2)'] = err(lambda: h.a(2))
r['h.s(4.0)'] = err(lambda: h.s(4.0))
r["h.fb(b'\\x01', 'big')"] = err(lambda: h.fb(b'\x01', 'big'))
r['h.w()'] = err(lambda: h.w())
r['staticmethod(len).__get__(None, H) is len'] = staticmethod(len).__get__(None, H) is len
r['classmethod(len).__get__(None, H)()'] = err(lambda: classmethod(len).__get__(None, H)())


# enum takes a value with no __get__ for a member.
class Co(enum.Enum):
    A = 1
    b = len
    s = math.sqrt
    g = sys.getrecursionlimit
    j = 'x'.join
    a = (1).__add__
    fb = int.from_bytes
    w = f.__call__
    fn = f
    sa = object.__setattr__

    def m(self):
        pass

    al = m


r['sorted(Co.__members__)'] = sorted(Co.__members__)
r['Co.b.value is len'] = err(lambda: Co.b.value is len)
r['Co.s.value is math.sqrt'] = err(lambda: Co.s.value is math.sqrt)
r['Co.fb.value == int.from_bytes'] = err(lambda: Co.fb.value == int.from_bytes)
r['Co.fn is f'] = err(lambda: Co.fn is f)
r['Co.A.al() is None'] = err(lambda: Co.A.al() is None)

EXPECTED = {
    'type(len).__name__': 'builtin_function_or_method',
    "hasattr(len, '__get__')": False,
    "'__get__' in dir(len)": False,
    "getattr(len, '__get__', 0)": 0,
    'len.__get__(1)': "AttributeError: 'builtin_function_or_method' object has no attribute '__get__'",
    'len.__get__: name, obj': ('__get__', True),
    'type(math.sqrt).__name__': 'builtin_function_or_method',
    "hasattr(math.sqrt, '__get__')": False,
    "'__get__' in dir(math.sqrt)": False,
    "getattr(math.sqrt, '__get__', 0)": 0,
    'math.sqrt.__get__(1)': "AttributeError: 'builtin_function_or_method' object has no attribute '__get__'",
    'math.sqrt.__get__: name, obj': ('__get__', True),
    'type(sys.getrecursionlimit).__name__': 'builtin_function_or_method',
    "hasattr(sys.getrecursionlimit, '__get__')": False,
    "'__get__' in dir(sys.getrecursionlimit)": False,
    "getattr(sys.getrecursionlimit, '__get__', 0)": 0,
    'sys.getrecursionlimit.__get__(1)': "AttributeError: 'builtin_function_or_method' object has no attribute '__get__'",
    'sys.getrecursionlimit.__get__: name, obj': ('__get__', True),
    "type('x'.join).__name__": 'builtin_function_or_method',
    "hasattr('x'.join, '__get__')": False,
    "'__get__' in dir('x'.join)": False,
    "getattr('x'.join, '__get__', 0)": 0,
    "'x'.join.__get__(1)": "AttributeError: 'builtin_function_or_method' object has no attribute '__get__'",
    "'x'.join.__get__: name, obj": ('__get__', True),
    'type([].append).__name__': 'builtin_function_or_method',
    "hasattr([].append, '__get__')": False,
    "'__get__' in dir([].append)": False,
    "getattr([].append, '__get__', 0)": 0,
    '[].append.__get__(1)': "AttributeError: 'builtin_function_or_method' object has no attribute '__get__'",
    '[].append.__get__: name, obj': ('__get__', True),
    'type(dict.fromkeys).__name__': 'builtin_function_or_method',
    "hasattr(dict.fromkeys, '__get__')": False,
    "'__get__' in dir(dict.fromkeys)": False,
    "getattr(dict.fromkeys, '__get__', 0)": 0,
    'dict.fromkeys.__get__(1)': "AttributeError: 'builtin_function_or_method' object has no attribute '__get__'",
    'dict.fromkeys.__get__: name, obj': ('__get__', True),
    'type(int.from_bytes).__name__': 'builtin_function_or_method',
    "hasattr(int.from_bytes, '__get__')": False,
    "'__get__' in dir(int.from_bytes)": False,
    "getattr(int.from_bytes, '__get__', 0)": 0,
    'int.from_bytes.__get__(1)': "AttributeError: 'builtin_function_or_method' object has no attribute '__get__'",
    'int.from_bytes.__get__: name, obj': ('__get__', True),
    'type(str.maketrans).__name__': 'builtin_function_or_method',
    "hasattr(str.maketrans, '__get__')": False,
    "'__get__' in dir(str.maketrans)": False,
    "getattr(str.maketrans, '__get__', 0)": 0,
    'str.maketrans.__get__(1)': "AttributeError: 'builtin_function_or_method' object has no attribute '__get__'",
    'str.maketrans.__get__: name, obj': ('__get__', True),
    'type(object.__new__).__name__': 'builtin_function_or_method',
    "hasattr(object.__new__, '__get__')": False,
    "'__get__' in dir(object.__new__)": False,
    "getattr(object.__new__, '__get__', 0)": 0,
    'object.__new__.__get__(1)': "AttributeError: 'builtin_function_or_method' object has no attribute '__get__'",
    'object.__new__.__get__: name, obj': ('__get__', True),
    'type(D.__init_subclass__).__name__': 'builtin_function_or_method',
    "hasattr(D.__init_subclass__, '__get__')": False,
    "'__get__' in dir(D.__init_subclass__)": False,
    "getattr(D.__init_subclass__, '__get__', 0)": 0,
    'D.__init_subclass__.__get__(1)': "AttributeError: 'builtin_function_or_method' object has no attribute '__get__'",
    'D.__init_subclass__.__get__: name, obj': ('__get__', True),
    'type(d.__reduce_ex__).__name__': 'builtin_function_or_method',
    "hasattr(d.__reduce_ex__, '__get__')": False,
    "'__get__' in dir(d.__reduce_ex__)": False,
    "getattr(d.__reduce_ex__, '__get__', 0)": 0,
    'd.__reduce_ex__.__get__(1)': "AttributeError: 'builtin_function_or_method' object has no attribute '__get__'",
    'd.__reduce_ex__.__get__: name, obj': ('__get__', True),
    'type((1).__add__).__name__': 'method-wrapper',
    "hasattr((1).__add__, '__get__')": False,
    "'__get__' in dir((1).__add__)": False,
    "getattr((1).__add__, '__get__', 0)": 0,
    '(1).__add__.__get__(1)': "AttributeError: 'method-wrapper' object has no attribute '__get__'",
    '(1).__add__.__get__: name, obj': ('__get__', True),
    "type('x'.__add__).__name__": 'method-wrapper',
    "hasattr('x'.__add__, '__get__')": False,
    "'__get__' in dir('x'.__add__)": False,
    "getattr('x'.__add__, '__get__', 0)": 0,
    "'x'.__add__.__get__(1)": "AttributeError: 'method-wrapper' object has no attribute '__get__'",
    "'x'.__add__.__get__: name, obj": ('__get__', True),
    'type(f.__call__).__name__': 'method-wrapper',
    "hasattr(f.__call__, '__get__')": False,
    "'__get__' in dir(f.__call__)": False,
    "getattr(f.__call__, '__get__', 0)": 0,
    'f.__call__.__get__(1)': "AttributeError: 'method-wrapper' object has no attribute '__get__'",
    'f.__call__.__get__: name, obj': ('__get__', True),
    'type(d.__init__).__name__': 'method-wrapper',
    "hasattr(d.__init__, '__get__')": False,
    "'__get__' in dir(d.__init__)": False,
    "getattr(d.__init__, '__get__', 0)": 0,
    'd.__init__.__get__(1)': "AttributeError: 'method-wrapper' object has no attribute '__get__'",
    'd.__init__.__get__: name, obj': ('__get__', True),
    'type(d.__repr__).__name__': 'method-wrapper',
    "hasattr(d.__repr__, '__get__')": False,
    "'__get__' in dir(d.__repr__)": False,
    "getattr(d.__repr__, '__get__', 0)": 0,
    'd.__repr__.__get__(1)': "AttributeError: 'method-wrapper' object has no attribute '__get__'",
    'd.__repr__.__get__: name, obj': ('__get__', True),
    'type(len.__call__).__name__': 'method-wrapper',
    "hasattr(len.__call__, '__get__')": False,
    "'__get__' in dir(len.__call__)": False,
    "getattr(len.__call__, '__get__', 0)": 0,
    'len.__call__.__get__(1)': "AttributeError: 'method-wrapper' object has no attribute '__get__'",
    'len.__call__.__get__: name, obj': ('__get__', True),
    'type(int.__add__.__get__(1)).__name__': 'method-wrapper',
    "hasattr(int.__add__.__get__(1), '__get__')": False,
    "'__get__' in dir(int.__add__.__get__(1))": False,
    "getattr(int.__add__.__get__(1), '__get__', 0)": 0,
    'int.__add__.__get__(1).__get__(1)': "AttributeError: 'method-wrapper' object has no attribute '__get__'",
    'int.__add__.__get__(1).__get__: name, obj': ('__get__', True),
    "type(vars(str)['join'].__get__('x')).__name__": 'builtin_function_or_method',
    "hasattr(vars(str)['join'].__get__('x'), '__get__')": False,
    "'__get__' in dir(vars(str)['join'].__get__('x'))": False,
    "getattr(vars(str)['join'].__get__('x'), '__get__', 0)": 0,
    "vars(str)['join'].__get__('x').__get__(1)": "AttributeError: 'builtin_function_or_method' object has no attribute '__get__'",
    "vars(str)['join'].__get__('x').__get__: name, obj": ('__get__', True),
    'type(object.__init__.__get__(1)).__name__': 'method-wrapper',
    "hasattr(object.__init__.__get__(1), '__get__')": False,
    "'__get__' in dir(object.__init__.__get__(1))": False,
    "getattr(object.__init__.__get__(1), '__get__', 0)": 0,
    'object.__init__.__get__(1).__get__(1)': "AttributeError: 'method-wrapper' object has no attribute '__get__'",
    'object.__init__.__get__(1).__get__: name, obj': ('__get__', True),
    'type(object.__subclasshook__).__name__': 'builtin_function_or_method',
    "hasattr(object.__subclasshook__, '__get__')": False,
    "'__get__' in dir(object.__subclasshook__)": False,
    "getattr(object.__subclasshook__, '__get__', 0)": 0,
    'object.__subclasshook__.__get__(1)': "AttributeError: 'builtin_function_or_method' object has no attribute '__get__'",
    'object.__subclasshook__.__get__: name, obj': ('__get__', True),
    "hasattr(f, '__get__')": True,
    "hasattr(lambda, '__get__')": True,
    "hasattr(d.m, '__get__')": True,
    "hasattr(D.m, '__get__')": True,
    "hasattr(D.cm, '__get__')": True,
    "hasattr(D.sm, '__get__')": True,
    "hasattr(object.__init__, '__get__')": True,
    "hasattr(str.join, '__get__')": True,
    "hasattr(vars(D)['cm'], '__get__')": True,
    "hasattr(functools.partial(len), '__get__')": True,
    "hasattr(object.__setattr__, '__get__')": True,
    "'__get__' in dir(object.__setattr__)": True,
    "hasattr(int.__setattr__, '__get__')": True,
    "'__get__' in dir(int.__setattr__)": True,
    "hasattr(P.__setattr__, '__get__')": True,
    "'__get__' in dir(P.__setattr__)": True,
    "hasattr(type.__setattr__, '__get__')": True,
    "'__get__' in dir(type.__setattr__)": True,
    "hasattr(type.__or__, '__get__')": True,
    "'__get__' in dir(type.__or__)": True,
    "hasattr(type.__ror__, '__get__')": True,
    "'__get__' in dir(type.__ror__)": True,
    "object.__setattr__.__get__(p)('a', 1)": None,
    'p.a': 1,
    "hasattr(str.__or__, '__get__')": False,
    "hasattr(object.__or__, '__get__')": False,
    'h.b is len': True,
    'H.b is len': True,
    'h.b([1, 2])': 2,
    "h.j(['a', 'b'])": 'axb',
    'h.a(2)': 3,
    'h.s(4.0)': 2.0,
    "h.fb(b'\\x01', 'big')": 1,
    'h.w()': None,
    'staticmethod(len).__get__(None, H) is len': True,
    'classmethod(len).__get__(None, H)()': "TypeError: object of type 'type' has no len()",
    'sorted(Co.__members__)': ['A', 'a', 'b', 'fb', 'g', 'j', 's', 'w'],
    'Co.b.value is len': True,
    'Co.s.value is math.sqrt': True,
    'Co.fb.value == int.from_bytes': True,
    'Co.fn is f': True,
    'Co.A.al() is None': True,
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in r.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k, v in RESULTS.items():
            print('%-4s %s' % ('OK' if v is True else 'FAIL', k), '' if v is True else v)

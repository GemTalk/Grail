"""A Python function has no __self__ and no __func__, and a builtin has no
__func__.

CPython's function is bound to nothing, so it has neither attribute; a
builtin bound to a module or an object has __self__ but no __func__; only a
bound method has both.  Code tells them apart that way: pydoc strips the
first parameter from a text signature only when ``__self__`` is set, and
Django's Signal.connect wraps a receiver in weakref.WeakMethod when it has
both.

Grail's module-level def answered its module for __self__, a staticmethod's
function its class, and every one of them, builtins included, answered a
__func__ (#2635).

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import copy
import enum
import inspect
import math
import pickle
import pydoc
import sys
import types
import weakref

r = {}


def err(thunk):
    try:
        return thunk()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def f():
    pass


def outer():
    def inner():
        pass
    return inner


class C:
    @staticmethod
    def smeth():
        pass

    @classmethod
    def cmeth(cls):
        pass

    def m(self):
        pass


c = C()
lam = lambda: 0

CALLABLES = [
    ('f', f),
    ('outer()', outer()),
    ('lam', lam),
    ('C.smeth', C.smeth),
    ('c.smeth', c.smeth),
    ("vars(C)['smeth'].__func__", vars(C)['smeth'].__func__),
    ('C.m', C.m),
    ('C.cmeth.__func__', C.cmeth.__func__),
    ('len', len),
    ('math.sqrt', math.sqrt),
    ('[].append', [].append),
    ("'x'.__add__", 'x'.__add__),
    ('f.__call__', f.__call__),
    ('c.m', c.m),
    ('C.cmeth', C.cmeth),
    ('int.from_bytes', int.from_bytes),
    ('dict.fromkeys', dict.fromkeys),
    ('C.mro', C.mro),
    ('C.__init_subclass__', C.__init_subclass__),
]

for name, o in CALLABLES:
    d = dir(o)
    r[name + ': type'] = type(o).__name__
    r[name + ': hasattr __self__, __func__'] = (hasattr(o, '__self__'), hasattr(o, '__func__'))
    r[name + ': in dir'] = ('__self__' in d, '__func__' in d)

r['f.__self__'] = err(lambda: f.__self__)
r['f.__func__'] = err(lambda: f.__func__)
r['C.smeth.__self__'] = err(lambda: C.smeth.__self__)
r['len.__func__'] = err(lambda: len.__func__)
r["'x'.__add__.__func__"] = err(lambda: 'x'.__add__.__func__)
r["getattr(f, '__self__', 'none')"] = getattr(f, '__self__', 'none')
r['len.__self__ is builtins'] = len.__self__ is sys.modules['builtins']
r['math.sqrt.__self__ is math'] = math.sqrt.__self__ is math
r["[].append.__self__ == []"] = [].append.__self__ == []
r['c.m.__self__ is c'] = c.m.__self__ is c
r['c.m.__func__ is C.m'] = c.m.__func__ is C.m
r['C.cmeth.__self__ is C'] = C.cmeth.__self__ is C


# A metaclass's def read through its class is a bound method, which keeps its
# function: EnumType's, in enum.py.
class Color(enum.Enum):
    RED = 1


r['Color.__len__ has __func__'] = hasattr(Color.__len__, '__func__')
r['Color.__len__.__func__ module and qualname'] = err(
    lambda: (Color.__len__.__func__.__module__, Color.__len__.__func__.__qualname__))
r['Color.__len__.__self__ is Color'] = Color.__len__.__self__ is Color

# What reads them.
r['inspect.ismethod(f)'] = inspect.ismethod(f)
r['inspect.ismethod(C.smeth)'] = inspect.ismethod(C.smeth)
r['inspect.isfunction(f)'] = inspect.isfunction(f)
r['inspect.isfunction(C.smeth)'] = inspect.isfunction(C.smeth)
r['weakref.WeakMethod(f)'] = err(lambda: weakref.WeakMethod(f))
r['weakref.WeakMethod(c.m)() == c.m'] = err(lambda: weakref.WeakMethod(c.m)() == c.m)
r['weakref.ref(f)() is f'] = err(lambda: weakref.ref(f)() is f)
r['types.MethodType(f, c).__self__ is c'] = err(lambda: types.MethodType(f, c).__self__ is c)
r['copy.deepcopy(c.m).__self__ is not c'] = err(lambda: copy.deepcopy(c.m).__self__ is not c)
r['pickle.loads(pickle.dumps(len)) is len'] = err(lambda: pickle.loads(pickle.dumps(len)) is len)
r['pickle round trip of [].append'] = err(lambda: pickle.loads(pickle.dumps([].append)).__name__)


# A function has a __dict__, so it can store either name itself, and a read,
# hasattr and dir() then see it.
def stores():
    pass


stores.__self__ = 1
stores.__func__ = 2
r['stored __self__'] = err(lambda: stores.__self__)
r['stored __func__'] = err(lambda: stores.__func__)
r['hasattr of a stored __self__'] = hasattr(stores, '__self__')
r['stored names in dir'] = ['__func__' in dir(stores), '__self__' in dir(stores)]
r['stored names in __dict__'] = sorted(stores.__dict__)
del stores.__self__
r['deleted __self__'] = err(lambda: stores.__self__)
r['hasattr of a deleted __self__'] = hasattr(stores, '__self__')


def summary(o):
    return pydoc.plain(pydoc.render_doc(o)).split('\n')[2]


class T:
    @staticmethod
    def smeth(*args, **kwargs):
        pass


for text in ['($slf, arg=<x>, /)', '(slf, arg=<x>, /)', '($slf, /, arg=<x>)']:
    T.smeth.__text_signature__ = text
    r['pydoc of a staticmethod with %s' % text] = err(lambda: summary(T.smeth))

EXPECTED = {
    'f: type': 'function',
    'f: hasattr __self__, __func__': (False, False),
    'f: in dir': (False, False),
    'outer(): type': 'function',
    'outer(): hasattr __self__, __func__': (False, False),
    'outer(): in dir': (False, False),
    'lam: type': 'function',
    'lam: hasattr __self__, __func__': (False, False),
    'lam: in dir': (False, False),
    'C.smeth: type': 'function',
    'C.smeth: hasattr __self__, __func__': (False, False),
    'C.smeth: in dir': (False, False),
    'c.smeth: type': 'function',
    'c.smeth: hasattr __self__, __func__': (False, False),
    'c.smeth: in dir': (False, False),
    "vars(C)['smeth'].__func__: type": 'function',
    "vars(C)['smeth'].__func__: hasattr __self__, __func__": (False, False),
    "vars(C)['smeth'].__func__: in dir": (False, False),
    'C.m: type': 'function',
    'C.m: hasattr __self__, __func__': (False, False),
    'C.m: in dir': (False, False),
    'C.cmeth.__func__: type': 'function',
    'C.cmeth.__func__: hasattr __self__, __func__': (False, False),
    'C.cmeth.__func__: in dir': (False, False),
    'len: type': 'builtin_function_or_method',
    'len: hasattr __self__, __func__': (True, False),
    'len: in dir': (True, False),
    'math.sqrt: type': 'builtin_function_or_method',
    'math.sqrt: hasattr __self__, __func__': (True, False),
    'math.sqrt: in dir': (True, False),
    '[].append: type': 'builtin_function_or_method',
    '[].append: hasattr __self__, __func__': (True, False),
    '[].append: in dir': (True, False),
    "'x'.__add__: type": 'method-wrapper',
    "'x'.__add__: hasattr __self__, __func__": (True, False),
    "'x'.__add__: in dir": (True, False),
    'f.__call__: type': 'method-wrapper',
    'f.__call__: hasattr __self__, __func__': (True, False),
    'f.__call__: in dir': (True, False),
    'c.m: type': 'method',
    'c.m: hasattr __self__, __func__': (True, True),
    'c.m: in dir': (True, True),
    'C.cmeth: type': 'method',
    'C.cmeth: hasattr __self__, __func__': (True, True),
    'C.cmeth: in dir': (True, True),
    'int.from_bytes: type': 'builtin_function_or_method',
    'int.from_bytes: hasattr __self__, __func__': (True, False),
    'int.from_bytes: in dir': (True, False),
    'dict.fromkeys: type': 'builtin_function_or_method',
    'dict.fromkeys: hasattr __self__, __func__': (True, False),
    'dict.fromkeys: in dir': (True, False),
    'C.mro: type': 'builtin_function_or_method',
    'C.mro: hasattr __self__, __func__': (True, False),
    'C.mro: in dir': (True, False),
    'C.__init_subclass__: type': 'builtin_function_or_method',
    'C.__init_subclass__: hasattr __self__, __func__': (True, False),
    'C.__init_subclass__: in dir': (True, False),
    'f.__self__': "AttributeError: 'function' object has no attribute '__self__'",
    'f.__func__': "AttributeError: 'function' object has no attribute '__func__'",
    'C.smeth.__self__': "AttributeError: 'function' object has no attribute '__self__'",
    'len.__func__': "AttributeError: 'builtin_function_or_method' object has no attribute '__func__'",
    "'x'.__add__.__func__": "AttributeError: 'method-wrapper' object has no attribute '__func__'",
    "getattr(f, '__self__', 'none')": 'none',
    'len.__self__ is builtins': True,
    'math.sqrt.__self__ is math': True,
    '[].append.__self__ == []': True,
    'c.m.__self__ is c': True,
    'c.m.__func__ is C.m': True,
    'C.cmeth.__self__ is C': True,
    'Color.__len__ has __func__': True,
    'Color.__len__.__func__ module and qualname': ('enum', 'EnumType.__len__'),
    'Color.__len__.__self__ is Color': True,
    'inspect.ismethod(f)': False,
    'inspect.ismethod(C.smeth)': False,
    'inspect.isfunction(f)': True,
    'inspect.isfunction(C.smeth)': True,
    'weakref.WeakMethod(f)': "TypeError: argument should be a bound method, not <class 'function'>",
    'weakref.WeakMethod(c.m)() == c.m': True,
    'weakref.ref(f)() is f': True,
    'types.MethodType(f, c).__self__ is c': True,
    'copy.deepcopy(c.m).__self__ is not c': True,
    'pickle.loads(pickle.dumps(len)) is len': True,
    'pickle round trip of [].append': 'append',
    'stored __self__': 1,
    'stored __func__': 2,
    'hasattr of a stored __self__': True,
    'stored names in dir': [True, True],
    'stored names in __dict__': ['__func__', '__self__'],
    'deleted __self__': "AttributeError: 'function' object has no attribute '__self__'",
    'hasattr of a deleted __self__': False,
    'pydoc of a staticmethod with ($slf, arg=<x>, /)': 'smeth(slf, arg=<x>, /)',
    'pydoc of a staticmethod with (slf, arg=<x>, /)': 'smeth(slf, arg=<x>, /)',
    'pydoc of a staticmethod with ($slf, /, arg=<x>)': 'smeth(slf, /, arg=<x>)',
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in r.items()}


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k, v in RESULTS.items():
            print('%-4s %s' % ('OK' if v is True else 'FAIL', k), '' if v is True else v)

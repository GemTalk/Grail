"""A method-wrapper is not a types.MethodType, and a callable's own slots are
method-wrappers.

CPython binds a built-in type's slot (``'x'.__add__``, ``object().__str__``)
to a method-wrapper, and a function's, a builtin's or a bound method's own
slots too (``f.__call__``, ``sorted.__call__``, ``C().m.__repr__``).  None of
those is a ``types.MethodType``, so ``inspect.ismethod`` answers False and
pydoc titles them "method wrapper".

Grail reported the type right for the first kind but still counted it a
MethodType (#3092), and reported the second kind as type ``method``
(#2633).  A built-in type's method bound through its descriptor's
``__get__`` (``int.__add__.__get__(1)``, ``str.join.__get__('x')``) was a
``method`` too, where CPython answers what reading it off the instance does.

A def bound to an instance or a class stays a method.

pydoc's titles are compared without their `` in module X'' part: what a
native method's __module__ answers is #3099's.  The ``__get__`` bindings'
__module__ is checked here, since this change gives them their type.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import inspect
import pydoc
import re
import sys
import types

r = {}


class C:
    pass


class D:
    def __init__(self):
        pass

    def m(self):
        pass

    @classmethod
    def c(cls):
        pass

    @staticmethod
    def s():
        pass


def f():
    pass


async def af():
    pass


def gf():
    yield 1


def outer():
    x = 1

    def inner():
        return x
    return inner


B = D()

OBJECTS = {
    # A built-in type's slot bound to an instance.
    "'x'.__add__": 'x'.__add__,
    '(1).__add__': (1).__add__,
    '[].__len__': [].__len__,
    'C().__init__': C().__init__,
    'C().__eq__': C().__eq__,
    'object().__str__': object().__str__,
    # A callable's own slots.
    'f.__call__': f.__call__,
    'f.__get__': f.__get__,
    'f.__repr__': f.__repr__,
    'f.__eq__': f.__eq__,
    'af.__call__': af.__call__,
    'gf.__call__': gf.__call__,
    'sorted.__call__': sorted.__call__,
    'len.__repr__': len.__repr__,
    'B.m.__call__': B.m.__call__,
    'B.m.__repr__': B.m.__repr__,
    'D.c.__call__': D.c.__call__,
    'D.s.__call__': D.s.__call__,
    "'x'.__add__.__call__": 'x'.__add__.__call__,
    '(lambda: 0).__call__': (lambda: 0).__call__,
    'outer().__call__': outer().__call__,
    # A built-in type's method bound through its descriptor.
    'int.__add__.__get__(1)': int.__add__.__get__(1),
    "str.join.__get__('x')": str.join.__get__('x'),
    'list.append.__get__([])': list.append.__get__([]),
    'object.__setattr__.__get__(C())': object.__setattr__.__get__(C()),
    # Controls: native methods that are builtins, and Python methods.
    "'x'.join": 'x'.join,
    '[].append': [].append,
    'f.__dir__': f.__dir__,
    'B.m': B.m,
    'D.c': D.c,
    'D.m.__get__(B)': D.m.__get__(B),
    'f': f,
    'len': len,
}


def outcome(call):
    try:
        return call()
    except Exception as e:
        return type(e).__name__


def here(text):
    """text with this module's name as MOD: it is __main__ when run as a script
    and the module's own name when the test case imports it."""
    return text.replace(__name__, 'MOD')


def title(obj):
    text = pydoc.render_doc(obj, 'Help on %s:', renderer=pydoc.plaintext).splitlines()[0]
    return re.sub(r' in module [\w.]+:$', ':', text)


def shape(obj):
    """repr without the address, which differs from run to run."""
    return here(re.sub(r' at 0x[0-9a-f]+', '', repr(obj)))


# A slot a function inherits from object is #3104: Grail qualifies it
# ``function.__eq__'' rather than ``object.__eq__'', and its signature is ().
SIGNATURE_IS_3104 = {'f.__eq__'}

for name, obj in OBJECTS.items():
    r['type of ' + name] = type(obj).__name__
    r['MethodType ' + name] = isinstance(obj, types.MethodType)
    r['ismethod ' + name] = inspect.ismethod(obj)
    r['ismethodwrapper ' + name] = inspect.ismethodwrapper(obj)
    r['isbuiltin ' + name] = inspect.isbuiltin(obj)
    if name not in SIGNATURE_IS_3104:
        r['signature of ' + name] = outcome(lambda: str(inspect.signature(obj)))
    r['help title of ' + name] = outcome(lambda: title(obj))
    r['repr of ' + name] = shape(obj)

# The __get__ bindings' __module__: none for a method-wrapper, None for a
# builtin bound to an object, and a def's own module.
for name in ('int.__add__.__get__(1)', "str.join.__get__('x')",
             'list.append.__get__([])', 'object.__setattr__.__get__(C())'):
    r['__module__ of ' + name] = getattr(OBJECTS[name], '__module__', 'none')
r['__module__ of D.m.__get__(B) is this module'] = OBJECTS['D.m.__get__(B)'].__module__ == __name__

# What callers of the predicate see.
r['getmembers(B, ismethod)'] = [n for n, _ in inspect.getmembers(B, inspect.ismethod)]
r["getmembers('x', ismethod)"] = [n for n, _ in inspect.getmembers('x', inspect.ismethod)]
r['getmembers(f, ismethod)'] = [n for n, _ in inspect.getmembers(f, inspect.ismethod)]
r["getmembers('x', ismethodwrapper) has __add__"] = '__add__' in [
    n for n, _ in inspect.getmembers('x', inspect.ismethodwrapper)]
r["help(''.__add__) is test_pydoc's"] = title(''.__add__)

EXPECTED = {
    "type of 'x'.__add__": 'method-wrapper',
    "MethodType 'x'.__add__": False,
    "ismethod 'x'.__add__": False,
    "ismethodwrapper 'x'.__add__": True,
    "isbuiltin 'x'.__add__": False,
    "signature of 'x'.__add__": '(value, /)',
    "help title of 'x'.__add__": 'Help on method wrapper __add__:',
    "repr of 'x'.__add__": "<method-wrapper '__add__' of str object>",
    'type of (1).__add__': 'method-wrapper',
    'MethodType (1).__add__': False,
    'ismethod (1).__add__': False,
    'ismethodwrapper (1).__add__': True,
    'isbuiltin (1).__add__': False,
    'signature of (1).__add__': '(value, /)',
    'help title of (1).__add__': 'Help on method wrapper __add__:',
    'repr of (1).__add__': "<method-wrapper '__add__' of int object>",
    'type of [].__len__': 'method-wrapper',
    'MethodType [].__len__': False,
    'ismethod [].__len__': False,
    'ismethodwrapper [].__len__': True,
    'isbuiltin [].__len__': False,
    'signature of [].__len__': '()',
    'help title of [].__len__': 'Help on method wrapper __len__:',
    'repr of [].__len__': "<method-wrapper '__len__' of list object>",
    'type of C().__init__': 'method-wrapper',
    'MethodType C().__init__': False,
    'ismethod C().__init__': False,
    'ismethodwrapper C().__init__': True,
    'isbuiltin C().__init__': False,
    'signature of C().__init__': '(*args, **kwargs)',
    'help title of C().__init__': 'Help on method wrapper __init__:',
    'repr of C().__init__': "<method-wrapper '__init__' of C object>",
    'type of C().__eq__': 'method-wrapper',
    'MethodType C().__eq__': False,
    'ismethod C().__eq__': False,
    'ismethodwrapper C().__eq__': True,
    'isbuiltin C().__eq__': False,
    'signature of C().__eq__': '(value, /)',
    'help title of C().__eq__': 'Help on method wrapper __eq__:',
    'repr of C().__eq__': "<method-wrapper '__eq__' of C object>",
    'type of object().__str__': 'method-wrapper',
    'MethodType object().__str__': False,
    'ismethod object().__str__': False,
    'ismethodwrapper object().__str__': True,
    'isbuiltin object().__str__': False,
    'signature of object().__str__': '()',
    'help title of object().__str__': 'Help on method wrapper __str__:',
    'repr of object().__str__': "<method-wrapper '__str__' of object object>",
    'type of f.__call__': 'method-wrapper',
    'MethodType f.__call__': False,
    'ismethod f.__call__': False,
    'ismethodwrapper f.__call__': True,
    'isbuiltin f.__call__': False,
    'signature of f.__call__': '(*args, **kwargs)',
    'help title of f.__call__': 'Help on method wrapper __call__:',
    'repr of f.__call__': "<method-wrapper '__call__' of function object>",
    'type of f.__get__': 'method-wrapper',
    'MethodType f.__get__': False,
    'ismethod f.__get__': False,
    'ismethodwrapper f.__get__': True,
    'isbuiltin f.__get__': False,
    'signature of f.__get__': '(instance, owner=None, /)',
    'help title of f.__get__': 'Help on method wrapper __get__:',
    'repr of f.__get__': "<method-wrapper '__get__' of function object>",
    'type of f.__repr__': 'method-wrapper',
    'MethodType f.__repr__': False,
    'ismethod f.__repr__': False,
    'ismethodwrapper f.__repr__': True,
    'isbuiltin f.__repr__': False,
    'signature of f.__repr__': '()',
    'help title of f.__repr__': 'Help on method wrapper __repr__:',
    'repr of f.__repr__': "<method-wrapper '__repr__' of function object>",
    'type of f.__eq__': 'method-wrapper',
    'MethodType f.__eq__': False,
    'ismethod f.__eq__': False,
    'ismethodwrapper f.__eq__': True,
    'isbuiltin f.__eq__': False,
    'help title of f.__eq__': 'Help on method wrapper __eq__:',
    'repr of f.__eq__': "<method-wrapper '__eq__' of function object>",
    'type of af.__call__': 'method-wrapper',
    'MethodType af.__call__': False,
    'ismethod af.__call__': False,
    'ismethodwrapper af.__call__': True,
    'isbuiltin af.__call__': False,
    'signature of af.__call__': '(*args, **kwargs)',
    'help title of af.__call__': 'Help on method wrapper __call__:',
    'repr of af.__call__': "<method-wrapper '__call__' of function object>",
    'type of gf.__call__': 'method-wrapper',
    'MethodType gf.__call__': False,
    'ismethod gf.__call__': False,
    'ismethodwrapper gf.__call__': True,
    'isbuiltin gf.__call__': False,
    'signature of gf.__call__': '(*args, **kwargs)',
    'help title of gf.__call__': 'Help on method wrapper __call__:',
    'repr of gf.__call__': "<method-wrapper '__call__' of function object>",
    'type of sorted.__call__': 'method-wrapper',
    'MethodType sorted.__call__': False,
    'ismethod sorted.__call__': False,
    'ismethodwrapper sorted.__call__': True,
    'isbuiltin sorted.__call__': False,
    'signature of sorted.__call__': '(*args, **kwargs)',
    'help title of sorted.__call__': 'Help on method wrapper __call__:',
    'repr of sorted.__call__': "<method-wrapper '__call__' of builtin_function_or_method object>",
    'type of len.__repr__': 'method-wrapper',
    'MethodType len.__repr__': False,
    'ismethod len.__repr__': False,
    'ismethodwrapper len.__repr__': True,
    'isbuiltin len.__repr__': False,
    'signature of len.__repr__': '()',
    'help title of len.__repr__': 'Help on method wrapper __repr__:',
    'repr of len.__repr__': "<method-wrapper '__repr__' of builtin_function_or_method object>",
    'type of B.m.__call__': 'method-wrapper',
    'MethodType B.m.__call__': False,
    'ismethod B.m.__call__': False,
    'ismethodwrapper B.m.__call__': True,
    'isbuiltin B.m.__call__': False,
    'signature of B.m.__call__': '(*args, **kwargs)',
    'help title of B.m.__call__': 'Help on method wrapper __call__:',
    'repr of B.m.__call__': "<method-wrapper '__call__' of method object>",
    'type of B.m.__repr__': 'method-wrapper',
    'MethodType B.m.__repr__': False,
    'ismethod B.m.__repr__': False,
    'ismethodwrapper B.m.__repr__': True,
    'isbuiltin B.m.__repr__': False,
    'signature of B.m.__repr__': '()',
    'help title of B.m.__repr__': 'Help on method wrapper __repr__:',
    'repr of B.m.__repr__': "<method-wrapper '__repr__' of method object>",
    'type of D.c.__call__': 'method-wrapper',
    'MethodType D.c.__call__': False,
    'ismethod D.c.__call__': False,
    'ismethodwrapper D.c.__call__': True,
    'isbuiltin D.c.__call__': False,
    'signature of D.c.__call__': '(*args, **kwargs)',
    'help title of D.c.__call__': 'Help on method wrapper __call__:',
    'repr of D.c.__call__': "<method-wrapper '__call__' of method object>",
    'type of D.s.__call__': 'method-wrapper',
    'MethodType D.s.__call__': False,
    'ismethod D.s.__call__': False,
    'ismethodwrapper D.s.__call__': True,
    'isbuiltin D.s.__call__': False,
    'signature of D.s.__call__': '(*args, **kwargs)',
    'help title of D.s.__call__': 'Help on method wrapper __call__:',
    'repr of D.s.__call__': "<method-wrapper '__call__' of function object>",
    "type of 'x'.__add__.__call__": 'method-wrapper',
    "MethodType 'x'.__add__.__call__": False,
    "ismethod 'x'.__add__.__call__": False,
    "ismethodwrapper 'x'.__add__.__call__": True,
    "isbuiltin 'x'.__add__.__call__": False,
    "signature of 'x'.__add__.__call__": '(*args, **kwargs)',
    "help title of 'x'.__add__.__call__": 'Help on method wrapper __call__:',
    "repr of 'x'.__add__.__call__": "<method-wrapper '__call__' of method-wrapper object>",
    'type of (lambda: 0).__call__': 'method-wrapper',
    'MethodType (lambda: 0).__call__': False,
    'ismethod (lambda: 0).__call__': False,
    'ismethodwrapper (lambda: 0).__call__': True,
    'isbuiltin (lambda: 0).__call__': False,
    'signature of (lambda: 0).__call__': '(*args, **kwargs)',
    'help title of (lambda: 0).__call__': 'Help on method wrapper __call__:',
    'repr of (lambda: 0).__call__': "<method-wrapper '__call__' of function object>",
    'type of outer().__call__': 'method-wrapper',
    'MethodType outer().__call__': False,
    'ismethod outer().__call__': False,
    'ismethodwrapper outer().__call__': True,
    'isbuiltin outer().__call__': False,
    'signature of outer().__call__': '(*args, **kwargs)',
    'help title of outer().__call__': 'Help on method wrapper __call__:',
    'repr of outer().__call__': "<method-wrapper '__call__' of function object>",
    'type of int.__add__.__get__(1)': 'method-wrapper',
    'MethodType int.__add__.__get__(1)': False,
    'ismethod int.__add__.__get__(1)': False,
    'ismethodwrapper int.__add__.__get__(1)': True,
    'isbuiltin int.__add__.__get__(1)': False,
    'signature of int.__add__.__get__(1)': '(value, /)',
    'help title of int.__add__.__get__(1)': 'Help on method wrapper __add__:',
    'repr of int.__add__.__get__(1)': "<method-wrapper '__add__' of int object>",
    "type of str.join.__get__('x')": 'builtin_function_or_method',
    "MethodType str.join.__get__('x')": False,
    "ismethod str.join.__get__('x')": False,
    "ismethodwrapper str.join.__get__('x')": False,
    "isbuiltin str.join.__get__('x')": True,
    "signature of str.join.__get__('x')": '(iterable, /)',
    "help title of str.join.__get__('x')": 'Help on built-in function join:',
    "repr of str.join.__get__('x')": '<built-in method join of str object>',
    'type of list.append.__get__([])': 'builtin_function_or_method',
    'MethodType list.append.__get__([])': False,
    'ismethod list.append.__get__([])': False,
    'ismethodwrapper list.append.__get__([])': False,
    'isbuiltin list.append.__get__([])': True,
    'signature of list.append.__get__([])': '(object, /)',
    'help title of list.append.__get__([])': 'Help on built-in function append:',
    'repr of list.append.__get__([])': '<built-in method append of list object>',
    'type of object.__setattr__.__get__(C())': 'method-wrapper',
    'MethodType object.__setattr__.__get__(C())': False,
    'ismethod object.__setattr__.__get__(C())': False,
    'ismethodwrapper object.__setattr__.__get__(C())': True,
    'isbuiltin object.__setattr__.__get__(C())': False,
    'signature of object.__setattr__.__get__(C())': '(name, value, /)',
    'help title of object.__setattr__.__get__(C())': 'Help on method wrapper __setattr__:',
    'repr of object.__setattr__.__get__(C())': "<method-wrapper '__setattr__' of C object>",
    "type of 'x'.join": 'builtin_function_or_method',
    "MethodType 'x'.join": False,
    "ismethod 'x'.join": False,
    "ismethodwrapper 'x'.join": False,
    "isbuiltin 'x'.join": True,
    "signature of 'x'.join": '(iterable, /)',
    "help title of 'x'.join": 'Help on built-in function join:',
    "repr of 'x'.join": '<built-in method join of str object>',
    'type of [].append': 'builtin_function_or_method',
    'MethodType [].append': False,
    'ismethod [].append': False,
    'ismethodwrapper [].append': False,
    'isbuiltin [].append': True,
    'signature of [].append': '(object, /)',
    'help title of [].append': 'Help on built-in function append:',
    'repr of [].append': '<built-in method append of list object>',
    'type of f.__dir__': 'builtin_function_or_method',
    'MethodType f.__dir__': False,
    'ismethod f.__dir__': False,
    'ismethodwrapper f.__dir__': False,
    'isbuiltin f.__dir__': True,
    'signature of f.__dir__': '()',
    'help title of f.__dir__': 'Help on built-in function __dir__:',
    'repr of f.__dir__': '<built-in method __dir__ of function object>',
    'type of B.m': 'method',
    'MethodType B.m': True,
    'ismethod B.m': True,
    'ismethodwrapper B.m': False,
    'isbuiltin B.m': False,
    'signature of B.m': '()',
    'help title of B.m': 'Help on method m:',
    'repr of B.m': '<bound method D.m of <MOD.D object>>',
    'type of D.c': 'method',
    'MethodType D.c': True,
    'ismethod D.c': True,
    'ismethodwrapper D.c': False,
    'isbuiltin D.c': False,
    'signature of D.c': '()',
    'help title of D.c': 'Help on method c:',
    'repr of D.c': "<bound method D.c of <class 'MOD.D'>>",
    'type of D.m.__get__(B)': 'method',
    'MethodType D.m.__get__(B)': True,
    'ismethod D.m.__get__(B)': True,
    'ismethodwrapper D.m.__get__(B)': False,
    'isbuiltin D.m.__get__(B)': False,
    'signature of D.m.__get__(B)': '()',
    'help title of D.m.__get__(B)': 'Help on method m:',
    'repr of D.m.__get__(B)': '<bound method D.m of <MOD.D object>>',
    'type of f': 'function',
    'MethodType f': False,
    'ismethod f': False,
    'ismethodwrapper f': False,
    'isbuiltin f': False,
    'signature of f': '()',
    'help title of f': 'Help on function f:',
    'repr of f': '<function f>',
    'type of len': 'builtin_function_or_method',
    'MethodType len': False,
    'ismethod len': False,
    'ismethodwrapper len': False,
    'isbuiltin len': True,
    'signature of len': '(obj, /)',
    'help title of len': 'Help on built-in function len:',
    'repr of len': '<built-in function len>',
    '__module__ of int.__add__.__get__(1)': 'none',
    "__module__ of str.join.__get__('x')": None,
    '__module__ of list.append.__get__([])': None,
    '__module__ of object.__setattr__.__get__(C())': 'none',
    '__module__ of D.m.__get__(B) is this module': True,
    'getmembers(B, ismethod)': ['__init__', 'c', 'm'],
    "getmembers('x', ismethod)": [],
    'getmembers(f, ismethod)': [],
    "getmembers('x', ismethodwrapper) has __add__": True,
    "help(''.__add__) is test_pydoc's": 'Help on method wrapper __add__:',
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

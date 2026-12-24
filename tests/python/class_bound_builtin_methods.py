"""object.__subclasshook__ is a class method, and a built-in type's method
bound to a class prints and names itself as CPython's does.

CPython's ``object.__subclasshook__`` and ``object.__init_subclass__`` are
class methods: ``vars(object)`` holds a classmethod_descriptor for each, and
read off a class each is a builtin bound to that class.  Grail's
``__subclasshook__`` was an instance method, so ``C.__subclasshook__(int)``
took int as self and raised TypeError, and ``vars(object)`` held a
``classmethod`` around each that could not be called (#3094).

Any built-in type's method bound to a class -- ``C.__init_subclass__``,
``C.mro``, ``dict.fromkeys``, ``int.__new__`` -- printed as a Python bound
method named by its Smalltalk class: ``<bound method Object
class.__init_subclass__ of <class 'C'>>``, ``Behavior.mro``.  CPython prints
``<built-in method mro of type object at 0x...>`` and qualifies it by the
class it is bound to.  A def on a Python metaclass (``K.mm``,
``ABC.register``) was typed builtin_function_or_method; it is a method.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import abc
import enum
import inspect
import re
import sys

r = {}


class C:
    pass


class Meta(type):
    def mm(cls):
        pass


class K(metaclass=Meta):
    pass


class Color(enum.Enum):
    RED = 1


class Sized(abc.ABC):
    @classmethod
    def __subclasshook__(cls, sub):
        return True if sub is int else NotImplemented


class Hooked:
    seen = []

    def __init_subclass__(cls, **kw):
        Hooked.seen.append(cls.__name__)
        super().__init_subclass__(**kw)


class Child(Hooked):
    pass


class D:
    @classmethod
    def cm(cls):
        pass


def outcome(call):
    try:
        return call()
    except Exception as e:
        return type(e).__name__


def here(text):
    """text with this module's name as MOD: it is __main__ when run as a script
    and the module's own name when the test case imports it."""
    return text.replace(__name__, 'MOD')


def shape(obj):
    """repr without the address, which differs from run to run."""
    return here(re.sub(r' at 0x[0-9a-f]+', '', repr(obj)))


SUBCLASSHOOK = vars(object)['__subclasshook__']
INIT_SUBCLASS = vars(object)['__init_subclass__']

# A built-in type's method bound to a class, read every way there is.
BOUND = {
    'C.__subclasshook__': (lambda: C.__subclasshook__, C),
    'object.__subclasshook__': (lambda: object.__subclasshook__, object),
    'abc.ABC.__subclasshook__': (lambda: abc.ABC.__subclasshook__, abc.ABC),
    'K.__subclasshook__': (lambda: K.__subclasshook__, K),
    'C.__init_subclass__': (lambda: C.__init_subclass__, C),
    'object.__init_subclass__': (lambda: object.__init_subclass__, object),
    'Color.__init_subclass__': (lambda: Color.__init_subclass__, Color),
    'C.mro': (lambda: C.mro, C),
    'K.mro': (lambda: K.mro, K),
    'C.__subclasses__': (lambda: C.__subclasses__, C),
    'C.__instancecheck__': (lambda: C.__instancecheck__, C),
    'C.__new__': (lambda: C.__new__, object),
    'int.__new__': (lambda: int.__new__, int),
    'dict.fromkeys': (lambda: dict.fromkeys, dict),
    'int.from_bytes': (lambda: int.from_bytes, int),
    'bytes.fromhex': (lambda: bytes.fromhex, bytes),
    'float.fromhex': (lambda: float.fromhex, float),
    'list.__class_getitem__': (lambda: list.__class_getitem__, list),
    'type.__prepare__': (lambda: type.__prepare__, type),
    "vars(dict)['fromkeys'].__get__(None, dict)": (lambda: vars(dict)['fromkeys'].__get__(None, dict), dict),
    "vars(object)['__subclasshook__'].__get__(None, C)": (lambda: SUBCLASSHOOK.__get__(None, C), C),
    "vars(object)['__init_subclass__'].__get__(None, C)": (lambda: INIT_SUBCLASS.__get__(None, C), C),
}

for name, (read, owner) in BOUND.items():
    obj = outcome(read)
    r['type of ' + name] = type(obj).__name__
    r['repr of ' + name] = shape(obj)
    r['qualname of ' + name] = getattr(obj, '__qualname__', 'none')
    r['__self__ of ' + name + ' is its class'] = getattr(obj, '__self__', None) is owner
    r['isbuiltin ' + name] = inspect.isbuiltin(obj)
    r['ismethod ' + name] = inspect.ismethod(obj)
    r['signature of ' + name] = outcome(lambda: str(inspect.signature(obj)))

# Python defs bound to a class stay methods: a classmethod, a def on a Python
# metaclass, an ABC's own __subclasshook__.
for name, read in (('D.cm', lambda: D.cm), ('K.mm', lambda: K.mm),
                   ('abc.ABC.register', lambda: abc.ABC.register),
                   ('Sized.__subclasshook__', lambda: Sized.__subclasshook__)):
    obj = read()
    r['type of ' + name] = type(obj).__name__
    r['ismethod ' + name] = inspect.ismethod(obj)
    r['isbuiltin ' + name] = inspect.isbuiltin(obj)

# Calling object.__subclasshook__: it declines, for any one argument.
r['C.__subclasshook__(int)'] = outcome(lambda: C.__subclasshook__(int))
r['C.__subclasshook__(1)'] = outcome(lambda: C.__subclasshook__(1))
r['object.__subclasshook__(int)'] = outcome(lambda: object.__subclasshook__(int))
r['int.__subclasshook__(str)'] = outcome(lambda: int.__subclasshook__(str))
r['abc.ABC.__subclasshook__(int)'] = outcome(lambda: abc.ABC.__subclasshook__(int))
r['K.__subclasshook__(int)'] = outcome(lambda: K.__subclasshook__(int))
r['C().__subclasshook__(int)'] = outcome(lambda: C().__subclasshook__(int))
r['C.__subclasshook__()'] = outcome(lambda: C.__subclasshook__())
r['C.__subclasshook__(int, 2)'] = outcome(lambda: C.__subclasshook__(int, 2))
r['super(C, C).__subclasshook__(int)'] = outcome(lambda: super(C, C).__subclasshook__(int))
r['C.__subclasshook__ == C.__subclasshook__'] = C.__subclasshook__ == C.__subclasshook__
r['issubclass(int, C)'] = issubclass(int, C)
r['issubclass(int, Sized)'] = issubclass(int, Sized)
r['issubclass(str, Sized)'] = issubclass(str, Sized)
r['Sized.__subclasshook__(int)'] = Sized.__subclasshook__(int)
r['Sized.__subclasshook__(str)'] = Sized.__subclasshook__(str)
r['Hooked saw Child'] = Hooked.seen
r['C.__init_subclass__()'] = outcome(lambda: C.__init_subclass__())

# vars(object)'s two class methods are classmethod_descriptors.
for name, descr in (('__subclasshook__', SUBCLASSHOOK), ('__init_subclass__', INIT_SUBCLASS)):
    key = "vars(object)['%s']" % name
    r['type of ' + key] = type(descr).__name__
    r['repr of ' + key] = shape(descr)
    r['qualname of ' + key] = descr.__qualname__
    r['__name__ of ' + key] = descr.__name__
    r['__objclass__ of ' + key + ' is object'] = descr.__objclass__ is object
    r['callable ' + key] = callable(descr)
    r['ismethoddescriptor ' + key] = inspect.ismethoddescriptor(descr)
    r[key + '.__get__(1) is bound to int'] = outcome(lambda: descr.__get__(1).__self__ is int)
    r[key + '.__get__(None, int) is bound to int'] = outcome(lambda: descr.__get__(None, int).__self__ is int)
r["vars(object)['__subclasshook__'](C, int)"] = outcome(lambda: SUBCLASSHOOK(C, int))
r["vars(object)['__subclasshook__'](C)"] = outcome(lambda: SUBCLASSHOOK(C))
r["vars(object)['__subclasshook__']()"] = outcome(lambda: SUBCLASSHOOK())
r["vars(object)['__subclasshook__'].__get__(None, C)(int)"] = outcome(lambda: SUBCLASSHOOK.__get__(None, C)(int))
r["vars(object)['__init_subclass__'](C)"] = outcome(lambda: INIT_SUBCLASS(C))
# A classmethod_descriptor's docstring is its type's, as the bound method's is.
# (object's two are #3095's: its tables add the dunders.)
r["vars(dict)['fromkeys'].__doc__ is dict.fromkeys.__doc__'s"] = (
    vars(dict)['fromkeys'].__doc__ == dict.fromkeys.__doc__ is not None)
r["vars(int)['from_bytes'].__doc__ is int.from_bytes.__doc__'s"] = (
    vars(int)['from_bytes'].__doc__ == int.from_bytes.__doc__ is not None)

# What classify_class_attrs, which reads the kind off __dict__, makes of them.
KINDS = {a.name: (a.kind, a.defining_class.__name__) for a in inspect.classify_class_attrs(C)}
for name in ('__subclasshook__', '__init_subclass__', '__new__'):
    r['classify_class_attrs(C) ' + name] = KINDS.get(name)

EXPECTED = {
    'type of C.__subclasshook__': 'builtin_function_or_method',
    'repr of C.__subclasshook__': '<built-in method __subclasshook__ of type object>',
    'qualname of C.__subclasshook__': 'C.__subclasshook__',
    '__self__ of C.__subclasshook__ is its class': True,
    'isbuiltin C.__subclasshook__': True,
    'ismethod C.__subclasshook__': False,
    'signature of C.__subclasshook__': '(object, /)',
    'type of object.__subclasshook__': 'builtin_function_or_method',
    'repr of object.__subclasshook__': '<built-in method __subclasshook__ of type object>',
    'qualname of object.__subclasshook__': 'object.__subclasshook__',
    '__self__ of object.__subclasshook__ is its class': True,
    'isbuiltin object.__subclasshook__': True,
    'ismethod object.__subclasshook__': False,
    'signature of object.__subclasshook__': '(object, /)',
    'type of abc.ABC.__subclasshook__': 'builtin_function_or_method',
    'repr of abc.ABC.__subclasshook__': '<built-in method __subclasshook__ of ABCMeta object>',
    'qualname of abc.ABC.__subclasshook__': 'ABC.__subclasshook__',
    '__self__ of abc.ABC.__subclasshook__ is its class': True,
    'isbuiltin abc.ABC.__subclasshook__': True,
    'ismethod abc.ABC.__subclasshook__': False,
    'signature of abc.ABC.__subclasshook__': '(object, /)',
    'type of K.__subclasshook__': 'builtin_function_or_method',
    'repr of K.__subclasshook__': '<built-in method __subclasshook__ of Meta object>',
    'qualname of K.__subclasshook__': 'K.__subclasshook__',
    '__self__ of K.__subclasshook__ is its class': True,
    'isbuiltin K.__subclasshook__': True,
    'ismethod K.__subclasshook__': False,
    'signature of K.__subclasshook__': '(object, /)',
    'type of C.__init_subclass__': 'builtin_function_or_method',
    'repr of C.__init_subclass__': '<built-in method __init_subclass__ of type object>',
    'qualname of C.__init_subclass__': 'C.__init_subclass__',
    '__self__ of C.__init_subclass__ is its class': True,
    'isbuiltin C.__init_subclass__': True,
    'ismethod C.__init_subclass__': False,
    'signature of C.__init_subclass__': '()',
    'type of object.__init_subclass__': 'builtin_function_or_method',
    'repr of object.__init_subclass__': '<built-in method __init_subclass__ of type object>',
    'qualname of object.__init_subclass__': 'object.__init_subclass__',
    '__self__ of object.__init_subclass__ is its class': True,
    'isbuiltin object.__init_subclass__': True,
    'ismethod object.__init_subclass__': False,
    'signature of object.__init_subclass__': '()',
    'type of Color.__init_subclass__': 'builtin_function_or_method',
    'repr of Color.__init_subclass__': '<built-in method __init_subclass__ of EnumType object>',
    'qualname of Color.__init_subclass__': 'Color.__init_subclass__',
    '__self__ of Color.__init_subclass__ is its class': True,
    'isbuiltin Color.__init_subclass__': True,
    'ismethod Color.__init_subclass__': False,
    'signature of Color.__init_subclass__': '()',
    'type of C.mro': 'builtin_function_or_method',
    'repr of C.mro': '<built-in method mro of type object>',
    'qualname of C.mro': 'C.mro',
    '__self__ of C.mro is its class': True,
    'isbuiltin C.mro': True,
    'ismethod C.mro': False,
    'signature of C.mro': '()',
    'type of K.mro': 'builtin_function_or_method',
    'repr of K.mro': '<built-in method mro of Meta object>',
    'qualname of K.mro': 'K.mro',
    '__self__ of K.mro is its class': True,
    'isbuiltin K.mro': True,
    'ismethod K.mro': False,
    'signature of K.mro': '()',
    'type of C.__subclasses__': 'builtin_function_or_method',
    'repr of C.__subclasses__': '<built-in method __subclasses__ of type object>',
    'qualname of C.__subclasses__': 'C.__subclasses__',
    '__self__ of C.__subclasses__ is its class': True,
    'isbuiltin C.__subclasses__': True,
    'ismethod C.__subclasses__': False,
    'signature of C.__subclasses__': '()',
    'type of C.__instancecheck__': 'builtin_function_or_method',
    'repr of C.__instancecheck__': '<built-in method __instancecheck__ of type object>',
    'qualname of C.__instancecheck__': 'C.__instancecheck__',
    '__self__ of C.__instancecheck__ is its class': True,
    'isbuiltin C.__instancecheck__': True,
    'ismethod C.__instancecheck__': False,
    'signature of C.__instancecheck__': '(instance, /)',
    'type of C.__new__': 'builtin_function_or_method',
    'repr of C.__new__': '<built-in method __new__ of type object>',
    'qualname of C.__new__': 'object.__new__',
    '__self__ of C.__new__ is its class': True,
    'isbuiltin C.__new__': True,
    'ismethod C.__new__': False,
    'signature of C.__new__': '(*args, **kwargs)',
    'type of int.__new__': 'builtin_function_or_method',
    'repr of int.__new__': '<built-in method __new__ of type object>',
    'qualname of int.__new__': 'int.__new__',
    '__self__ of int.__new__ is its class': True,
    'isbuiltin int.__new__': True,
    'ismethod int.__new__': False,
    'signature of int.__new__': '(*args, **kwargs)',
    'type of dict.fromkeys': 'builtin_function_or_method',
    'repr of dict.fromkeys': '<built-in method fromkeys of type object>',
    'qualname of dict.fromkeys': 'dict.fromkeys',
    '__self__ of dict.fromkeys is its class': True,
    'isbuiltin dict.fromkeys': True,
    'ismethod dict.fromkeys': False,
    'signature of dict.fromkeys': '(iterable, value=None, /)',
    'type of int.from_bytes': 'builtin_function_or_method',
    'repr of int.from_bytes': '<built-in method from_bytes of type object>',
    'qualname of int.from_bytes': 'int.from_bytes',
    '__self__ of int.from_bytes is its class': True,
    'isbuiltin int.from_bytes': True,
    'ismethod int.from_bytes': False,
    'signature of int.from_bytes': "(bytes, byteorder='big', *, signed=False)",
    'type of bytes.fromhex': 'builtin_function_or_method',
    'repr of bytes.fromhex': '<built-in method fromhex of type object>',
    'qualname of bytes.fromhex': 'bytes.fromhex',
    '__self__ of bytes.fromhex is its class': True,
    'isbuiltin bytes.fromhex': True,
    'ismethod bytes.fromhex': False,
    'signature of bytes.fromhex': '(string, /)',
    'type of float.fromhex': 'builtin_function_or_method',
    'repr of float.fromhex': '<built-in method fromhex of type object>',
    'qualname of float.fromhex': 'float.fromhex',
    '__self__ of float.fromhex is its class': True,
    'isbuiltin float.fromhex': True,
    'ismethod float.fromhex': False,
    'signature of float.fromhex': '(string, /)',
    'type of list.__class_getitem__': 'builtin_function_or_method',
    'repr of list.__class_getitem__': '<built-in method __class_getitem__ of type object>',
    'qualname of list.__class_getitem__': 'list.__class_getitem__',
    '__self__ of list.__class_getitem__ is its class': True,
    'isbuiltin list.__class_getitem__': True,
    'ismethod list.__class_getitem__': False,
    'signature of list.__class_getitem__': '(object, /)',
    'type of type.__prepare__': 'builtin_function_or_method',
    'repr of type.__prepare__': '<built-in method __prepare__ of type object>',
    'qualname of type.__prepare__': 'type.__prepare__',
    '__self__ of type.__prepare__ is its class': True,
    'isbuiltin type.__prepare__': True,
    'ismethod type.__prepare__': False,
    'signature of type.__prepare__': '(name, bases, /, **kwds)',
    "type of vars(dict)['fromkeys'].__get__(None, dict)": 'builtin_function_or_method',
    "repr of vars(dict)['fromkeys'].__get__(None, dict)": '<built-in method fromkeys of type object>',
    "qualname of vars(dict)['fromkeys'].__get__(None, dict)": 'dict.fromkeys',
    "__self__ of vars(dict)['fromkeys'].__get__(None, dict) is its class": True,
    "isbuiltin vars(dict)['fromkeys'].__get__(None, dict)": True,
    "ismethod vars(dict)['fromkeys'].__get__(None, dict)": False,
    "signature of vars(dict)['fromkeys'].__get__(None, dict)": '(iterable, value=None, /)',
    "type of vars(object)['__subclasshook__'].__get__(None, C)": 'builtin_function_or_method',
    "repr of vars(object)['__subclasshook__'].__get__(None, C)": '<built-in method __subclasshook__ of type object>',
    "qualname of vars(object)['__subclasshook__'].__get__(None, C)": 'C.__subclasshook__',
    "__self__ of vars(object)['__subclasshook__'].__get__(None, C) is its class": True,
    "isbuiltin vars(object)['__subclasshook__'].__get__(None, C)": True,
    "ismethod vars(object)['__subclasshook__'].__get__(None, C)": False,
    "signature of vars(object)['__subclasshook__'].__get__(None, C)": '(object, /)',
    "type of vars(object)['__init_subclass__'].__get__(None, C)": 'builtin_function_or_method',
    "repr of vars(object)['__init_subclass__'].__get__(None, C)": '<built-in method __init_subclass__ of type object>',
    "qualname of vars(object)['__init_subclass__'].__get__(None, C)": 'C.__init_subclass__',
    "__self__ of vars(object)['__init_subclass__'].__get__(None, C) is its class": True,
    "isbuiltin vars(object)['__init_subclass__'].__get__(None, C)": True,
    "ismethod vars(object)['__init_subclass__'].__get__(None, C)": False,
    "signature of vars(object)['__init_subclass__'].__get__(None, C)": '()',
    'type of D.cm': 'method',
    'ismethod D.cm': True,
    'isbuiltin D.cm': False,
    'type of K.mm': 'method',
    'ismethod K.mm': True,
    'isbuiltin K.mm': False,
    'type of abc.ABC.register': 'method',
    'ismethod abc.ABC.register': True,
    'isbuiltin abc.ABC.register': False,
    'type of Sized.__subclasshook__': 'method',
    'ismethod Sized.__subclasshook__': True,
    'isbuiltin Sized.__subclasshook__': False,
    'C.__subclasshook__(int)': NotImplemented,
    'C.__subclasshook__(1)': NotImplemented,
    'object.__subclasshook__(int)': NotImplemented,
    'int.__subclasshook__(str)': NotImplemented,
    'abc.ABC.__subclasshook__(int)': NotImplemented,
    'K.__subclasshook__(int)': NotImplemented,
    'C().__subclasshook__(int)': NotImplemented,
    'C.__subclasshook__()': 'TypeError',
    'C.__subclasshook__(int, 2)': 'TypeError',
    'super(C, C).__subclasshook__(int)': NotImplemented,
    'C.__subclasshook__ == C.__subclasshook__': True,
    'issubclass(int, C)': False,
    'issubclass(int, Sized)': True,
    'issubclass(str, Sized)': False,
    'Sized.__subclasshook__(int)': True,
    'Sized.__subclasshook__(str)': NotImplemented,
    'Hooked saw Child': ['Child'],
    'C.__init_subclass__()': None,
    "type of vars(object)['__subclasshook__']": 'classmethod_descriptor',
    "repr of vars(object)['__subclasshook__']": "<method '__subclasshook__' of 'object' objects>",
    "qualname of vars(object)['__subclasshook__']": 'object.__subclasshook__',
    "__name__ of vars(object)['__subclasshook__']": '__subclasshook__',
    "__objclass__ of vars(object)['__subclasshook__'] is object": True,
    "callable vars(object)['__subclasshook__']": True,
    "ismethoddescriptor vars(object)['__subclasshook__']": True,
    "vars(object)['__subclasshook__'].__get__(1) is bound to int": True,
    "vars(object)['__subclasshook__'].__get__(None, int) is bound to int": True,
    "type of vars(object)['__init_subclass__']": 'classmethod_descriptor',
    "repr of vars(object)['__init_subclass__']": "<method '__init_subclass__' of 'object' objects>",
    "qualname of vars(object)['__init_subclass__']": 'object.__init_subclass__',
    "__name__ of vars(object)['__init_subclass__']": '__init_subclass__',
    "__objclass__ of vars(object)['__init_subclass__'] is object": True,
    "callable vars(object)['__init_subclass__']": True,
    "ismethoddescriptor vars(object)['__init_subclass__']": True,
    "vars(object)['__init_subclass__'].__get__(1) is bound to int": True,
    "vars(object)['__init_subclass__'].__get__(None, int) is bound to int": True,
    "vars(object)['__subclasshook__'](C, int)": NotImplemented,
    "vars(object)['__subclasshook__'](C)": 'TypeError',
    "vars(object)['__subclasshook__']()": 'TypeError',
    "vars(object)['__subclasshook__'].__get__(None, C)(int)": NotImplemented,
    "vars(object)['__init_subclass__'](C)": None,
    "vars(dict)['fromkeys'].__doc__ is dict.fromkeys.__doc__'s": True,
    "vars(int)['from_bytes'].__doc__ is int.from_bytes.__doc__'s": True,
    'classify_class_attrs(C) __subclasshook__': ('class method', 'object'),
    'classify_class_attrs(C) __init_subclass__': ('class method', 'object'),
    'classify_class_attrs(C) __new__': ('static method', 'object'),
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

"""A callable's slots inherited from object are qualified by the type that
defines them, and their signatures come from it.

CPython names a method-wrapper after the type that defines its slot: a
function's ``__eq__`` is ``object.__eq__``, and ``len.__eq__`` is
``builtin_function_or_method.__eq__`` because that type defines its own.  A
built-in method bound to an object is named after the object's type,
inherited or not: ``f.__format__`` is ``function.__format__``.  Either way,
``inspect.signature`` reads the method's own text.

Grail named every one after the receiver's type, and looked the signature up
by that name in a table keyed by the defining type, so ``f.__eq__`` was
``function.__eq__ ()`` and ``f.__format__`` was ``function.__format__ ()``
(#3104).

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import inspect
import sys

r = {}


def f():
    pass


class D:
    def m(self):
        pass


d = D()

OBJECTS = [('f', f), ('len', len), ('d.m', d.m), ('d', d), ('(1)', 1), ("'x'", 'x'), ('[]', [])]
NAMES = ['__eq__', '__ne__', '__lt__', '__hash__', '__repr__', '__str__', '__setattr__',
         '__getattribute__', '__delattr__', '__init__', '__format__', '__reduce_ex__',
         '__sizeof__', '__dir__', '__call__', '__get__', '__subclasshook__']


def signature(w):
    try:
        return str(inspect.signature(w))
    except Exception as e:
        return type(e).__name__


for on, o in OBJECTS:
    for n in NAMES:
        w = getattr(o, n, None)
        # CPython's len has no __get__; Grail's has one until #3105.
        if w is None or (on, n) == ('len', '__get__'):
            continue
        key = '%s.%s' % (on, n)
        r[key + ': type, __qualname__'] = (type(w).__name__, w.__qualname__)
        r[key + ': signature'] = signature(w)


# A built-in method bound to an instance of a subclass is named after the
# subclass, and its signature is the defining type's.
class S(str):
    pass


s = S(':')
for key, w in [("str.join.__get__(S(':'), S)", str.join.__get__(s, S)), ("S(':').join", s.join),
               ("S(':').__format__", s.__format__)]:
    r[key + ': type, __qualname__'] = (type(w).__name__, w.__qualname__)
    r[key + ': signature'] = signature(w)


EXPECTED = {
    'f.__eq__: type, __qualname__': ('method-wrapper', 'object.__eq__'),
    'f.__eq__: signature': '(value, /)',
    'f.__ne__: type, __qualname__': ('method-wrapper', 'object.__ne__'),
    'f.__ne__: signature': '(value, /)',
    'f.__lt__: type, __qualname__': ('method-wrapper', 'object.__lt__'),
    'f.__lt__: signature': '(value, /)',
    'f.__hash__: type, __qualname__': ('method-wrapper', 'object.__hash__'),
    'f.__hash__: signature': '()',
    'f.__repr__: type, __qualname__': ('method-wrapper', 'function.__repr__'),
    'f.__repr__: signature': '()',
    'f.__str__: type, __qualname__': ('method-wrapper', 'object.__str__'),
    'f.__str__: signature': '()',
    'f.__setattr__: type, __qualname__': ('method-wrapper', 'object.__setattr__'),
    'f.__setattr__: signature': '(name, value, /)',
    'f.__getattribute__: type, __qualname__': ('method-wrapper', 'object.__getattribute__'),
    'f.__getattribute__: signature': '(name, /)',
    'f.__delattr__: type, __qualname__': ('method-wrapper', 'object.__delattr__'),
    'f.__delattr__: signature': '(name, /)',
    'f.__init__: type, __qualname__': ('method-wrapper', 'object.__init__'),
    'f.__init__: signature': '(*args, **kwargs)',
    'f.__format__: type, __qualname__': ('builtin_function_or_method', 'function.__format__'),
    'f.__format__: signature': '(format_spec, /)',
    'f.__reduce_ex__: type, __qualname__': ('builtin_function_or_method', 'function.__reduce_ex__'),
    'f.__reduce_ex__: signature': '(protocol, /)',
    'f.__sizeof__: type, __qualname__': ('builtin_function_or_method', 'function.__sizeof__'),
    'f.__sizeof__: signature': '()',
    'f.__dir__: type, __qualname__': ('builtin_function_or_method', 'function.__dir__'),
    'f.__dir__: signature': '()',
    'f.__call__: type, __qualname__': ('method-wrapper', 'function.__call__'),
    'f.__call__: signature': '(*args, **kwargs)',
    'f.__get__: type, __qualname__': ('method-wrapper', 'function.__get__'),
    'f.__get__: signature': '(instance, owner=None, /)',
    'f.__subclasshook__: type, __qualname__': ('builtin_function_or_method', 'function.__subclasshook__'),
    'f.__subclasshook__: signature': '(object, /)',
    'len.__eq__: type, __qualname__': ('method-wrapper', 'builtin_function_or_method.__eq__'),
    'len.__eq__: signature': '(value, /)',
    'len.__ne__: type, __qualname__': ('method-wrapper', 'builtin_function_or_method.__ne__'),
    'len.__ne__: signature': '(value, /)',
    'len.__lt__: type, __qualname__': ('method-wrapper', 'builtin_function_or_method.__lt__'),
    'len.__lt__: signature': '(value, /)',
    'len.__hash__: type, __qualname__': ('method-wrapper', 'builtin_function_or_method.__hash__'),
    'len.__hash__: signature': '()',
    'len.__repr__: type, __qualname__': ('method-wrapper', 'builtin_function_or_method.__repr__'),
    'len.__repr__: signature': '()',
    'len.__str__: type, __qualname__': ('method-wrapper', 'object.__str__'),
    'len.__str__: signature': '()',
    'len.__setattr__: type, __qualname__': ('method-wrapper', 'object.__setattr__'),
    'len.__setattr__: signature': '(name, value, /)',
    'len.__getattribute__: type, __qualname__': ('method-wrapper', 'object.__getattribute__'),
    'len.__getattribute__: signature': '(name, /)',
    'len.__delattr__: type, __qualname__': ('method-wrapper', 'object.__delattr__'),
    'len.__delattr__: signature': '(name, /)',
    'len.__init__: type, __qualname__': ('method-wrapper', 'object.__init__'),
    'len.__init__: signature': '(*args, **kwargs)',
    'len.__format__: type, __qualname__': ('builtin_function_or_method', 'builtin_function_or_method.__format__'),
    'len.__format__: signature': '(format_spec, /)',
    'len.__reduce_ex__: type, __qualname__': ('builtin_function_or_method', 'builtin_function_or_method.__reduce_ex__'),
    'len.__reduce_ex__: signature': '(protocol, /)',
    'len.__sizeof__: type, __qualname__': ('builtin_function_or_method', 'builtin_function_or_method.__sizeof__'),
    'len.__sizeof__: signature': '()',
    'len.__dir__: type, __qualname__': ('builtin_function_or_method', 'builtin_function_or_method.__dir__'),
    'len.__dir__: signature': '()',
    'len.__call__: type, __qualname__': ('method-wrapper', 'builtin_function_or_method.__call__'),
    'len.__call__: signature': '(*args, **kwargs)',
    'len.__subclasshook__: type, __qualname__': ('builtin_function_or_method', 'builtin_function_or_method.__subclasshook__'),
    'len.__subclasshook__: signature': '(object, /)',
    'd.m.__eq__: type, __qualname__': ('method-wrapper', 'method.__eq__'),
    'd.m.__eq__: signature': '(value, /)',
    'd.m.__ne__: type, __qualname__': ('method-wrapper', 'method.__ne__'),
    'd.m.__ne__: signature': '(value, /)',
    'd.m.__lt__: type, __qualname__': ('method-wrapper', 'method.__lt__'),
    'd.m.__lt__: signature': '(value, /)',
    'd.m.__hash__: type, __qualname__': ('method-wrapper', 'method.__hash__'),
    'd.m.__hash__: signature': '()',
    'd.m.__repr__: type, __qualname__': ('method-wrapper', 'method.__repr__'),
    'd.m.__repr__: signature': '()',
    'd.m.__str__: type, __qualname__': ('method-wrapper', 'object.__str__'),
    'd.m.__str__: signature': '()',
    'd.m.__setattr__: type, __qualname__': ('method-wrapper', 'object.__setattr__'),
    'd.m.__setattr__: signature': '(name, value, /)',
    'd.m.__getattribute__: type, __qualname__': ('method-wrapper', 'method.__getattribute__'),
    'd.m.__getattribute__: signature': '(name, /)',
    'd.m.__delattr__: type, __qualname__': ('method-wrapper', 'object.__delattr__'),
    'd.m.__delattr__: signature': '(name, /)',
    'd.m.__init__: type, __qualname__': ('method-wrapper', 'object.__init__'),
    'd.m.__init__: signature': '(*args, **kwargs)',
    'd.m.__format__: type, __qualname__': ('builtin_function_or_method', 'method.__format__'),
    'd.m.__format__: signature': '(format_spec, /)',
    'd.m.__reduce_ex__: type, __qualname__': ('builtin_function_or_method', 'method.__reduce_ex__'),
    'd.m.__reduce_ex__: signature': '(protocol, /)',
    'd.m.__sizeof__: type, __qualname__': ('builtin_function_or_method', 'method.__sizeof__'),
    'd.m.__sizeof__: signature': '()',
    'd.m.__dir__: type, __qualname__': ('builtin_function_or_method', 'method.__dir__'),
    'd.m.__dir__: signature': '()',
    'd.m.__call__: type, __qualname__': ('method-wrapper', 'method.__call__'),
    'd.m.__call__: signature': '(*args, **kwargs)',
    'd.m.__get__: type, __qualname__': ('method-wrapper', 'method.__get__'),
    'd.m.__get__: signature': '(instance, owner=None, /)',
    'd.m.__subclasshook__: type, __qualname__': ('builtin_function_or_method', 'method.__subclasshook__'),
    'd.m.__subclasshook__: signature': '(object, /)',
    'd.__eq__: type, __qualname__': ('method-wrapper', 'object.__eq__'),
    'd.__eq__: signature': '(value, /)',
    'd.__ne__: type, __qualname__': ('method-wrapper', 'object.__ne__'),
    'd.__ne__: signature': '(value, /)',
    'd.__lt__: type, __qualname__': ('method-wrapper', 'object.__lt__'),
    'd.__lt__: signature': '(value, /)',
    'd.__hash__: type, __qualname__': ('method-wrapper', 'object.__hash__'),
    'd.__hash__: signature': '()',
    'd.__repr__: type, __qualname__': ('method-wrapper', 'object.__repr__'),
    'd.__repr__: signature': '()',
    'd.__str__: type, __qualname__': ('method-wrapper', 'object.__str__'),
    'd.__str__: signature': '()',
    'd.__setattr__: type, __qualname__': ('method-wrapper', 'object.__setattr__'),
    'd.__setattr__: signature': '(name, value, /)',
    'd.__getattribute__: type, __qualname__': ('method-wrapper', 'object.__getattribute__'),
    'd.__getattribute__: signature': '(name, /)',
    'd.__delattr__: type, __qualname__': ('method-wrapper', 'object.__delattr__'),
    'd.__delattr__: signature': '(name, /)',
    'd.__init__: type, __qualname__': ('method-wrapper', 'object.__init__'),
    'd.__init__: signature': '(*args, **kwargs)',
    'd.__format__: type, __qualname__': ('builtin_function_or_method', 'D.__format__'),
    'd.__format__: signature': '(format_spec, /)',
    'd.__reduce_ex__: type, __qualname__': ('builtin_function_or_method', 'D.__reduce_ex__'),
    'd.__reduce_ex__: signature': '(protocol, /)',
    'd.__sizeof__: type, __qualname__': ('builtin_function_or_method', 'D.__sizeof__'),
    'd.__sizeof__: signature': '()',
    'd.__dir__: type, __qualname__': ('builtin_function_or_method', 'D.__dir__'),
    'd.__dir__: signature': '()',
    'd.__subclasshook__: type, __qualname__': ('builtin_function_or_method', 'D.__subclasshook__'),
    'd.__subclasshook__: signature': '(object, /)',
    '(1).__eq__: type, __qualname__': ('method-wrapper', 'int.__eq__'),
    '(1).__eq__: signature': '(value, /)',
    '(1).__ne__: type, __qualname__': ('method-wrapper', 'int.__ne__'),
    '(1).__ne__: signature': '(value, /)',
    '(1).__lt__: type, __qualname__': ('method-wrapper', 'int.__lt__'),
    '(1).__lt__: signature': '(value, /)',
    '(1).__hash__: type, __qualname__': ('method-wrapper', 'int.__hash__'),
    '(1).__hash__: signature': '()',
    '(1).__repr__: type, __qualname__': ('method-wrapper', 'int.__repr__'),
    '(1).__repr__: signature': '()',
    '(1).__str__: type, __qualname__': ('method-wrapper', 'object.__str__'),
    '(1).__str__: signature': '()',
    '(1).__setattr__: type, __qualname__': ('method-wrapper', 'object.__setattr__'),
    '(1).__setattr__: signature': '(name, value, /)',
    '(1).__getattribute__: type, __qualname__': ('method-wrapper', 'object.__getattribute__'),
    '(1).__getattribute__: signature': '(name, /)',
    '(1).__delattr__: type, __qualname__': ('method-wrapper', 'object.__delattr__'),
    '(1).__delattr__: signature': '(name, /)',
    '(1).__init__: type, __qualname__': ('method-wrapper', 'object.__init__'),
    '(1).__init__: signature': '(*args, **kwargs)',
    '(1).__format__: type, __qualname__': ('builtin_function_or_method', 'int.__format__'),
    '(1).__format__: signature': '(format_spec, /)',
    '(1).__reduce_ex__: type, __qualname__': ('builtin_function_or_method', 'int.__reduce_ex__'),
    '(1).__reduce_ex__: signature': '(protocol, /)',
    '(1).__sizeof__: type, __qualname__': ('builtin_function_or_method', 'int.__sizeof__'),
    '(1).__sizeof__: signature': '()',
    '(1).__dir__: type, __qualname__': ('builtin_function_or_method', 'int.__dir__'),
    '(1).__dir__: signature': '()',
    '(1).__subclasshook__: type, __qualname__': ('builtin_function_or_method', 'int.__subclasshook__'),
    '(1).__subclasshook__: signature': '(object, /)',
    "'x'.__eq__: type, __qualname__": ('method-wrapper', 'str.__eq__'),
    "'x'.__eq__: signature": '(value, /)',
    "'x'.__ne__: type, __qualname__": ('method-wrapper', 'str.__ne__'),
    "'x'.__ne__: signature": '(value, /)',
    "'x'.__lt__: type, __qualname__": ('method-wrapper', 'str.__lt__'),
    "'x'.__lt__: signature": '(value, /)',
    "'x'.__hash__: type, __qualname__": ('method-wrapper', 'str.__hash__'),
    "'x'.__hash__: signature": '()',
    "'x'.__repr__: type, __qualname__": ('method-wrapper', 'str.__repr__'),
    "'x'.__repr__: signature": '()',
    "'x'.__str__: type, __qualname__": ('method-wrapper', 'str.__str__'),
    "'x'.__str__: signature": '()',
    "'x'.__setattr__: type, __qualname__": ('method-wrapper', 'object.__setattr__'),
    "'x'.__setattr__: signature": '(name, value, /)',
    "'x'.__getattribute__: type, __qualname__": ('method-wrapper', 'object.__getattribute__'),
    "'x'.__getattribute__: signature": '(name, /)',
    "'x'.__delattr__: type, __qualname__": ('method-wrapper', 'object.__delattr__'),
    "'x'.__delattr__: signature": '(name, /)',
    "'x'.__init__: type, __qualname__": ('method-wrapper', 'object.__init__'),
    "'x'.__init__: signature": '(*args, **kwargs)',
    "'x'.__format__: type, __qualname__": ('builtin_function_or_method', 'str.__format__'),
    "'x'.__format__: signature": '(format_spec, /)',
    "'x'.__reduce_ex__: type, __qualname__": ('builtin_function_or_method', 'str.__reduce_ex__'),
    "'x'.__reduce_ex__: signature": '(protocol, /)',
    "'x'.__sizeof__: type, __qualname__": ('builtin_function_or_method', 'str.__sizeof__'),
    "'x'.__sizeof__: signature": '()',
    "'x'.__dir__: type, __qualname__": ('builtin_function_or_method', 'str.__dir__'),
    "'x'.__dir__: signature": '()',
    "'x'.__subclasshook__: type, __qualname__": ('builtin_function_or_method', 'str.__subclasshook__'),
    "'x'.__subclasshook__: signature": '(object, /)',
    '[].__eq__: type, __qualname__': ('method-wrapper', 'list.__eq__'),
    '[].__eq__: signature': '(value, /)',
    '[].__ne__: type, __qualname__': ('method-wrapper', 'list.__ne__'),
    '[].__ne__: signature': '(value, /)',
    '[].__lt__: type, __qualname__': ('method-wrapper', 'list.__lt__'),
    '[].__lt__: signature': '(value, /)',
    '[].__repr__: type, __qualname__': ('method-wrapper', 'list.__repr__'),
    '[].__repr__: signature': '()',
    '[].__str__: type, __qualname__': ('method-wrapper', 'object.__str__'),
    '[].__str__: signature': '()',
    '[].__setattr__: type, __qualname__': ('method-wrapper', 'object.__setattr__'),
    '[].__setattr__: signature': '(name, value, /)',
    '[].__getattribute__: type, __qualname__': ('method-wrapper', 'object.__getattribute__'),
    '[].__getattribute__: signature': '(name, /)',
    '[].__delattr__: type, __qualname__': ('method-wrapper', 'object.__delattr__'),
    '[].__delattr__: signature': '(name, /)',
    '[].__init__: type, __qualname__': ('method-wrapper', 'list.__init__'),
    '[].__init__: signature': '(*args, **kwargs)',
    '[].__format__: type, __qualname__': ('builtin_function_or_method', 'list.__format__'),
    '[].__format__: signature': '(format_spec, /)',
    '[].__reduce_ex__: type, __qualname__': ('builtin_function_or_method', 'list.__reduce_ex__'),
    '[].__reduce_ex__: signature': '(protocol, /)',
    '[].__sizeof__: type, __qualname__': ('builtin_function_or_method', 'list.__sizeof__'),
    '[].__sizeof__: signature': '()',
    '[].__dir__: type, __qualname__': ('builtin_function_or_method', 'list.__dir__'),
    '[].__dir__: signature': '()',
    '[].__subclasshook__: type, __qualname__': ('builtin_function_or_method', 'list.__subclasshook__'),
    '[].__subclasshook__: signature': '(object, /)',
    "str.join.__get__(S(':'), S): type, __qualname__": ('builtin_function_or_method', 'S.join'),
    "str.join.__get__(S(':'), S): signature": '(iterable, /)',
    "S(':').join: type, __qualname__": ('builtin_function_or_method', 'S.join'),
    "S(':').join: signature": '(iterable, /)',
    "S(':').__format__: type, __qualname__": ('builtin_function_or_method', 'S.__format__'),
    "S(':').__format__: signature": '(format_spec, /)',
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

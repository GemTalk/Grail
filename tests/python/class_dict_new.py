"""A built-in type's ``__dict__['__new__']`` is the ``__new__`` a read off the
type answers, and only a type with its own has one (#3118).

CPython's type dict holds the builtin_function_or_method ``T.__new__``
answers, so ``vars(T)['__new__'] is T.__new__``, and a type that leaves
tp_new to its base -- KeyError, AttributeError, the OSError subclasses --
has none: ``KeyError.__new__ is LookupError.__new__``.  Grail's entry was
whatever its method scans found: for list, object and UnicodeError an
INSTANCE (the scans called the class-side constructor as if it were an
accessor), an UnboundMethod naming a Smalltalk class for int and tuple, and
nothing for str, dict and most exceptions.  An exception's ``__new__`` was a
new object on every read, bound to the class read.

pydoc's ``allmethods`` test builds its expectation from ``vars(object)``,
so test_pydoc's test_allmethods failed on the instance.

Classes a Python class statement builds are CONTROLS, kept as they were.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import builtins
import enum
import inspect
import pydoc
import socket
import sys
import types

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


TYPES = sorted({v for v in vars(builtins).values() if isinstance(v, type)},
               key=lambda t: t.__name__)


def owner(t):
    """The name of the class whose __new__ a read off t answers."""
    return getattr(getattr(t.__new__, '__self__', None), '__name__', None)


r['built-ins with their own __new__'] = outcome(
    lambda: [t.__name__ for t in TYPES if '__new__' in vars(t)])
r['built-ins without'] = outcome(
    lambda: [t.__name__ for t in TYPES if '__new__' not in vars(t)])
r['the entry is what a read answers'] = outcome(
    lambda: [t.__name__ for t in TYPES
             if '__new__' in vars(t) and vars(t)['__new__'] is not t.__new__])
r['a read is one object'] = outcome(
    lambda: [t.__name__ for t in TYPES if t.__new__ is not t.__new__])
r['no instance in the dict'] = outcome(lambda: [
    type(vars(t)['__new__']).__name__ for t in (list, object, UnicodeError, int, tuple, str, dict)])

r['an exception without its own reads its base\'s'] = outcome(lambda: [
    KeyError.__new__ is LookupError.__new__,
    FileNotFoundError.__new__ is OSError.__new__,
    AttributeError.__new__ is Exception.__new__,
    ExceptionGroup.__new__ is BaseExceptionGroup.__new__,
    owner(KeyError), owner(ConnectionResetError), owner(ValueError),
    ValueError.__new__ is not Exception.__new__,
])


class E(ValueError):
    pass


class F(KeyError):
    pass


class G(KeyError):
    def __new__(cls, *args):
        return super().__new__(cls, *args)


r['a Python exception class'] = outcome(lambda: [
    E.__new__ is ValueError.__new__, '__new__' in vars(E),
    F.__new__ is LookupError.__new__, '__new__' in vars(F),
    type(vars(G)['__new__']).__name__, type(G('k')).__name__,
    type(F('k')).__name__, F('k').args,
])

r['classify_class_attrs'] = outcome(lambda: [
    [(a.kind, a.defining_class.__name__) for a in inspect.classify_class_attrs(c)
     if a.name == '__new__']
    for c in (object, int, KeyError, dict)])


def allmethods_matches_vars_object():
    class TestClass(object):
        def method_returning_true(self):
            return True
    expected = dict(vars(object))
    expected['method_returning_true'] = TestClass.method_returning_true
    del expected['__doc__']
    del expected['__class__']
    expected['__subclasshook__'] = TestClass.__subclasshook__
    expected['__init_subclass__'] = TestClass.__init_subclass__
    methods = pydoc.allmethods(TestClass)
    return sorted(k for k in set(methods) | set(expected)
                  if methods.get(k) != expected.get(k))


r['pydoc.allmethods agrees with vars(object)'] = outcome(allmethods_matches_vars_object)

r['an enum class holds the read'] = outcome(lambda: [
    '__new__' in vars(enum.IntFlag), '__new__' in vars(enum.StrEnum),
    vars(socket.AddressFamily)['__new__'] is socket.AddressFamily.__new__,
    vars(enum.Flag)['__new__'] is enum.Flag.__new__,
])

r['DynamicClassAttribute reads object\'s'] = outcome(lambda: [
    types.DynamicClassAttribute.__new__ is object.__new__,
    '__new__' in vars(types.DynamicClassAttribute),
    type(types.DynamicClassAttribute.__new__(types.DynamicClassAttribute)).__name__,
])


class P:
    pass


class Q:
    def __new__(cls):
        return super().__new__(cls)


class I(int):
    pass


class S(str):
    pass


r['Python classes, unchanged'] = outcome(lambda: [
    '__new__' in vars(P), P.__new__ is object.__new__,
    type(vars(Q)['__new__']).__name__, type(Q()).__name__,
    '__new__' in vars(S), S.__new__ is str.__new__, I.__new__ is int.__new__, I(7) + 1,
])

EXPECTED = {
    "DynamicClassAttribute reads object's": [True, False, 'DynamicClassAttribute'],
    'Python classes, unchanged': [False, True, 'staticmethod', 'Q', False, True, True, 8],
    'a Python exception class': [True, False, True, False, 'staticmethod', 'G', 'F', ('k',)],
    'a read is one object': [],
    'an enum class holds the read': [True, True, True, True],
    "an exception without its own reads its base's": [True, True, True, True, 'LookupError', 'OSError', 'ValueError', True],
    'built-ins with their own __new__': ['ArithmeticError', 'AssertionError', 'BaseException', 'BaseExceptionGroup', 'BufferError', 'BytesWarning', 'DeprecationWarning', 'EOFError', 'EncodingWarning', 'Exception', 'FloatingPointError', 'FutureWarning', 'GeneratorExit', 'ImportWarning', 'IndexError', 'KeyboardInterrupt', 'LookupError', 'MemoryError', 'NotImplementedError', 'OSError', 'OverflowError', 'PendingDeprecationWarning', 'PythonFinalizationError', 'RecursionError', 'ReferenceError', 'ResourceWarning', 'RuntimeError', 'RuntimeWarning', 'StopAsyncIteration', 'SyntaxWarning', 'SystemError', 'TypeError', 'UnicodeDecodeError', 'UnicodeEncodeError', 'UnicodeError', 'UnicodeTranslateError', 'UnicodeWarning', 'UserWarning', 'ValueError', 'Warning', 'ZeroDivisionError', 'bool', 'bytearray', 'bytes', 'classmethod', 'complex', 'dict', 'enumerate', 'filter', 'float', 'frozenset', 'int', 'list', 'map', 'memoryview', 'object', 'property', 'range', 'reversed', 'set', 'slice', 'staticmethod', 'str', 'super', 'tuple', 'type', 'zip'],
    'built-ins without': ['AttributeError', 'BlockingIOError', 'BrokenPipeError', 'BuiltinImporter', 'ChildProcessError', 'ConnectionAbortedError', 'ConnectionError', 'ConnectionRefusedError', 'ConnectionResetError', 'ExceptionGroup', 'FileExistsError', 'FileNotFoundError', 'ImportError', 'IndentationError', 'InterruptedError', 'IsADirectoryError', 'KeyError', 'ModuleNotFoundError', 'NameError', 'NotADirectoryError', 'PermissionError', 'ProcessLookupError', 'StopIteration', 'SyntaxError', 'SystemExit', 'TabError', 'TimeoutError', 'UnboundLocalError', '_IncompleteInputError'],
    'classify_class_attrs': [[('static method', 'object')], [('static method', 'int')], [('static method', 'LookupError')], [('static method', 'dict')]],
    'no instance in the dict': ['builtin_function_or_method', 'builtin_function_or_method', 'builtin_function_or_method', 'builtin_function_or_method', 'builtin_function_or_method', 'builtin_function_or_method', 'builtin_function_or_method'],
    'pydoc.allmethods agrees with vars(object)': [],
    'the entry is what a read answers': [],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)

"""A built-in method's __module__ is what CPython's type for it answers.

A method descriptor or slot wrapper (``str.upper``, ``object.__init__``) and a
method-wrapper (``'x'.__add__``) have no __module__ in CPython, and a
builtin_function_or_method bound to anything but a module (``'x'.join``,
``[].append``, ``dict.fromkeys``) answers None.  Grail answered 'builtins' for
the first two kinds, and the receiver class's module for the others, which for
a kernel class was its Smalltalk name: ``'x'.join.__module__`` was 'Unicode7'
and ``[].append.__module__`` 'OrderedCollection'.  So ``help(str.upper)`` read
"Help on method descriptor upper in module builtins:", and functools.wraps
copied those names onto a wrapper.

Module functions and functions written in Python keep their module.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import functools
import inspect
import math
import pickle
import pydoc
import sys

r = {}


def outcome(call):
    try:
        return call()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class C:
    def m(self):
        pass

    @classmethod
    def c(cls):
        pass

    @staticmethod
    def s():
        pass


class S(str):
    pass


class L(list):
    pass


OBJECTS = {
    # method descriptors
    'str.upper': lambda: str.upper,
    'list.count': lambda: list.count,
    'dict.pop': lambda: dict.pop,
    'a str subclass reads str.upper': lambda: S.upper,
    'a class reads object.__dir__': lambda: C.__dir__,
    # slot wrappers
    'object.__init__': lambda: object.__init__,
    'int.__add__': lambda: int.__add__,
    'a class reads object.__init__': lambda: C.__init__,
    # method-wrappers
    "'x'.__add__": lambda: 'x'.__add__,
    'an instance reads object.__init__': lambda: C().__init__,
    'an instance reads object.__eq__': lambda: C().__eq__,
    # builtin_function_or_method, bound to an object or a type
    "'x'.join": lambda: 'x'.join,
    '[].append': lambda: [].append,
    '{}.pop': lambda: {}.pop,
    '(1).bit_length': lambda: (1).bit_length,
    'object().__reduce_ex__': lambda: object().__reduce_ex__,
    'an instance reads object.__dir__': lambda: C().__dir__,
    "a str subclass instance's upper": lambda: S('a').upper,
    "a list subclass instance's append": lambda: L().append,
    'dict.fromkeys': lambda: dict.fromkeys,
    'int.from_bytes': lambda: int.from_bytes,
    'str.__new__': lambda: str.__new__,
    'object.__new__': lambda: object.__new__,
    "a str subclass's __new__": lambda: S.__new__,
    'object.__init_subclass__': lambda: object.__init_subclass__,
}

for name, get in OBJECTS.items():
    r['__module__ of ' + name] = outcome(lambda: get().__module__)

# Module functions and Python functions keep their module.
r['__module__ of len'] = outcome(lambda: len.__module__)
r['__module__ of math.sin'] = outcome(lambda: math.sin.__module__)
r['a def read off its class is in this module'] = outcome(
    lambda: C.m.__module__ == __name__)
r['a bound def is in this module'] = outcome(lambda: C().m.__module__ == __name__)
r['a classmethod is in this module'] = outcome(lambda: C.c.__module__ == __name__)
r['a staticmethod is in this module'] = outcome(lambda: C.s.__module__ == __name__)

# What reads it.
r['hasattr of a method descriptor'] = outcome(lambda: hasattr(str.upper, '__module__'))
r['hasattr of a bound builtin'] = outcome(lambda: hasattr('x'.join, '__module__'))
r["getattr's default for a slot wrapper"] = outcome(
    lambda: getattr(object.__init__, '__module__', 'default'))
r["getattr's default for a method-wrapper"] = outcome(
    lambda: getattr('x'.__add__, '__module__', 'default'))


def wrapped_module(target):
    def wrapper(*args, **kwargs):
        return target(*args, **kwargs)
    wrapper = functools.wraps(target)(wrapper)
    return 'own' if wrapper.__module__ == __name__ else wrapper.__module__


r['functools.wraps of a method descriptor keeps the own module'] = outcome(
    lambda: wrapped_module(str.upper))
r['functools.wraps of a bound builtin copies None'] = outcome(
    lambda: wrapped_module('x'.join))
r['functools.wraps of a module function copies its module'] = outcome(
    lambda: wrapped_module(math.sin))
r['inspect.getmodule of a method descriptor'] = outcome(
    lambda: inspect.getmodule(str.upper))
r['inspect.getmodule of a bound builtin'] = outcome(
    lambda: inspect.getmodule([].append))
r['inspect.getmodule of len'] = outcome(lambda: inspect.getmodule(len).__name__)
r['__globals__ of a method descriptor'] = outcome(lambda: type(str.upper.__globals__))
r['__globals__ of a bound builtin'] = outcome(lambda: type('x'.join.__globals__))


def round_trips(obj):
    return [pickle.loads(pickle.dumps(obj, proto)) == obj for proto in (0, 2, 4)]


for name in ('str.upper', 'list.count', 'object.__init__', 'int.__add__',
             'dict.fromkeys', 'str.__new__'):
    r['pickle round-trips ' + name] = outcome(
        lambda: round_trips(OBJECTS[name]()))


def help_title(obj):
    return pydoc.render_doc(obj, 'Help on %s:', renderer=pydoc.plaintext).splitlines()[0]


r['help title of a method descriptor'] = outcome(lambda: help_title(str.upper))
r['help title of a slot wrapper'] = outcome(lambda: help_title(object.__init__))
r['help title of a bound builtin'] = outcome(lambda: help_title([].append))
r['help title of a module function'] = outcome(lambda: help_title(math.sin))

EXPECTED = {
    '__module__ of str.upper': "AttributeError: 'method_descriptor' object has no attribute '__module__'",
    '__module__ of list.count': "AttributeError: 'method_descriptor' object has no attribute '__module__'",
    '__module__ of dict.pop': "AttributeError: 'method_descriptor' object has no attribute '__module__'",
    '__module__ of a str subclass reads str.upper': "AttributeError: 'method_descriptor' object has no attribute '__module__'",
    '__module__ of a class reads object.__dir__': "AttributeError: 'method_descriptor' object has no attribute '__module__'",
    '__module__ of object.__init__': "AttributeError: 'wrapper_descriptor' object has no attribute '__module__'",
    '__module__ of int.__add__': "AttributeError: 'wrapper_descriptor' object has no attribute '__module__'",
    '__module__ of a class reads object.__init__': "AttributeError: 'wrapper_descriptor' object has no attribute '__module__'",
    "__module__ of 'x'.__add__": "AttributeError: 'method-wrapper' object has no attribute '__module__'",
    '__module__ of an instance reads object.__init__': "AttributeError: 'method-wrapper' object has no attribute '__module__'",
    '__module__ of an instance reads object.__eq__': "AttributeError: 'method-wrapper' object has no attribute '__module__'",
    "__module__ of 'x'.join": None,
    '__module__ of [].append': None,
    '__module__ of {}.pop': None,
    '__module__ of (1).bit_length': None,
    '__module__ of object().__reduce_ex__': None,
    '__module__ of an instance reads object.__dir__': None,
    "__module__ of a str subclass instance's upper": None,
    "__module__ of a list subclass instance's append": None,
    '__module__ of dict.fromkeys': None,
    '__module__ of int.from_bytes': None,
    '__module__ of str.__new__': None,
    '__module__ of object.__new__': None,
    "__module__ of a str subclass's __new__": None,
    '__module__ of object.__init_subclass__': None,
    '__module__ of len': 'builtins',
    '__module__ of math.sin': 'math',
    'a def read off its class is in this module': True,
    'a bound def is in this module': True,
    'a classmethod is in this module': True,
    'a staticmethod is in this module': True,
    'hasattr of a method descriptor': False,
    'hasattr of a bound builtin': True,
    "getattr's default for a slot wrapper": 'default',
    "getattr's default for a method-wrapper": 'default',
    'functools.wraps of a method descriptor keeps the own module': 'own',
    'functools.wraps of a bound builtin copies None': None,
    'functools.wraps of a module function copies its module': 'math',
    'inspect.getmodule of a method descriptor': None,
    'inspect.getmodule of a bound builtin': None,
    'inspect.getmodule of len': 'builtins',
    '__globals__ of a method descriptor': "AttributeError: 'method_descriptor' object has no attribute '__globals__'",
    '__globals__ of a bound builtin': "AttributeError: 'builtin_function_or_method' object has no attribute '__globals__'",
    'pickle round-trips str.upper': [True, True, True],
    'pickle round-trips list.count': [True, True, True],
    'pickle round-trips object.__init__': [True, True, True],
    'pickle round-trips int.__add__': [True, True, True],
    'pickle round-trips dict.fromkeys': [True, True, True],
    'pickle round-trips str.__new__': [True, True, True],
    'help title of a method descriptor': 'Help on method descriptor upper:',
    'help title of a slot wrapper': 'Help on method descriptor __init__:',
    'help title of a bound builtin': 'Help on built-in function append:',
    'help title of a module function': 'Help on built-in function sin in module math:',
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

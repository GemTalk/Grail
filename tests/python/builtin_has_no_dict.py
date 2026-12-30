"""A built-in function has no __dict__, and so takes no attribute (#3623).

CPython gives a __dict__ to a function, and lets a method answer its
function's.  A built-in function or method, a slot wrapper, a method
descriptor and a method-wrapper have none: reading __dict__ raises
AttributeError, and so does storing or deleting any name.

Each check pairs a callable with what CPython answers.
"""
import enum
import functools
import html
import math
import os
import time
import warnings


class C:
    def m(self):
        pass

    @classmethod
    def c(cls):
        pass

    @staticmethod
    def s():
        pass


class L(list):
    def q(self):
        pass


def f():
    pass


def value(check, *args):
    try:
        return check(*args)
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


def dict_facts(o):
    """Whether hasattr() finds __dict__, and whether dir() names it."""
    return hasattr(o, '__dict__'), '__dict__' in dir(o)


NO_DICT = (False, False)

WITHOUT = {
    'len': len,
    'print': print,
    'isinstance': isinstance,
    '__import__': __import__,
    'math.sin': math.sin,
    'os.getcwd': os.getcwd,
    'os.fspath': os.fspath,
    'time.time': time.time,
    'functools.reduce': functools.reduce,
    '[].append': [].append,
    'list.append': list.append,
    'L().append': L().append,
    "''.join": ''.join,
    'dict.fromkeys': dict.fromkeys,
    'str.maketrans': str.maketrans,
    '(1).__add__': (1).__add__,
    'int.__add__': int.__add__,
    'object.__repr__': object.__repr__,
    'type.mro': type.mro,
}

# Python functions in CPython; Grail writes some of them in Smalltalk.
WITH = {
    'f': f,
    'C.m': C.m,
    'C().m': C().m,
    'C.c': C.c,
    'C.s': C.s,
    'L().q': L().q,
    'os.makedirs': os.makedirs,
    'os.fsencode': os.fsencode,
    'os.path.join': os.path.join,
    'os.path.abspath': os.path.abspath,
    'functools.wraps': functools.wraps,
    'functools.lru_cache': functools.lru_cache,
    'enum.unique': enum.unique,
    'html.escape': html.escape,
    'warnings.simplefilter': warnings.simplefilter,
}


def set_name(o, name):
    setattr(o, name, 'v')
    return 'stored'


def del_name(o, name):
    delattr(o, name)
    return 'deleted'


def set_and_read(o):
    o.b3623 = 7
    try:
        return o.b3623, o.__dict__.get('b3623')
    finally:
        del o.b3623


CHECKS = {}
for _n, _o in WITHOUT.items():
    CHECKS['facts ' + _n] = (dict_facts, (_o,), NO_DICT)
for _n, _o in WITH.items():
    CHECKS['has one ' + _n] = (hasattr, (_o, '__dict__'), True)

CHECKS.update({
    'read len': (
        getattr, (len, '__dict__'),
        "AttributeError: 'builtin_function_or_method' object has no attribute '__dict__'"),
    'read list.append': (
        getattr, (list.append, '__dict__'),
        "AttributeError: 'method_descriptor' object has no attribute '__dict__'"),
    'read int.__add__': (
        getattr, (int.__add__, '__dict__'),
        "AttributeError: 'wrapper_descriptor' object has no attribute '__dict__'"),
    'set len.zz': (
        set_name, (len, 'zz'),
        "AttributeError: 'builtin_function_or_method' object has no attribute 'zz' "
        "and no __dict__ for setting new attributes"),
    'set list.append.zz': (
        set_name, (list.append, 'zz'),
        "AttributeError: 'method_descriptor' object has no attribute 'zz' "
        "and no __dict__ for setting new attributes"),
    'set [].append.zz': (
        set_name, ([].append, 'zz'),
        "AttributeError: 'builtin_function_or_method' object has no attribute 'zz' "
        "and no __dict__ for setting new attributes"),
    'del len.zz': (
        del_name, (len, 'zz'),
        "AttributeError: 'builtin_function_or_method' object has no attribute 'zz' "
        "and no __dict__ for setting new attributes"),
    'set len.__name__': (
        set_name, (len, '__name__'),
        "AttributeError: attribute '__name__' of 'builtin_function_or_method' "
        "objects is not writable"),
    'nothing left behind': (hasattr, (len, 'zz'), False),
    'store on a function': (set_and_read, (f,), (7, 7)),
    'store on os.makedirs': (set_and_read, (os.makedirs,), (7, 7)),
    'store on os.path.join': (set_and_read, (os.path.join,), (7, 7)),
})

RESULTS = {}
for _n, (_check, _args, _want) in CHECKS.items():
    _got = value(_check, *_args)
    RESULTS[_n] = (_got == _want) or ('got: ' + ascii(_got)[:200] + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', name, '' if got is True else got)

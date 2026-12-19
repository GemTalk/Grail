"""An implicit special-method call looks the method up on the TYPE.

CPython finds the method behind bytes(x), len hints, sys.getsizeof, dir(),
round(), math.floor/ceil/trunc, complex(), a dict subclass's __missing__ and
the with statement with _PyObject_LookupSpecial.  That lookup skips the
instance's __getattribute__ and __getattr__ and applies the descriptor
protocol to what it finds, so a descriptor's __get__ runs and what it raises
propagates.  test_descr's test_special_method_lookup checks all three cases
for sixteen methods.

Grail read several of these as attributes of the instance, which ran its
__getattribute__.  Others sent the compiled object default and never saw a
method stored on the class after it was built, or saw it without calling a
descriptor's __get__.

Every expectation was measured against CPython 3.14.
"""

import math
import sys

RESULTS = {}


def check(name, fn, want):
    got = outcome(fn)
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return type(e).__name__


def run_context(manager):
    with manager:
        pass


def iden(self):
    return self


def hello(self):
    return b"hello"


def empty_seq(self):
    return []


def zero(self):
    return 0


def complex_num(self):
    return 1j


def stop(self):
    raise StopIteration


def return_true(self, thing=None):
    return True


def do_isinstance(obj):
    return isinstance(int, obj)


def do_issubclass(obj):
    return issubclass(int, obj)


def do_dict_missing(checker):
    class DictSub(checker.__class__, dict):
        pass
    return DictSub()["hi"]


def some_number(self_, key):
    return 4


def swallow(*args):
    pass


def format_impl(self, spec):
    return "hello"


SPECIALS = [
    ("__bytes__", bytes, hello, set(), {}),
    ("__reversed__", reversed, empty_seq, set(), {}),
    ("__length_hint__", list, zero, set(), {"__iter__": iden, "__next__": stop}),
    ("__sizeof__", sys.getsizeof, zero, set(), {}),
    ("__instancecheck__", do_isinstance, return_true, set(), {}),
    ("__missing__", do_dict_missing, some_number, {"__class__"}, {}),
    ("__subclasscheck__", do_issubclass, return_true, {"__bases__"}, {}),
    ("__enter__", run_context, iden, set(), {"__exit__": swallow}),
    ("__exit__", run_context, swallow, set(), {"__enter__": iden}),
    ("__complex__", complex, complex_num, set(), {}),
    ("__format__", format, format_impl, set(), {}),
    ("__floor__", math.floor, zero, set(), {}),
    ("__trunc__", math.trunc, zero, set(), {}),
    ("__ceil__", math.ceil, zero, set(), {}),
    ("__dir__", dir, empty_seq, set(), {}),
    ("__round__", round, zero, set(), {}),
]

ok = set()
record = []


class Checker(object):
    def __getattr__(self, attr):
        raise AssertionError("__getattr__ called with {0}".format(attr))

    def __getattribute__(self, attr):
        if attr not in ok:
            raise AssertionError("__getattribute__ called with {0}".format(attr))
        return object.__getattribute__(self, attr)


class SpecialDescr(object):
    def __init__(self, impl):
        self.impl = impl

    def __get__(self, obj, owner):
        record.append(1)
        return self.impl.__get__(obj, owner)


class MyException(Exception):
    pass


class ErrDescr(object):
    def __get__(self, obj, owner):
        raise MyException


def three_ways(name, runner, meth_impl, okset, env):
    """(plain function, descriptor and whether its __get__ ran, raising descriptor)"""
    global ok, record
    ok = okset
    answers = []
    for kind in ('plain', 'descr', 'err'):
        class X(Checker):
            pass
        for attr, obj in env.items():
            setattr(X, attr, obj)
        record = []
        value = {'plain': meth_impl, 'descr': SpecialDescr(meth_impl), 'err': ErrDescr()}[kind]
        setattr(X, name, value)
        try:
            runner(X())
            got = 'ok'
        except BaseException as e:
            got = type(e).__name__
        answers.append((got, record) if kind == 'descr' else got)
    return tuple(answers)


for _name, _runner, _impl, _ok, _env in SPECIALS:
    check(_name + ' is looked up on the type',
          lambda n=_name, r=_runner, i=_impl, o=_ok, e=_env: three_ways(n, r, i, o, e),
          ('ok', ('ok', [1]), 'MyException'))


# A class attribute of None outranks the compiled method of a built-in base:
# ``__floor__ = None'' in a float subclass blocks float's own (test_math).
class FloorIsNone(float):
    __floor__ = None


class CeilIsNone(float):
    __ceil__ = None


check('__floor__ = None blocks float.__floor__', lambda: math.floor(FloorIsNone(3.5)), 'TypeError')
check('__ceil__ = None blocks float.__ceil__', lambda: math.ceil(CeilIsNone(3.5)), 'TypeError')


# An instance attribute is not the type's method.
class Plain:
    pass


def instance_floor():
    p = Plain()
    p.__floor__ = lambda: 7
    return math.floor(p)


check('an instance __floor__ is ignored', instance_floor, 'TypeError')


# round(x, None) calls a class-attribute __round__ with no argument.
class Rounds:
    pass


Rounds.__round__ = lambda self, *args: ('round', args)
check('round(x) reaches a class attribute', lambda: round(Rounds()), ('round', ()))
check('round(x, None) passes no argument', lambda: round(Rounds(), None), ('round', ()))
check('round(x, 2) passes ndigits', lambda: round(Rounds(), 2), ('round', (2,)))


# A class's own attributes are not its type's: dir() and sys.getsizeof() of a
# class are type's, whatever the class holds under the name.
class HoldsDir:
    pass


HoldsDir.__dir__ = lambda self: ['only']
check('dir() of an instance uses the class attribute', lambda: dir(HoldsDir()), ['only'])
check('dir() of the class does not', lambda: 'only' in dir(HoldsDir), False)


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)

"""The numbers ABCs are instances of abc.ABCMeta, as CPython's are.

CPython's numbers.py declares ``class Number(metaclass=ABCMeta)``, so
``type(numbers.Number)`` is ABCMeta for the whole tower, and for any class
built on it, fractions.Fraction among them.  Grail writes the tower in
Smalltalk and reported ``type`` (#3181), so code that recognises an ABC by
its metaclass did not see these.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import abc
import copy
import fractions
import inspect
import numbers
import sys

TOWER = (numbers.Number, numbers.Complex, numbers.Real, numbers.Rational,
         numbers.Integral)


def type_of_each_abc():
    return [type(c).__name__ for c in TOWER]


def isinstance_abcmeta():
    return [isinstance(c, abc.ABCMeta) for c in TOWER]


def dunder_class():
    return [c.__class__ is abc.ABCMeta for c in TOWER]


def subclasses_inherit_it():
    class MyReal(numbers.Real):
        pass
    return [type(fractions.Fraction) is abc.ABCMeta, type(MyReal) is abc.ABCMeta]


def getmro_of_the_metaclass():
    return [c.__name__ for c in inspect.getmro(type(numbers.Number))]


def a_more_derived_keyword_wins():
    class M(abc.ABCMeta):
        pass

    class X(numbers.Number, metaclass=M):
        pass
    return [type(X) is M, isinstance(X, abc.ABCMeta)]


def register_still_works():
    class N:
        pass
    numbers.Number.register(N)
    return [isinstance(N(), numbers.Number), issubclass(N, numbers.Complex)]


def builtins_still_classified():
    return [isinstance(1, numbers.Integral), isinstance(1.5, numbers.Real),
            isinstance(1j, numbers.Complex), isinstance(1.5, numbers.Rational),
            isinstance(fractions.Fraction(1, 2), numbers.Rational)]


def abstract_instantiation():
    out = []
    for c in (numbers.Number, numbers.Complex):
        try:
            c()
            out.append('built')
        except TypeError:
            out.append('TypeError')
    return out


def copy_keeps_the_class():
    return [copy.copy(numbers.Integral) is numbers.Integral,
            copy.deepcopy(numbers.Real) is numbers.Real]


def _results():
    out = {}
    checks = {
        'type_of_each_abc': type_of_each_abc,
        'isinstance_abcmeta': isinstance_abcmeta,
        'dunder_class': dunder_class,
        'subclasses_inherit_it': subclasses_inherit_it,
        'getmro_of_the_metaclass': getmro_of_the_metaclass,
        'a_more_derived_keyword_wins': a_more_derived_keyword_wins,
        'register_still_works': register_still_works,
        'builtins_still_classified': builtins_still_classified,
        'abstract_instantiation': abstract_instantiation,
        'copy_keeps_the_class': copy_keeps_the_class,
    }
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'type_of_each_abc': ['ABCMeta', 'ABCMeta', 'ABCMeta', 'ABCMeta', 'ABCMeta'],
    'isinstance_abcmeta': [True, True, True, True, True],
    'dunder_class': [True, True, True, True, True],
    'subclasses_inherit_it': [True, True],
    'getmro_of_the_metaclass': ['ABCMeta', 'type', 'object'],
    'a_more_derived_keyword_wins': [True, True],
    'register_still_works': [True, False],
    'builtins_still_classified': [True, True, True, False, True],
    'abstract_instantiation': ['built', 'TypeError'],
    'copy_keeps_the_class': [True, True],
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

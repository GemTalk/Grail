"""Fixture: what counts as a number, by isinstance() and issubclass().

A class is a virtual subclass of a numbers ABC when that ABC, or one below it,
registered the class or one it inherits from.  Grail looked for the ABCs below
by scanning every class in the image, which made ``isinstance(1.5,
numbers.Rational)'' take 7 ms, and missed any ABC written in Python: what
``class MyRational(numbers.Rational)'' registered was no numbers.Rational.

Four more things were wrong.  A subclass of float was no numbers.Real.  A class
that has a registered one as its second base did not count, nor did one
registered with an ABC that is itself registered.  And register() answered the
ABC, so used as a decorator it replaced the class.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import abc
import decimal
import fractions
import functools
import numbers
import sys

r = {}

ABCS = (numbers.Number, numbers.Complex, numbers.Real, numbers.Rational,
        numbers.Integral)


def outcome(thunk):
    try:
        return thunk()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


def by_instance(obj):
    """The ABCs obj is an instance of, a letter each: Q is Rational."""
    return ''.join(i for i, a in zip('NCRQI', ABCS) if isinstance(obj, a))


def by_class(cls):
    return ''.join(i for i, a in zip('NCRQI', ABCS) if issubclass(cls, a))


class Plain:
    pass


class MyInt(int):
    pass


class MyFloat(float):
    pass


class MyComplex(complex):
    pass


class MyFraction(fractions.Fraction):
    pass


r['instances'] = [
    by_instance(x)
    for x in (1, 10 ** 30, True, 1.5, float('nan'), 1j, fractions.Fraction(1, 2),
              decimal.Decimal(1), MyInt(1), MyFloat(1), MyComplex(1),
              MyFraction(1, 2), 'a', b'a', None, [], {}, Plain(), int,
              numbers.Integral, len)]

r['classes'] = [
    (cls.__name__, by_class(cls))
    for cls in (int, bool, float, complex, fractions.Fraction, decimal.Decimal,
                MyInt, MyFloat, MyComplex, str, object, type, Plain) + ABCS]


# --- An ABC written in Python.

class MyRational(numbers.Rational):
    pass


class Deeper(MyRational):
    pass


class Registered:
    pass


class BelowRegistered(Registered):
    pass


class RegisteredDeeper:
    pass


before = by_instance(Registered())
MyRational.register(Registered)
Deeper.register(RegisteredDeeper)
r['registered_with_a_python_abc'] = [
    before, by_instance(Registered()), by_instance(BelowRegistered()),
    by_class(Registered), by_instance(RegisteredDeeper()),
    isinstance(Registered(), MyRational), isinstance(Registered(), Deeper),
    isinstance(RegisteredDeeper(), MyRational), isinstance(RegisteredDeeper(), Deeper)]


# --- A second base.

class RealByRegistration:
    pass


numbers.Real.register(RealByRegistration)


class SecondBase(Plain, RealByRegistration):
    pass


class BelowSecondBase(SecondBase):
    pass


class SecondBaseAbc(Plain, MyRational):
    pass


class RegisteredThere:
    pass


SecondBaseAbc.register(RegisteredThere)
r['second_bases'] = [
    by_instance(SecondBase()), by_instance(BelowSecondBase()), by_class(SecondBase),
    by_class(SecondBaseAbc), by_instance(RegisteredThere()),
    isinstance(RegisteredThere(), MyRational)]


# --- An ABC registered with another one brings what it registered.

class Other(abc.ABC):
    pass


class InOther:
    pass


class BelowOther(Other):
    pass


class MyNumber(numbers.Number):
    pass


class InMyNumber:
    pass


class HasRational(abc.ABC):
    pass


Other.register(InOther)
numbers.Complex.register(Other)
MyNumber.register(InMyNumber)
numbers.Rational.register(MyNumber)
HasRational.register(numbers.Rational)
r['an_abc_is_registered'] = [
    by_instance(InOther()), by_instance(BelowOther()), by_class(InOther),
    by_instance(InMyNumber()), by_class(MyNumber),
    isinstance(1, HasRational), isinstance(1.5, HasRational),
    isinstance(Registered(), HasRational)]


# --- register() itself.

@numbers.Integral.register
class Decorated:
    pass


r['register_answers_the_class'] = [
    isinstance(Decorated, type) and Decorated.__name__, by_class(Decorated),
    numbers.Integral.register(Decorated) is Decorated,
    numbers.Number.register(int) is int, numbers.Number.register(numbers.Number) is numbers.Number]

r['register_refuses'] = [
    outcome(lambda: numbers.Number.register(5)),
    outcome(lambda: numbers.Integral.register(numbers.Number)),
    outcome(lambda: numbers.Real.register(object))]


# --- An answer given before a registration does not outlive it.

@functools.singledispatch
def kind(x):
    return 'anything'


@kind.register(numbers.Number)
def _(x):
    return 'number'


class Late:
    pass


answers = [kind(Late()), isinstance(Late(), HasRational), by_instance(Late())]
numbers.Rational.register(Late)
answers += [kind(Late()), isinstance(Late(), HasRational), by_instance(Late())]
r['a_registration_drops_cached_answers'] = answers


# --- A class that says it is an int.

class Claims:
    @property
    def __class__(self):
        return int


r['dunder_class_counts'] = by_instance(Claims())


EXPECTED = {
    'instances':
        ['NCRQI', 'NCRQI', 'NCRQI', 'NCR', 'NCR', 'NC', 'NCRQ', 'N', 'NCRQI', 'NCR',
         'NC', 'NCRQ', '', '', '', '', '', '', '', '', ''],
    'classes':
        [('int', 'NCRQI'), ('bool', 'NCRQI'), ('float', 'NCR'), ('complex', 'NC'),
         ('Fraction', 'NCRQ'), ('Decimal', 'N'), ('MyInt', 'NCRQI'), ('MyFloat', 'NCR'),
         ('MyComplex', 'NC'), ('str', ''), ('object', ''), ('type', ''), ('Plain', ''),
         ('Number', 'N'), ('Complex', 'NC'), ('Real', 'NCR'), ('Rational', 'NCRQ'),
         ('Integral', 'NCRQI')],
    'registered_with_a_python_abc': ['', 'NCRQ', 'NCRQ', 'NCRQ', 'NCRQ', True, False, True, True],
    'second_bases': ['NCR', 'NCR', 'NCR', 'NCRQ', 'NCRQ', True],
    'an_abc_is_registered': ['NC', 'NC', 'NC', 'NCRQ', 'NCRQ', True, False, True],
    'register_answers_the_class': ['Decorated', 'NCRQI', True, True, True],
    'register_refuses':
        ['TypeError: Can only register classes',
         'RuntimeError: Refusing to create an inheritance cycle',
         'RuntimeError: Refusing to create an inheritance cycle'],
    'a_registration_drops_cached_answers': ['anything', False, '', 'number', True, 'NCRQ'],
    'dunder_class_counts': 'NCRQI',
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    if '--emit' in sys.argv:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for key in EXPECTED:
            actual = r.get(key, '<missing>')
            print('%-5s %-36s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
        print(SUMMARY)

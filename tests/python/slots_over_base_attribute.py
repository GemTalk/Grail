"""A ``__slots__`` name shadows the same name defined in a base (#2627).

CPython puts a member descriptor in the class that declares ``__slots__``,
so for that class and its subclasses the slot is what the class holds under
that name, whatever a base defines there: an abstract property, a plain
method, a classmethod.  ``abc`` relies on it.  ABCMeta works out what is
still abstract with ``getattr(cls, name, None)``, so a subclass whose slot
implements an abstract property reads the member descriptor, which is not
abstract, and the class can be instantiated.  CPython 3.14's test_pathlib
has that shape (``ReadableLocalPath`` with ``__slots__ = ('info',)`` over
``_ReadablePath``'s abstract ``info`` property).  Its other base has slots of
its own, which in Grail makes that base the superclass and copies
``_ReadablePath``'s methods onto the class, so the two-base shape is checked
too.

Grail answered the base's method for the class read, so the abstract
property was still found, ``Sq()`` raised TypeError, and ``Sq.area`` was the
property.  The other checks are the same lookup from other sides: a slot
declared ABOVE a definition loses to it, a definition BELOW the slot wins
over it, and an instance reads the slot's value once it is set.

Not here yet (#2926): a slot over a base's DECORATED def (an abstract
method, a classmethod) still reads the base's, and an UNSET slot read
through an instance answers the base's method instead of raising.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import abc
import sys

EXPECTED = {
    'abstract_property_by_slot': "('member_descriptor', [], 4)",
    'subclass_of_the_slotted_class': "('member_descriptor', [], 9)",
    'two_bases_with_slots': "('member_descriptor', [], 'set')",
    'second_base_method_without_a_slot': "('function', 'readable name')",
    'slot_over_a_method': "'member_descriptor'",
    'set_slot_over_a_method': "'value'",
    'base_still_has_its_method': "('function', 'method')",
    'definition_below_the_slot_wins': "('function', 'redefined below the slot')",
    'definition_below_a_slot_wins': "('property', 'property')",
    'slot_in_a_middle_class': "('member_descriptor', 'member_descriptor')",
    'getattr_with_default': "'member_descriptor'",
}


class Shape(abc.ABC):
    @property
    @abc.abstractmethod
    def area(self):
        return 'abstract'


class Sq(Shape):
    __slots__ = ('area',)


class SubSq(Sq):
    pass


def _abstract_property_by_slot():
    s = Sq()
    s.area = 4
    return (type(Sq.area).__name__, sorted(Sq.__abstractmethods__), s.area)


def _subclass_of_the_slotted_class():
    s = SubSq()
    s.area = 9
    return (type(SubSq.area).__name__, sorted(SubSq.__abstractmethods__),
            s.area)


class Joinable(abc.ABC):
    __slots__ = ()


class Readable(Joinable):
    __slots__ = ()

    @property
    @abc.abstractmethod
    def info(self):
        return 'abstract'

    def name(self):
        return 'readable name'


class Lexical(Joinable):
    __slots__ = ('_segments',)


class ReadableLexical(Readable, Lexical):
    __slots__ = ('info',)


def _two_bases_with_slots():
    p = ReadableLexical()
    p.info = 'set'
    return (type(ReadableLexical.info).__name__,
            sorted(ReadableLexical.__abstractmethods__), p.info)


def _second_base_method_without_a_slot():
    return (type(ReadableLexical.name).__name__, ReadableLexical().name())


class Plain:
    def m(self):
        return 'method'


class SlotOverMethod(Plain):
    __slots__ = ('m',)


def _slot_over_a_method():
    return type(SlotOverMethod.m).__name__


def _set_slot_over_a_method():
    o = SlotOverMethod()
    o.m = 'value'
    return o.m


def _base_still_has_its_method():
    return (type(Plain.__dict__['m']).__name__, Plain().m())


class Redefines(SlotOverMethod):
    def m(self):
        return 'redefined below the slot'


def _definition_below_the_slot_wins():
    return (type(Redefines.m).__name__, Redefines().m())


class SlotAbove:
    __slots__ = ('x',)


class PropertyBelow(SlotAbove):
    @property
    def x(self):
        return 'property'


def _definition_below_a_slot_wins():
    return (type(PropertyBelow.x).__name__, PropertyBelow().x)


class Middle(Plain):
    __slots__ = ('m',)


class Leaf(Middle):
    pass


def _slot_in_a_middle_class():
    return (type(Leaf.m).__name__, type(Middle.m).__name__)


def _getattr_with_default():
    return type(getattr(Sq, 'area', None)).__name__


CHECKS = [
    ('abstract_property_by_slot', _abstract_property_by_slot),
    ('subclass_of_the_slotted_class', _subclass_of_the_slotted_class),
    ('two_bases_with_slots', _two_bases_with_slots),
    ('second_base_method_without_a_slot', _second_base_method_without_a_slot),
    ('slot_over_a_method', _slot_over_a_method),
    ('set_slot_over_a_method', _set_slot_over_a_method),
    ('base_still_has_its_method', _base_still_has_its_method),
    ('definition_below_the_slot_wins', _definition_below_the_slot_wins),
    ('definition_below_a_slot_wins', _definition_below_a_slot_wins),
    ('slot_in_a_middle_class', _slot_in_a_middle_class),
    ('getattr_with_default', _getattr_with_default),
]


def _results():
    out = {}
    for key, check in CHECKS:
        try:
            out[key] = repr(check())
        except BaseException as exc:
            out[key] = 'raised %s: %s' % (type(exc).__name__, exc)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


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

"""A class attribute stored on a stdlib class Grail writes in Smalltalk (#3441).

CPython accepts ``numbers.Number.x = 1``: numbers, enum, functools' two
descriptors and os.PathLike are Python classes there, os.stat_result and
time.struct_time are struct sequences, and io.UnsupportedOperation and
struct.error are exception classes C makes at run time.  All of them take a
class attribute.  Grail writes these seventeen in Smalltalk, and a store on a
class with no per-class holder was refused as a built-in type's would be,
``cannot set 'x' attribute of immutable type``.

The store goes to the session overlay, as one on an imported Python class does,
so it is visible to this session only and dirties nothing committed.  That half
is checked across sessions by tests/scripts/runClassAttrSessionLocalTest.gs.
Here: every class takes a store and a setattr, lists it in __dict__ and
dir(), deletes it, and hands it to its instances and subclasses; int, ValueError
and datetime.date still refuse.
"""

import datetime
import enum
import fractions
import functools
import io
import numbers
import os
import struct
import sys
import time


CLASSES = [
    ('numbers', 'Number'), ('numbers', 'Complex'), ('numbers', 'Real'),
    ('numbers', 'Rational'), ('numbers', 'Integral'),
    ('enum', 'IntEnum'), ('enum', 'IntFlag'), ('enum', 'StrEnum'),
    ('enum', 'EnumDict'), ('enum', 'property'),
    ('functools', 'cached_property'), ('functools', 'partialmethod'),
    ('os', 'PathLike'), ('os', 'stat_result'),
    ('io', 'UnsupportedOperation'), ('struct', 'error'), ('time', 'struct_time'),
]
MODULES = {m.__name__: m for m in (numbers, enum, functools, os, io, struct, time)}


def outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def store_read_setattr_dict_delete():
    """Each class: store, read, setattr, __dict__, dir, delete, then absent."""
    answers = {}
    for mod, name in CLASSES:
        cls = getattr(MODULES[mod], name)

        def one():
            out = []
            cls.grail_flag = 41
            out.append(cls.grail_flag)
            setattr(cls, 'grail_flag', 42)
            out.append(getattr(cls, 'grail_flag'))
            out.append('grail_flag' in cls.__dict__)
            out.append('grail_flag' in dir(cls))
            del cls.grail_flag
            out.append(hasattr(cls, 'grail_flag'))
            return out
        answers[mod + '.' + name] = outcome(one)
    return answers


def instances_read_their_class():
    """An instance of a struct sequence or of an exception reads the store."""
    os.stat_result.grail_inst = 'st'
    time.struct_time.grail_inst = 'tm'
    struct.error.grail_inst = 'se'
    io.UnsupportedOperation.grail_inst = 'uo'
    try:
        return [outcome(lambda: os.stat('.').grail_inst),
                outcome(lambda: time.localtime().grail_inst),
                outcome(lambda: struct.error('m').grail_inst),
                outcome(lambda: io.UnsupportedOperation('m').grail_inst)]
    finally:
        del os.stat_result.grail_inst
        del time.struct_time.grail_inst
        del struct.error.grail_inst
        del io.UnsupportedOperation.grail_inst


def an_instance_after_the_delete():
    """The delete takes it from the instance's view too."""
    os.stat_result.grail_gone = 1
    del os.stat_result.grail_gone
    return outcome(lambda: os.stat('.').grail_gone)


def a_python_subclass_inherits_it():
    """fractions.Fraction is a Python class under numbers.Rational."""
    numbers.Number.grail_sub = 'num'
    numbers.Rational.grail_meth = lambda self: 'meth of %r' % (self,)
    try:
        return [fractions.Fraction.grail_sub,
                fractions.Fraction(1, 2).grail_sub,
                fractions.Fraction(1, 2).grail_meth()]
    finally:
        del numbers.Number.grail_sub
        del numbers.Rational.grail_meth


def an_int_enum_subclass_and_member():
    """A store on IntEnum reaches a subclass and its members, and goes with
    the delete; a store on the subclass leaves IntEnum alone."""
    enum.IntEnum.grail_enum = 'ie'

    class Color(enum.IntEnum):
        RED = 1

    out = [Color.grail_enum, Color.RED.grail_enum]
    Color.grail_own = 'own'
    out.append(hasattr(enum.IntEnum, 'grail_own'))
    del enum.IntEnum.grail_enum
    out.append(hasattr(Color, 'grail_enum'))
    return out


def deleting_a_missing_name():
    """Never stored, then stored and deleted twice: AttributeError both times."""
    numbers.Real.grail_twice = 1
    del numbers.Real.grail_twice
    return [outcome(lambda: delattr(numbers.Real, 'grail_never')),
            outcome(lambda: delattr(numbers.Real, 'grail_twice'))]


def a_descriptor_instance_reads_its_class():
    """cached_property's own instances read a store on cached_property."""
    functools.cached_property.grail_cp = 'cp'
    try:
        return functools.cached_property(lambda s: 1).grail_cp
    finally:
        del functools.cached_property.grail_cp


def vars_of_the_class():
    numbers.Number.grail_vars = 'v'
    try:
        return vars(numbers.Number).get('grail_vars')
    finally:
        del numbers.Number.grail_vars


def built_in_types_still_refuse():
    return [outcome(lambda: setattr(int, 'grail_no', 1)),
            outcome(lambda: setattr(ValueError, 'grail_no', 1)),
            outcome(lambda: setattr(datetime.date, 'grail_no', 1))]


# Each row wrapped, so a raise is that row's answer and the others still count.
RESULTS = {
    'store_read_setattr_dict_delete': outcome(store_read_setattr_dict_delete),
    'instances_read_their_class': outcome(instances_read_their_class),
    'an_instance_after_the_delete': outcome(an_instance_after_the_delete),
    'a_python_subclass_inherits_it': outcome(a_python_subclass_inherits_it),
    'an_int_enum_subclass_and_member': outcome(an_int_enum_subclass_and_member),
    'deleting_a_missing_name': outcome(deleting_a_missing_name),
    'a_descriptor_instance_reads_its_class': outcome(a_descriptor_instance_reads_its_class),
    'vars_of_the_class': outcome(vars_of_the_class),
    'built_in_types_still_refuse': outcome(built_in_types_still_refuse),
}


EXPECTED = {
    'store_read_setattr_dict_delete': {
        'numbers.Number': [41, 42, True, True, False],
        'numbers.Complex': [41, 42, True, True, False],
        'numbers.Real': [41, 42, True, True, False],
        'numbers.Rational': [41, 42, True, True, False],
        'numbers.Integral': [41, 42, True, True, False],
        # EnumType.__dir__ lists members and a fixed set, not class attributes.
        'enum.IntEnum': [41, 42, True, False, False],
        'enum.IntFlag': [41, 42, True, False, False],
        'enum.StrEnum': [41, 42, True, False, False],
        'enum.EnumDict': [41, 42, True, True, False],
        'enum.property': [41, 42, True, True, False],
        'functools.cached_property': [41, 42, True, True, False],
        'functools.partialmethod': [41, 42, True, True, False],
        'os.PathLike': [41, 42, True, True, False],
        'os.stat_result': [41, 42, True, True, False],
        'io.UnsupportedOperation': [41, 42, True, True, False],
        'struct.error': [41, 42, True, True, False],
        'time.struct_time': [41, 42, True, True, False],
    },
    'instances_read_their_class': ['st', 'tm', 'se', 'uo'],
    'an_instance_after_the_delete':
        "AttributeError: 'os.stat_result' object has no attribute 'grail_gone'",
    'a_python_subclass_inherits_it': ['num', 'num', 'meth of Fraction(1, 2)'],
    'an_int_enum_subclass_and_member': ['ie', 'ie', False, False],
    'deleting_a_missing_name': [
        "AttributeError: type object 'Real' has no attribute 'grail_never'",
        "AttributeError: type object 'Real' has no attribute 'grail_twice'",
    ],
    'a_descriptor_instance_reads_its_class': 'cp',
    'vars_of_the_class': 'v',
    'built_in_types_still_refuse': [
        "TypeError: cannot set 'grail_no' attribute of immutable type 'int'",
        "TypeError: cannot set 'grail_no' attribute of immutable type 'ValueError'",
        "TypeError: cannot set 'grail_no' attribute of immutable type 'datetime.date'",
    ],
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

"""A builtin type's dunders have CPython's docstrings.

CPython documents every dunder of every builtin type.  A slot wrapper carries
its slot's text (``int.__add__``: ``Return self+value.``, ``object.__repr__``:
``Return repr(self).``) and a dunder method its own (``int.__format__``,
``object.__reduce_ex__``), and a class inherits them: ``class C: pass`` gives
``C.__repr__.__doc__ == 'Return repr(self).'``.

Grail's generated docstring tables held the public methods only, so every
builtin dunder read None (#3095), and doctest's DocTestFinder found 351
docstrings in builtins where CPython finds 783 (test_doctest's
test_DocTestFinder.non_Python_modules wants between 750 and 800).  An
override in a class statement keeps its own docstring, or None when it has
none, and so does a builtin type's own undocumented method: CPython's
BaseException.__reduce__ has no docstring, and it must not read object's.
So does a method of a class Grail implements in Smalltalk outside the builtins
module, such as enum.Enum: CPython's Enum.__repr__ is an undocumented def.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import builtins
import doctest
import sys


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


def slot_wrappers():
    return [int.__add__.__doc__, int.__radd__.__doc__, object.__repr__.__doc__,
            object.__hash__.__doc__, list.__len__.__doc__, str.__mod__.__doc__,
            float.__lt__.__doc__, dict.__iter__.__doc__]


def dunder_methods():
    return [int.__format__.__doc__, object.__reduce_ex__.__doc__,
            list.__reversed__.__doc__, float.__round__.__doc__,
            list.__getitem__.__doc__, dict.__contains__.__doc__]


def new_and_init():
    return [int.__new__.__doc__, object.__new__.__doc__, object.__init__.__doc__]


def class_level_dunders():
    return [list.__class_getitem__.__doc__, object.__init_subclass__.__doc__,
            object.__subclasshook__.__doc__]


def exception_dunders():
    return [ValueError.__init__.__doc__, BaseException.__str__.__doc__,
            BaseException.__reduce__.__doc__, OSError.__init__.__doc__]


def bound_to_an_instance():
    return [(1).__add__.__doc__, [].__len__.__doc__, 'x'.__str__.__doc__]


def inherited_by_a_class_statement():
    class C:
        pass
    return [C.__repr__.__doc__, C.__init__.__doc__, C.__eq__.__doc__,
            C().__repr__.__doc__]


def inherited_by_a_subclass_of_a_builtin():
    # Not a subclass of int or float: one reads most of its base's methods
    # off the class wrongly or not at all (#3106), which is not a docstring
    # matter.
    class MyList(list):
        pass
    class MyStr(str):
        pass
    return [MyList.__len__.__doc__, MyList.append.__doc__, MyList.__reversed__.__doc__,
            MyStr.__mod__.__doc__, MyStr.__format__.__doc__]


def an_undocumented_override_reads_none():
    class D:
        def __repr__(self):
            return 'd'
    class E(int):
        def __add__(self, other):
            return 0
    return [D.__repr__.__doc__, D().__repr__.__doc__, E.__add__.__doc__]


def a_documented_override_keeps_its_own():
    class F:
        def __repr__(self):
            "F's own"
            return 'f'
    return [F.__repr__.__doc__, F().__repr__.__doc__]


def an_undocumented_builtin_method_reads_none():
    # CPython documents neither, and their bases' methods are documented:
    # the walk has to stop at the type that defines them.
    return [BaseException.__reduce__.__doc__, int.__getnewargs__.__doc__,
            object.__reduce__.__doc__]


def a_builtins_type_without_methods_passes_the_walk_on():
    # CPython's FileNotFoundError and ModuleNotFoundError define no methods of
    # their own, so these are their bases' -- whatever Grail implements on them.
    return [FileNotFoundError.__init__.__doc__, FileNotFoundError.__str__.__doc__,
            ModuleNotFoundError.__init__.__doc__, ModuleNotFoundError.__str__.__doc__]


def a_native_class_outside_builtins_keeps_none():
    # enum.Enum is pure Python in CPython, its __repr__, __hash__ and
    # __format__ undocumented defs; Grail implements it in Smalltalk.  They must
    # not read object's text, while str's methods still reach a StrEnum.  The
    # last is read off a member: a StrEnum class does not have str's public
    # methods (#3106).
    import enum
    class Colour(enum.Enum):
        RED = 1
    class Letters(enum.StrEnum):
        A = 'a'
    return [enum.Enum.__repr__.__doc__, enum.Enum.__hash__.__doc__,
            enum.Enum.__format__.__doc__, Colour.__repr__.__doc__,
            Colour.RED.__repr__.__doc__, Letters.A.__repr__.__doc__,
            Letters.__len__.__doc__, Letters.A.upper.__doc__]


def read_from_the_class_dictionary():
    # vars(object) holds __init_subclass__ and __subclasshook__ as a different
    # kind of object from CPython's classmethod_descriptor (#3094); what their
    # docstrings read must not depend on it.
    return [vars(object)['__init_subclass__'].__doc__, vars(object)['__subclasshook__'].__doc__,
            vars(int)['__add__'].__doc__, vars(list)['__len__'].__doc__]


def a_data_descriptor_is_unchanged():
    return [int.__dict__['real'].__doc__, int.__dict__['imag'].__doc__]


def doctest_finds_builtins_docstrings():
    n = len(doctest.DocTestFinder().find(builtins))
    return 750 < n < 800


CASES = [
    slot_wrappers,
    dunder_methods,
    new_and_init,
    class_level_dunders,
    exception_dunders,
    bound_to_an_instance,
    inherited_by_a_class_statement,
    inherited_by_a_subclass_of_a_builtin,
    an_undocumented_override_reads_none,
    a_documented_override_keeps_its_own,
    an_undocumented_builtin_method_reads_none,
    a_builtins_type_without_methods_passes_the_walk_on,
    a_native_class_outside_builtins_keeps_none,
    read_from_the_class_dictionary,
    a_data_descriptor_is_unchanged,
    doctest_finds_builtins_docstrings,
]

RESULTS = {f.__name__: observe(f) for f in CASES}


EXPECTED = {
    'slot_wrappers': ['Return self+value.', 'Return value+self.', 'Return repr(self).', 'Return hash(self).', 'Return len(self).', 'Return self%value.', 'Return self<value.', 'Implement iter(self).'],
    'dunder_methods': ['Convert to a string according to format_spec.', 'Helper for pickle.', 'Return a reverse iterator over the list.', 'Return the Integral closest to x, rounding half toward even.\n\nWhen an argument is passed, work like built-in round(x, ndigits).', 'Return self[index].', 'True if the dictionary has the specified key, else False.'],
    'new_and_init': ['Create and return a new object.  See help(type) for accurate signature.', 'Create and return a new object.  See help(type) for accurate signature.', 'Initialize self.  See help(type(self)) for accurate signature.'],
    'class_level_dunders': ['lists are generic over the type of their contents', 'This method is called when a class is subclassed.\n\nThe default implementation does nothing. It may be\noverridden to extend subclasses.\n', 'Abstract classes can override this to customize issubclass().\n\nThis is invoked early on by abc.ABCMeta.__subclasscheck__().\nIt should return True, False or NotImplemented.  If it returns\nNotImplemented, the normal algorithm is used.  Otherwise, it\noverrides the normal algorithm (and the outcome is cached).\n'],
    'exception_dunders': ['Initialize self.  See help(type(self)) for accurate signature.', 'Return str(self).', None, 'Initialize self.  See help(type(self)) for accurate signature.'],
    'bound_to_an_instance': ['Return self+value.', 'Return len(self).', 'Return str(self).'],
    'inherited_by_a_class_statement': ['Return repr(self).', 'Initialize self.  See help(type(self)) for accurate signature.', 'Return self==value.', 'Return repr(self).'],
    'inherited_by_a_subclass_of_a_builtin': ['Return len(self).', 'Append object to the end of the list.', 'Return a reverse iterator over the list.', 'Return self%value.', 'Return a formatted version of the string as described by format_spec.'],
    'an_undocumented_override_reads_none': [None, None, None],
    'a_documented_override_keeps_its_own': ["F's own", "F's own"],
    'an_undocumented_builtin_method_reads_none': [None, None, 'Helper for pickle.'],
    'a_builtins_type_without_methods_passes_the_walk_on': ['Initialize self.  See help(type(self)) for accurate signature.', 'Return str(self).', 'Initialize self.  See help(type(self)) for accurate signature.', 'Return str(self).'],
    'a_native_class_outside_builtins_keeps_none': [None, None, None, None, None, None, 'Return len(self).', 'Return a copy of the string converted to uppercase.'],
    'read_from_the_class_dictionary': ['This method is called when a class is subclassed.\n\nThe default implementation does nothing. It may be\noverridden to extend subclasses.\n', 'Abstract classes can override this to customize issubclass().\n\nThis is invoked early on by abc.ABCMeta.__subclasscheck__().\nIt should return True, False or NotImplemented.  If it returns\nNotImplemented, the normal algorithm is used.  Otherwise, it\noverrides the normal algorithm (and the outcome is cached).\n', 'Return self+value.', 'Return len(self).'],
    'a_data_descriptor_is_unchanged': ['the real part of a complex number', 'the imaginary part of a complex number'],
    'doctest_finds_builtins_docstrings': True,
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

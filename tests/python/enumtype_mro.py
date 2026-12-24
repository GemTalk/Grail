"""EnumType's __bases__ and __mro__ name type, as CPython's do.

Grail writes ``enum.EnumType`` in Smalltalk, as ``Enum class``, and reported
that metaclass's GemStone ancestry: ``EnumType.__bases__`` was
``(PythonInstance class,)`` and its ``__mro__`` ran through ``Object class``,
``Class``, ``Metaclass3``, ``Module`` and ``Behavior``.  CPython's are
``(type,)`` and ``(EnumType, type, object)``.  Anything that walks a
metaclass's MRO (inspect.getmro(type(cls)), pydoc) met classes that are not
Python objects (#3179).  ``EnumType.__subclasses__()``, which pydoc asks of
every class it documents, was an uncatchable Smalltalk error.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import enum
import inspect
import pydoc
import sys


class Color(enum.Enum):
    RED = 1


class Number(enum.IntEnum):
    ONE = 1


class Perm(enum.Flag):
    R = 4


class Word(enum.StrEnum):
    A = 'a'


def names(classes):
    return [c.__name__ for c in classes]


def bases():
    return [names(enum.EnumType.__bases__), enum.EnumType.__bases__ == (type,)]


def base():
    return enum.EnumType.__base__ is type


def mro():
    E = enum.EnumType
    return [names(E.__mro__), E.__mro__ == (E, type, object)]


def type_mro_call():
    return names(type.mro(enum.EnumType))


def getmro_of_each_enum_family():
    return [names(inspect.getmro(type(c))) for c in (Color, Number, Perm, Word)]


def every_mro_entry_has_a_module():
    return [c.__module__ for c in enum.EnumType.__mro__]


def no_gemstone_methods_in_dict():
    d = enum.EnumType.__dict__
    return [k for k in ('__bases__', '__mro__', '__subclasses__', 'superclass',
                        'name', 'category', '__instancecheck__') if k in d]


def still_a_metaclass():
    E = enum.EnumType
    return [issubclass(E, type), issubclass(E, object), isinstance(E, type),
            isinstance(Color, E), type(Color) is E]


def classify_defining_classes():
    return sorted({a.defining_class.__name__
                   for a in inspect.classify_class_attrs(enum.EnumType)})


def subclasses():
    return names(type.__subclasses__(enum.EnumType))


def pydoc_mro_block():
    text = pydoc.render_doc(enum.EnumType, renderer=pydoc.plaintext)
    lines = text.splitlines()
    start = [i for i, l in enumerate(lines) if 'Method resolution order:' in l]
    if not start:
        return None
    out = []
    for l in lines[start[0] + 1:]:
        l = l.strip(' |').strip()
        if not l:
            break
        out.append(l)
    return out


def _results():
    out = {}
    checks = {
        'bases': bases,
        'base': base,
        'mro': mro,
        'type_mro_call': type_mro_call,
        'getmro_of_each_enum_family': getmro_of_each_enum_family,
        'every_mro_entry_has_a_module': every_mro_entry_has_a_module,
        'no_gemstone_methods_in_dict': no_gemstone_methods_in_dict,
        'still_a_metaclass': still_a_metaclass,
        'classify_defining_classes': classify_defining_classes,
        'subclasses': subclasses,
        'pydoc_mro_block': pydoc_mro_block,
    }
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'bases': [['type'], True],
    'base': True,
    'mro': [['EnumType', 'type', 'object'], True],
    'type_mro_call': ['EnumType', 'type', 'object'],
    'getmro_of_each_enum_family': [['EnumType', 'type', 'object'], ['EnumType', 'type', 'object'], ['EnumType', 'type', 'object'], ['EnumType', 'type', 'object']],
    'every_mro_entry_has_a_module': ['enum', 'builtins', 'builtins'],
    'no_gemstone_methods_in_dict': [],
    'still_a_metaclass': [True, True, True, True, True],
    'classify_defining_classes': ['EnumType', 'object', 'type'],
    'subclasses': [],
    'pydoc_mro_block': ['EnumType', 'builtins.type', 'builtins.object'],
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

"""A class is asked about its attributes through its metaclass, as CPython asks.

Three things Grail did not do:

* ``dir(C)`` calls ``type(C).__dir__(C)`` when the metaclass defines
  ``__dir__``.  Grail always answered the default listing.
* A ``types.DynamicClassAttribute`` read off the CLASS raises AttributeError
  from its ``__get__``, and CPython then asks the metaclass ``__getattr__``.
  Grail answered the descriptor object.
* ``inspect.classify_class_attrs`` finds a virtual attribute by calling each
  metaclass's ``__getattr__(cls, name)``, and ``inspect.getmembers`` sweeps
  ``__bases__`` only when its argument is a class.  An instance whose
  ``__getattr__`` answers None for every name made the sweep fail.

test_inspect's classify and getmembers rows and test_pydoc's
PydocWithMetaClasses rows build these shapes.

Not covered, because Grail still differs: a metaclass with two bases.  Its
class is not an instance of the second base, and ``super()`` in the first
base's ``__getattr__`` does not reach the second (#3139).

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import enum
import inspect
import sys
import types

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def classified(cls, name):
    """classify_class_attrs(cls)'s entries for name, as plain values."""
    return outcome(lambda: [attr(a) for a in inspect.classify_class_attrs(cls)
                            if a.name == name])


def attr(a):
    """An inspect.Attribute as plain values: no class reprs, which name a module,
    and no object reprs, which carry an address."""
    obj = a.object
    if isinstance(obj, types.DynamicClassAttribute):
        obj = 'a DynamicClassAttribute'
    return [a.name, a.kind, a.defining_class.__name__, obj]


# --- dir() through the metaclass ------------------------------------------

class DirMeta(type):
    def __dir__(cls):
        return ['zeta', '__class__', 'alpha', '__name__']


class DirClass(metaclass=DirMeta):
    own = 1


r['dir(C) calls the metaclass __dir__, sorted'] = outcome(lambda: dir(DirClass))


class InheritedDirMeta(DirMeta):
    pass


class InheritedDirClass(metaclass=InheritedDirMeta):
    pass


r['dir(C) finds an inherited metaclass __dir__'] = outcome(
    lambda: dir(InheritedDirClass))

r['dir(instance) is not the metaclass __dir__'] = 'own' in dir(DirClass())


class PlainMeta(type):
    pass


class PlainMetaClass(metaclass=PlainMeta):
    own = 1


r['dir(C) with a metaclass without __dir__'] = ('own' in dir(PlainMetaClass),
                                                'mro' in dir(PlainMetaClass))


class TupleDirMeta(type):
    def __dir__(cls):
        return ('b', 'a')


class TupleDirClass(metaclass=TupleDirMeta):
    pass


r['dir(C) sorts a metaclass __dir__ tuple into a list'] = outcome(
    lambda: dir(TupleDirClass))


# --- DynamicClassAttribute falls back to the metaclass __getattr__ --------

class GetattrMeta(type):
    def __getattr__(cls, name):
        if name == 'ham':
            return 'spam'
        return super().__getattr__(name)


class Virtual(metaclass=GetattrMeta):
    @types.DynamicClassAttribute
    def ham(self):
        return 'eggs'


r['DynamicClassAttribute off the class asks the metaclass'] = outcome(
    lambda: Virtual.ham)
r['DynamicClassAttribute off an instance runs fget'] = outcome(
    lambda: Virtual().ham)
r['getattr(C, name) asks the metaclass too'] = outcome(
    lambda: getattr(Virtual, 'ham'))
r['hasattr(C, name)'] = hasattr(Virtual, 'ham')


class NoMetaGetattr:
    @types.DynamicClassAttribute
    def ham(self):
        return 'eggs'


r['DynamicClassAttribute off the class, no metaclass __getattr__'] = outcome(
    lambda: NoMetaGetattr.ham)
r['getattr(C, name, default) with no metaclass __getattr__'] = outcome(
    lambda: getattr(NoMetaGetattr, 'ham', 'default'))


class Color(enum.Enum):
    RED = 1


r['enum member .name and .value'] = [Color.RED.name, Color.RED.value]
r['enum class .name'] = outcome(lambda: Color.name)


# --- inspect.classify_class_attrs and getmembers ---------------------------

class ClassifyMeta(type):
    fish = 'slap'

    def __dir__(cls):
        return ['__class__', '__module__', '__name__', 'fish']


class ClassifyClass(metaclass=ClassifyMeta):
    pass


r['classify_class_attrs finds a metaclass class attribute'] = classified(
    ClassifyClass, 'fish')


class VirtualMeta(type):
    def __dir__(cls):
        return ['__class__', '__module__', '__name__', 'ham']

    def __getattr__(cls, name):
        if name == 'ham':
            return 'spam'
        return super().__getattr__(name)


class VirtualClass(metaclass=VirtualMeta):
    pass


r['classify_class_attrs finds a metaclass __getattr__ attribute'] = classified(
    VirtualClass, 'ham')


class DCAClass(metaclass=VirtualMeta):
    @types.DynamicClassAttribute
    def ham(self):
        return 'eggs'


r['classify_class_attrs on a DynamicClassAttribute'] = classified(
    DCAClass, 'ham')

r['getmembers(C) reads a DynamicClassAttribute through the metaclass'] = outcome(
    lambda: ('ham', 'spam') in inspect.getmembers(DCAClass))
r['getmembers(instance) reads a DynamicClassAttribute through fget'] = outcome(
    lambda: ('ham', 'eggs') in inspect.getmembers(DCAClass()))


class AnswersNone:
    def __getattr__(self, name):
        return None


none_answerer = AnswersNone()
r['getmembers(instance) whose __getattr__ answers None'] = outcome(
    lambda: ('__getattr__', none_answerer.__getattr__)
    in inspect.getmembers(none_answerer))


EXPECTED = {
    'DynamicClassAttribute off an instance runs fget': 'eggs',
    'DynamicClassAttribute off the class asks the metaclass': 'spam',
    'DynamicClassAttribute off the class, no metaclass __getattr__': 'AttributeError',
    'classify_class_attrs finds a metaclass __getattr__ attribute': [['ham', 'data', 'VirtualMeta', 'spam']],
    'classify_class_attrs finds a metaclass class attribute': [['fish', 'data', 'ClassifyMeta', 'slap']],
    'classify_class_attrs on a DynamicClassAttribute': [['ham', 'data', 'VirtualMeta', 'spam'], ['ham', 'data', 'DCAClass', 'a DynamicClassAttribute']],
    'dir(C) calls the metaclass __dir__, sorted': ['__class__', '__name__', 'alpha', 'zeta'],
    'dir(C) finds an inherited metaclass __dir__': ['__class__', '__name__', 'alpha', 'zeta'],
    'dir(C) sorts a metaclass __dir__ tuple into a list': ['a', 'b'],
    'dir(C) with a metaclass without __dir__': (True, False),
    'dir(instance) is not the metaclass __dir__': True,
    'enum class .name': 'AttributeError',
    'enum member .name and .value': ['RED', 1],
    'getattr(C, name) asks the metaclass too': 'spam',
    'getattr(C, name, default) with no metaclass __getattr__': 'default',
    'getmembers(C) reads a DynamicClassAttribute through the metaclass': True,
    'getmembers(instance) reads a DynamicClassAttribute through fget': True,
    'getmembers(instance) whose __getattr__ answers None': True,
    'hasattr(C, name)': True,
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

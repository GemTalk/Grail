"""A data descriptor on a metaclass outranks the class's own attribute, and a
class-body def named ``__module__`` or ``__qualname__`` binds the name.

* ``type.__getattribute__`` asks the metatype first and lets a DATA descriptor
  with a ``__get__`` found there -- a property, or an object whose type has
  ``__set__`` or ``__delete__`` -- answer before the class's own namespace.
  A plain value or a non-data descriptor on the metaclass still comes after
  the class's own.  Grail read the class's own attribute first (#2636).
* A ``def __module__`` in a class body, or an ``@property`` of it, replaces
  the ``__module__ = __name__`` every class body starts with.  Grail kept the
  module name in the class's ``__dict__`` and dropped the def (#3252).  A
  ``def __qualname__`` is refused, as type.__new__ refuses any ``__qualname__``
  that is not a str; Grail built the class (#3252).

test_inspect's TestRetrievingSourceCode.test_getfile_class_without_module needs
both: its metaclass's ``__module__`` property raises AttributeError, so
inspect.getfile() of a class of it raises TypeError.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import inspect
import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def message(f):
    """The message f raises, or its answer."""
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class DataDescr:
    def __get__(self, obj, typ):
        return 'meta data descriptor'

    def __set__(self, obj, value):
        pass


class NonDataDescr:
    def __get__(self, obj, typ):
        return 'meta non-data descriptor'


class SetOnly:
    def __set__(self, obj, value):
        pass


class Meta(type):
    held = DataDescr()
    plain_descr = NonDataDescr()
    set_only = SetOnly()
    value = 'meta value'

    @property
    def prop(cls):
        return 'meta property'

    @property
    def missing(cls):
        raise AttributeError('missing')


class Owned(metaclass=Meta):
    held = 'own'
    prop = 'own'
    plain_descr = 'own'
    set_only = 'own'
    value = 'own'
    missing = 'own'


class Bare(metaclass=Meta):
    pass


class OwnedSub(Owned):
    prop = 'sub own'


class SubMeta(Meta):
    pass


class OwnedBySubMeta(metaclass=SubMeta):
    prop = 'own'


r['metaclass data descriptor: over the class own value'] = outcome(lambda: Owned.held)
r['metaclass property: over the class own value'] = outcome(lambda: Owned.prop)
r['metaclass property: over a subclass own value'] = outcome(lambda: OwnedSub.prop)
r['metaclass property: from a metaclass subclass'] = outcome(lambda: OwnedBySubMeta.prop)
r['metaclass property raising AttributeError: hasattr'] = hasattr(Owned, 'missing')
r['metaclass non-data descriptor: the class own value wins'] = outcome(lambda: Owned.plain_descr)
r['metaclass non-data descriptor: no own value'] = outcome(lambda: Bare.plain_descr)
r['metaclass __set__ with no __get__: the class own value wins'] = outcome(lambda: Owned.set_only)
r['metaclass plain value: the class own value wins'] = outcome(lambda: Owned.value)
r['metaclass plain value: no own value'] = outcome(lambda: Bare.value)
r['instance read: the class attribute, not the metaclass'] = outcome(lambda: Owned().prop)


class Later(type):
    pass


class LaterOwned(metaclass=Later):
    late = 'own'


Later.late = DataDescr()
r['metaclass data descriptor set after the class: over the class own value'] = outcome(
    lambda: LaterOwned.late)


class ModuleMeta(type):
    @property
    def __module__(cls):
        raise AttributeError('__module__')


class NoModule(metaclass=ModuleMeta):
    pass


r['metaclass __module__ property: in the metaclass __dict__'] = type(
    vars(ModuleMeta)['__module__']).__name__
r['metaclass __module__ property raising: hasattr'] = hasattr(NoModule, '__module__')
r['metaclass __module__ property raising: inspect.getfile'] = outcome(
    lambda: inspect.getfile(NoModule))


class DefModule:
    def __module__(self):
        return 'def'
    seen = __module__


class PropertyModule:
    @property
    def __module__(self):
        return 'property'


class AssignedModule:
    __module__ = 'assigned'


class AssignedThenDef:
    __module__ = 'assigned'

    def __module__(self):
        return 'def'


r['def __module__: in __dict__'] = type(vars(DefModule)['__module__']).__name__
r['def __module__: read in the body after the def'] = type(DefModule.seen).__name__
r['def __module__: called through an instance'] = outcome(lambda: DefModule().__module__())
r['@property __module__: in __dict__'] = type(vars(PropertyModule)['__module__']).__name__
r['@property __module__: read through an instance'] = outcome(lambda: PropertyModule().__module__)
r['__module__ = str: kept'] = AssignedModule.__module__
r['__module__ = str, then def: the def'] = type(vars(AssignedThenDef)['__module__']).__name__
r['no binding: the module name'] = Bare.__module__ == __name__


def define_qualname_def():
    class Q:
        def __qualname__(self):
            pass
    return Q.__qualname__


def define_qualname_str():
    class Q:
        __qualname__ = 'Renamed'
    return Q.__qualname__


r['def __qualname__: refused'] = message(define_qualname_def)
r['__qualname__ = str: the class qualified name'] = outcome(define_qualname_str)

EXPECTED = {
    '@property __module__: in __dict__': 'property',
    '@property __module__: read through an instance': 'property',
    '__module__ = str, then def: the def': 'function',
    '__module__ = str: kept': 'assigned',
    '__qualname__ = str: the class qualified name': 'Renamed',
    'def __module__: called through an instance': 'def',
    'def __module__: in __dict__': 'function',
    'def __module__: read in the body after the def': 'function',
    'def __qualname__: refused': 'TypeError: type __qualname__ must be a str, not function',
    'instance read: the class attribute, not the metaclass': 'own',
    'metaclass __module__ property raising: hasattr': False,
    'metaclass __module__ property raising: inspect.getfile': 'TypeError',
    'metaclass __module__ property: in the metaclass __dict__': 'property',
    'metaclass __set__ with no __get__: the class own value wins': 'own',
    'metaclass data descriptor set after the class: over the class own value': 'meta data descriptor',
    'metaclass data descriptor: over the class own value': 'meta data descriptor',
    'metaclass non-data descriptor: no own value': 'meta non-data descriptor',
    'metaclass non-data descriptor: the class own value wins': 'own',
    'metaclass plain value: no own value': 'meta value',
    'metaclass plain value: the class own value wins': 'own',
    'metaclass property raising AttributeError: hasattr': False,
    'metaclass property: from a metaclass subclass': 'meta property',
    'metaclass property: over a subclass own value': 'meta property',
    'metaclass property: over the class own value': 'meta property',
    'no binding: the module name': True,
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

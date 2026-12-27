"""Every way of assigning ``__class__`` changes the object's class, as in CPython.

Grail changed the class only for the statement ``o.__class__ = C``, and that
statement skipped a ``__setattr__`` the object's class defines.  ``setattr(o,
'__class__', C)``, ``object.__setattr__(o, '__class__', C)``, ``A.__setattr__``
and ``o.__setattr__`` all stored an attribute named ``__class__`` instead:
``o.__class__`` read it back while ``type(o)`` and every method lookup kept the
old class (#2878).  CPython runs all of them through
``type(o).__setattr__(o, '__class__', C)``, so a class that defines
``__setattr__`` decides: mock's records the class and changes nothing
(testmock's test_class_assignable), a frozen one raises, a forwarding one
reaches object's setter.

A class that defines ``__class__`` itself, as a property, is asked the same
way: its setter gets the value, from the statement and from ``setattr``.

GemStone cannot change the class of an object that is ``self`` on the stack,
and inside any ``__setattr__`` the object is.  Grail holds such a change back
until that call returns and makes it there.  Where the caller is itself one of
the object's methods there is no such frame: Grail stores the attribute, as it
always did on that path, so ``self.__class__`` reads the new class while
``type(self)`` keeps the old one (name_binding_stores.py pins the same).  A
later change made from outside replaces that attribute.  Those checks are in
GRAIL_LIMITS: they print XFAIL under CPython, and ClassAssignmentPathsTestCase
pins them under Grail.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.  GRAIL_LIMITS holds Grail's answers.
"""

import gc
import sys
import types
from unittest.mock import MagicMock, Mock

EXPECTED = {
    'statement': ('A', {}),
    'builtin_setattr': ('A', {}),
    'object_setattr': ('A', {}),
    'a_class_s_setattr': ('A', {}),
    'bound_setattr': ('A', {}),
    'object_setattr_to_int_refused': 'TypeError: __class__ assignment only supported for mutable types or ModuleType subclasses',
    'setattr_to_int_refused': 'TypeError: __class__ assignment only supported for mutable types or ModuleType subclasses',
    'setattr_to_a_non_class_refused': "TypeError: __class__ must be set to a class, not 'int' object",
    'setattr_layout_refused': "TypeError: __class__ assignment: 'Slotted' object layout differs from 'B'",
    'forwarding_setattr_runs_for_the_statement': ('Target', ['__class__'], {}),
    'forwarding_setattr_runs_for_setattr': ('Target', ['__class__']),
    'forwarding_through_object_setattr': 'Target',
    'a_raising_setattr_refuses': 'AttributeError: frozen: __class__',
    'a_setattr_that_keeps_the_class': ('Keeper', {'_kept': 'Target'}),
    'mock_class_assignable': [(False, True, 'Mock', 'int'), (False, True, 'MagicMock', 'int')],
    'a_type_built_class_setattr': ('Y', ['__class__']),
    'metaclass_by_setattr': 'M2',
    'metaclass_of_a_type_built_class': 'M2',
    'metaclass_of_a_type_built_class_by_setattr': 'M2',
    'module_by_setattr': 'SubModule',
    'module_by_object_setattr': 'SubModule',
    'module_by_statement': 'SubModule',
    'del_assigns_the_class': (['Was', 'Was', 'Was'], []),
    'a_class_property_takes_the_statement': ('OwnClassProperty', 'Target'),
    'a_class_property_takes_setattr': ('OwnClassProperty', 'Target'),
    'a_class_property_takes_object_setattr': ('OwnClassProperty', 'Target'),
    'a_later_change_from_outside_wins': ('Target', 'Target'),
}

GRAIL_LIMITS = {
    'self_assignment_in_a_method': ('B', 'A'),
    'setattr_of_self_in_a_method': ('B', 'A'),
    'aliased_self_in_a_method': ('B', 'A'),
    'type_inside_the_setattr_is_the_old_class': ('Target', ['LooksInside']),
    'a_setattr_raising_after_the_forward_drops_it': 'RaisesAfter',
}


class A:
    pass


class B(A):
    def demote(self):
        self.__class__ = A
        return type(self).__name__, self.__class__.__name__

    def demote_by_setattr(self):
        setattr(self, '__class__', A)
        return type(self).__name__, self.__class__.__name__

    def demote_by_alias(self):
        me = self
        me.__class__ = A
        return type(self).__name__, self.__class__.__name__


class Slotted:
    __slots__ = ('a',)


class Logged(A):
    log = []

    def __setattr__(self, name, value):
        Logged.log.append(name)
        super().__setattr__(name, value)


class Target(A):
    pass


class ViaObject(A):
    def __setattr__(self, name, value):
        object.__setattr__(self, name, value)


class Frozen(A):
    def __setattr__(self, name, value):
        raise AttributeError('frozen: %s' % name)


class Keeper(A):
    def __setattr__(self, name, value):
        if name == '__class__':
            object.__setattr__(self, '_kept', value.__name__)
            return
        object.__setattr__(self, name, value)


class LooksInside(A):
    seen = []

    def __setattr__(self, name, value):
        super().__setattr__(name, value)
        LooksInside.seen.append(type(self).__name__)


class RaisesAfter(A):
    def __setattr__(self, name, value):
        super().__setattr__(name, value)
        raise ValueError('after')


class SubModule(types.ModuleType):
    pass


class OwnClassProperty(A):
    @property
    def __class__(self):
        return self.__dict__.get('_k', OwnClassProperty)

    @__class__.setter
    def __class__(self, value):
        self.__dict__['_k'] = value


def _outcome(call):
    try:
        return call()
    except Exception as exc:
        return '%s: %s' % (type(exc).__name__, exc)


def _after(assign):
    o = B()
    assign(o)
    return type(o).__name__, o.__dict__


def _forwarding_statement():
    Logged.log.clear()
    o = Logged()
    o.__class__ = Target
    return type(o).__name__, list(Logged.log), o.__dict__


def _forwarding_setattr():
    Logged.log.clear()
    o = Logged()
    setattr(o, '__class__', Target)
    return type(o).__name__, list(Logged.log)


def _via_object():
    o = ViaObject()
    o.__class__ = Target
    return type(o).__name__


def _frozen():
    o = Frozen()
    o.__class__ = Target
    return type(o).__name__


def _keeper():
    o = Keeper()
    o.__class__ = Target
    return type(o).__name__, o.__dict__


def _mock():
    out = []
    for m in Mock(), MagicMock():
        before = isinstance(m, int)
        m.__class__ = int
        out.append((before, isinstance(m, int), type(m).__name__,
                    m.__class__.__name__))
        m.foo
    return out


def _type_built():
    log = []

    def sa(self, name, value):
        log.append(name)
        object.__setattr__(self, name, value)
    X = type('X', (), {'__setattr__': sa})
    Y = type('Y', (), {})
    o = X()
    o.__class__ = Y
    return type(o).__name__, log


def _metaclass(build, assign):
    class M1(type):
        pass

    class M2(type):
        pass
    C = build(M1)
    assign(C, M2)
    return type(C).__name__


def _class_statement(meta):
    class C(metaclass=meta):
        pass
    return C


def _set_by_setattr(o, cls):
    setattr(o, '__class__', cls)


def _set_by_statement(o, cls):
    o.__class__ = cls


def _module(assign):
    m = types.ModuleType('m')
    assign(m, SubModule)
    return type(m).__name__


def _del_assigns():
    class Was:
        pass
    kept = []

    class Dying:
        def __del__(self):
            self.__class__ = Was
            kept.append(self)
    errors = []
    old = sys.unraisablehook
    sys.unraisablehook = lambda u: errors.append(str(u.exc_value))
    try:
        dying = [Dying() for _ in range(3)]
        del dying
        gc.collect()
        gc.collect()
    finally:
        sys.unraisablehook = old
    return [type(o).__name__ for o in kept], errors


def _own_property(assign):
    o = OwnClassProperty()
    assign(o, Target)
    return type(o).__name__, o.__class__.__name__


def _later_change_from_outside():
    o = B()
    o.demote()
    o.__class__ = Target
    return type(o).__name__, o.__class__.__name__


def _looks_inside():
    LooksInside.seen.clear()
    o = LooksInside()
    o.__class__ = Target
    return type(o).__name__, list(LooksInside.seen)


def _raises_after():
    o = RaisesAfter()
    try:
        o.__class__ = Target
    except ValueError:
        pass
    return type(o).__name__


def _results():
    # Each row is run through _outcome, so a row that raises counts as one
    # disagreement instead of stopping the file.
    rows = {
        'statement': lambda: _after(lambda o: _set_by_statement(o, A)),
        'builtin_setattr': lambda: _after(lambda o: setattr(o, '__class__', A)),
        'object_setattr': lambda: _after(
            lambda o: object.__setattr__(o, '__class__', A)),
        'a_class_s_setattr': lambda: _after(
            lambda o: A.__setattr__(o, '__class__', A)),
        'bound_setattr': lambda: _after(lambda o: o.__setattr__('__class__', A)),
        'object_setattr_to_int_refused':
            lambda: object.__setattr__(B(), '__class__', int),
        'setattr_to_int_refused': lambda: setattr(B(), '__class__', int),
        'setattr_to_a_non_class_refused': lambda: setattr(B(), '__class__', 5),
        'setattr_layout_refused': lambda: setattr(B(), '__class__', Slotted),
        'forwarding_setattr_runs_for_the_statement': _forwarding_statement,
        'forwarding_setattr_runs_for_setattr': _forwarding_setattr,
        'forwarding_through_object_setattr': _via_object,
        'a_raising_setattr_refuses': _frozen,
        'a_setattr_that_keeps_the_class': _keeper,
        'mock_class_assignable': _mock,
        'a_type_built_class_setattr': _type_built,
        'metaclass_by_setattr':
            lambda: _metaclass(_class_statement, _set_by_setattr),
        'metaclass_of_a_type_built_class':
            lambda: _metaclass(lambda m: m('C', (), {}), _set_by_statement),
        'metaclass_of_a_type_built_class_by_setattr':
            lambda: _metaclass(lambda m: m('C', (), {}), _set_by_setattr),
        'module_by_setattr': lambda: _module(_set_by_setattr),
        'module_by_object_setattr': lambda: _module(
            lambda m, c: object.__setattr__(m, '__class__', c)),
        'module_by_statement': lambda: _module(_set_by_statement),
        'del_assigns_the_class': _del_assigns,
        'a_class_property_takes_the_statement':
            lambda: _own_property(_set_by_statement),
        'a_class_property_takes_setattr': lambda: _own_property(_set_by_setattr),
        'a_class_property_takes_object_setattr': lambda: _own_property(
            lambda o, c: object.__setattr__(o, '__class__', c)),
        'a_later_change_from_outside_wins': _later_change_from_outside,
    }
    return {k: _outcome(f) for k, f in rows.items()}


def _grail_limits():
    rows = {
        'self_assignment_in_a_method': lambda: B().demote(),
        'setattr_of_self_in_a_method': lambda: B().demote_by_setattr(),
        'aliased_self_in_a_method': lambda: B().demote_by_alias(),
        'type_inside_the_setattr_is_the_old_class': _looks_inside,
        'a_setattr_raising_after_the_forward_drops_it': _raises_after,
    }
    return {k: _outcome(f) for k, f in rows.items()}


def _compare(expected, actual):
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in expected.items()}


RESULTS = _compare(EXPECTED, _results())
LIMITS = _compare(GRAIL_LIMITS, _grail_limits())


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


def limit_mismatches():
    return [k + ' ' + v for k, v in LIMITS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    elif sys.argv[1:] == ['--emit-limits']:
        for k, v in _grail_limits().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
        # These assert a Grail LIMITATION, so CPython is expected to differ:
        # XFAIL is that expected difference; XPASS means it has gone, and the
        # check should move up into EXPECTED.
        print('--- documented Grail limits: CPython is expected to differ ---')
        for k, v in LIMITS.items():
            print('XPASS' if v is True else 'XFAIL', k)

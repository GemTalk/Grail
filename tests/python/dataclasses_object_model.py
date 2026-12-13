"""Fixture: the parts of the object model test_dataclasses reaches, each of
which Grail got wrong.

* A property DELETER applied as an ordinary decorator -- ``foo = property()``
  in the body, then ``@foo.deleter`` -- handed the property a handle on the
  getter's selector, under which nothing was compiled: ``fdel.__code__``
  raised, and calling ``fdel`` recursed.  dataclass(slots=True) reads
  ``fdel.__code__`` to fix up the ``__class__`` cell.
* A missing-argument TypeError names the function's ``__qualname__`` as it is
  when called.  dataclasses builds ``__init__`` as a nested def of
  ``__create_fn__`` and then renames it, so ``A()`` reads ``A.__init__()
  missing ...``.
* A ``__setattr__`` assigned to a class after it exists -- what frozen=True
  installs -- is what ``self.x = v`` in the class's own methods calls.  Those
  stores went to the slot directly, so a frozen dataclass's __post_init__
  could assign.
* A built-in callable has neither ``__annotate__`` nor ``__annotations__``:
  ``@dataclass(slots=True, init=False)`` leaves ``F.__init__`` as
  object.__init__, without one.
* A class a three-argument ``type()`` builds -- make_dataclass's, a slots
  dataclass's -- pickles at every protocol, 0 and 1 included, and a class
  bound under a name other than its own is a PicklingError.  The pickling
  checks run from ``pickling_checks()``, once the module is importable by its
  own name, so they need no import during the module's own execution.

Every expected value is CPython 3.14's answer.
"""

import pickle
from dataclasses import dataclass, make_dataclass

RESULTS = {}


def check(name, got, want):
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def attempt(fn):
    try:
        return ('ok', fn())
    except Exception as e:
        return (type(e).__name__, str(e))


# -- A property deleter is the deleter function ------------------------------

def _deleter_only():
    class A:
        foo = property()

        @foo.deleter
        def foo(slf):
            slf.deleted = True
    return A


_A = _deleter_only()
_a = _A()
_fdel = _A.__dict__['foo'].fdel


def _call_fdel():
    _fdel(_a)
    return _a.deleted


check('deleter_has_its_code', attempt(lambda: _fdel.__code__.co_name), ('ok', 'foo'))
check('deleter_called_directly', attempt(_call_fdel), ('ok', True))
check('deleter_is_named_for_the_property', attempt(lambda: _fdel.__name__), ('ok', 'foo'))


class _GetterAndDeleter:
    @property
    def foo(slf):
        return 'got'

    @foo.deleter
    def foo(slf):
        return 'deleted'


check('deleter_code_is_not_the_getters',
      attempt(lambda: _GetterAndDeleter.__dict__['foo'].fdel.__code__
              is not _GetterAndDeleter.__dict__['foo'].fget.__code__), ('ok', True))


@dataclass(slots=True)
class _SlotsDeleter:
    foo = property()

    @foo.deleter
    def foo(slf):
        return __class__


check('slots_dataclass_with_a_deleter', attempt(lambda: type(_SlotsDeleter()).__name__),
      ('ok', '_SlotsDeleter'))


# -- A missing-argument error names the live __qualname__ --------------------

def _make_positional():
    def inner(a, b):
        pass
    return inner


def _make_keyword_only():
    def inner(*, k):
        pass
    return inner


_renamed = _make_positional()
_renamed.__qualname__ = 'Renamed.inner'
_renamed_kw = _make_keyword_only()
_renamed_kw.__qualname__ = 'Renamed.kw'
_plain = _make_positional()

check('missing_positional_names_the_live_qualname', attempt(lambda: _renamed()),
      ('TypeError', "Renamed.inner() missing 2 required positional arguments: 'a' and 'b'"))
check('missing_keyword_only_names_the_live_qualname', attempt(lambda: _renamed_kw()),
      ('TypeError', "Renamed.kw() missing 1 required keyword-only argument: 'k'"))
check('an_unrenamed_function_keeps_its_qualname', attempt(lambda: _plain()),
      ('TypeError',
       "_make_positional.<locals>.inner() missing 2 required positional arguments: 'a' and 'b'"))


@dataclass
class _Point:
    x: int
    y: int


check('dataclass_init_is_named_for_its_class', attempt(lambda: _Point()),
      ('TypeError', "_Point.__init__() missing 2 required positional arguments: 'x' and 'y'"))


# -- A __setattr__ assigned later sees the class's own stores ----------------

class _Refusing:
    def set_x(self):
        self.x = 5

    def bump_y(self):
        self.y = 1
        self.y *= 2


def _refuse(self, name, value):
    raise AttributeError('refused ' + name)


_Refusing.__setattr__ = _refuse

check('assigned_setattr_sees_a_method_store', attempt(lambda: _Refusing().set_x()),
      ('AttributeError', 'refused x'))
check('assigned_setattr_sees_an_augmented_store', attempt(lambda: _Refusing().bump_y()),
      ('AttributeError', 'refused y'))


class _Scaling:
    def set_x(self):
        self.x = 5


def _scale(self, name, value):
    object.__setattr__(self, name, value * 10)


_Scaling.__setattr__ = _scale


def _scaled():
    s = _Scaling()
    s.set_x()
    return s.x


check('assigned_setattr_stores_through_object', attempt(_scaled), ('ok', 50))


@dataclass(frozen=True)
class _Frozen:
    x: int = 0

    def __post_init__(self):
        self.x *= 2


check('frozen_post_init_cannot_assign', attempt(lambda: _Frozen()),
      ('FrozenInstanceError', "cannot assign to field 'x'"))


# -- A built-in callable has no annotations ----------------------------------

for _label, _obj in [('wrapper_descriptor', object.__init__), ('builtin_function', len),
                     ('method_descriptor', str.join), ('builtin_method', [].append),
                     ('method_wrapper', (1).__add__)]:
    check('no_annotate_on_' + _label, hasattr(_obj, '__annotate__'), False)
    check('no_annotations_on_' + _label, hasattr(_obj, '__annotations__'), False)


def _annotated(x: int) -> str:
    pass


check('a_function_keeps_its_annotations', _annotated.__annotations__,
      {'x': int, 'return': str})


@dataclass(slots=True, init=False)
class _NoInit:
    x: int


check('slots_init_false_leaves_object_init', hasattr(_NoInit.__init__, '__annotate__'), False)


# -- A type()-built class pickles --------------------------------------------

Made = make_dataclass('Made', [('x', int)])
TypeBuilt = type('TypeBuilt', (), {'__eq__': lambda self, other: type(other) is type(self)})
Misnamed = make_dataclass('NotMisnamed', [('x', int)])


@dataclass(frozen=True, slots=True)
class FrozenSlots:
    foo: str
    bar: int


def pickling_checks():
    """Run once this module can be imported by its own name: pickle finds a
    class through ``sys.modules[cls.__module__]``."""
    for proto in range(pickle.HIGHEST_PROTOCOL + 1):
        check('make_dataclass_pickles_at_protocol_%d' % proto,
              attempt(lambda: pickle.loads(pickle.dumps(Made(1), proto)) == Made(1)),
              ('ok', True))
        check('frozen_slots_pickles_at_protocol_%d' % proto,
              attempt(lambda: pickle.loads(pickle.dumps(FrozenSlots('a', 1), proto))
                      == FrozenSlots('a', 1)), ('ok', True))
        check('misnamed_class_is_a_pickling_error_at_protocol_%d' % proto,
              attempt(lambda: pickle.dumps(Misnamed, proto))[0], 'PicklingError')
    check('type_built_instance_pickles_at_protocol_0',
          attempt(lambda: pickle.loads(pickle.dumps(TypeBuilt(), 0)) == TypeBuilt()),
          ('ok', True))


if __name__ == '__main__':
    pickling_checks()
    for _name in sorted(RESULTS):
        _v = RESULTS[_name]
        print('%-4s %s' % ('OK' if _v is True else 'FAIL', _name),
              '' if _v is True else _v)

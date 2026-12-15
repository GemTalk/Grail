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
* A slots class built from a class that ALREADY EXISTS -- ``B =
  dataclass(slots=True)(A)``, not the decorator on the class statement --
  answers itself for ``__class__``, and zero-argument super() works in its
  methods.  In a function, B's methods answered A and super() raised
  TypeError: dataclasses re-points the methods' ``__class__`` cell at B, and
  only a module-scope class honoured the write.  The module-scope checks hold
  on the IR arm only: the text arm reads a module-level class's ``__class__``
  by name off the module, and ``_ModuleA`` still names A.  A property's
  deleter, and a decorated property's setter, read it by name on the IR arm
  too: they compile under a private selector, and were left to the text.
* dataclass(slots=True) finds the ``__class__`` cell it re-points through a
  method's ``co_freevars`` and ``__closure__``.  A decorator in the class body
  that copies a method's ``__qualname__`` -- ``functools.wraps`` -- left EVERY
  method of the class reporting no free variable, and a property's setter and
  deleter never reported one, so the slots class's methods answered the old
  class, and super() in them raised TypeError.

Every expected value is CPython 3.14's answer, except GRAIL_ONLY's: those
document a deliberate difference, and CPython is expected to disagree.
"""

import functools
import inspect
import pickle
from dataclasses import dataclass, make_dataclass

RESULTS = {}
# name -> True when Grail's deliberate answer holds; printed as XFAIL (CPython
# disagrees, as expected) or XPASS (it no longer does, so the check is stale).
GRAIL_ONLY = {}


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


# -- A slots class built from an existing class answers itself -------------

class _Plain:
    pass


def _slots_from_existing():
    class A(_Plain):
        def cls(self):
            return __class__

        def sup(self):
            return super().__init_subclass__ is not None

        @property
        def prop(self):
            return __class__
    return A, dataclass(slots=True)(A)


_LocalA, _LocalB = _slots_from_existing()
check('manual_slots_class_answers_itself_in_a_function',
      attempt(lambda: _LocalB().cls() is _LocalB), ('ok', True))
check('manual_slots_class_has_zero_arg_super_in_a_function',
      attempt(lambda: _LocalB().sup()), ('ok', True))
check('manual_slots_property_answers_itself_in_a_function',
      attempt(lambda: _LocalB().prop is _LocalB), ('ok', True))


class _ModuleA(_Plain):
    def cls(self):
        return __class__

    def sup(self):
        return super().__init_subclass__ is not None


_ModuleB = dataclass(slots=True)(_ModuleA)
# IR arm only in Grail: the text arm reads __class__ here by the name, which
# still holds A (DataclassesObjectModelTestCase pins that).
check('manual_slots_class_answers_itself_at_module_scope',
      attempt(lambda: _ModuleB().cls() is _ModuleB), ('ok', True))
check('manual_slots_class_has_zero_arg_super_at_module_scope',
      attempt(lambda: _ModuleB().sup()), ('ok', True))


def _slots_decorated():
    @dataclass(slots=True)
    class D(_Plain):
        def cls(self):
            return __class__

        def sup(self):
            return super().__init_subclass__ is not None
    return D


_Decorated = _slots_decorated()
check('decorated_slots_class_answers_itself_in_a_function',
      attempt(lambda: _Decorated().cls() is _Decorated), ('ok', True))
check('decorated_slots_class_has_zero_arg_super_in_a_function',
      attempt(lambda: _Decorated().sup()), ('ok', True))

# CPython's A and B share their function objects and so the one cell, and A's
# methods answer B from then on -- the side effect test_remembered_class's own
# comment calls undesirable.  Grail keeps A for A's methods.
GRAIL_ONLY['the_original_class_keeps_answering_itself_in_a_function'] = (
    attempt(lambda: _LocalA().cls() is _LocalA) == ('ok', True))
GRAIL_ONLY['the_original_class_keeps_answering_itself_at_module_scope'] = (
    attempt(lambda: _ModuleA().cls() is _ModuleA) == ('ok', True))


# -- dataclasses finds the class cell through a wrapper, a setter and a deleter

def _wraps(f):
    @functools.wraps(f)
    def wrapper(*args, **kwargs):
        return f(*args, **kwargs)
    return wrapper


class _Wrapped:
    @_wraps
    def foo(self):
        return __class__

    def bar(self):
        return __class__


class _Accessors:
    @property
    def x(self):
        return __class__

    @x.setter
    def x(self, v):
        self.seen = __class__

    @x.deleter
    def x(self):
        self.seen = __class__


check('a_method_beside_a_wrapped_one_has_the_class_cell',
      _Wrapped.bar.__code__.co_freevars, ('__class__',))
check('a_wrapped_method_has_the_class_cell',
      inspect.unwrap(_Wrapped.__dict__['foo']).__code__.co_freevars, ('__class__',))
check('a_property_setter_has_the_class_cell',
      (_Accessors.x.fset.__code__.co_freevars, len(_Accessors.x.fset.__closure__ or ())),
      (('__class__',), 1))
check('a_property_deleter_has_the_class_cell',
      (_Accessors.x.fdel.__code__.co_freevars, len(_Accessors.x.fdel.__closure__ or ())),
      (('__class__',), 1))


def _slots_wrapped():
    @dataclass(slots=True)
    class W:
        @_wraps
        def foo(self):
            return __class__

        @_wraps
        def sup(self):
            return super().__init_subclass__ is not None
    return W


def _slots_deleter():
    @dataclass(slots=True)
    class D:
        foo = property()

        @foo.deleter
        def foo(slf):
            slf_class.append(__class__)
    slf_class = []

    def deleted():
        del D().foo
        return slf_class[0] is D
    return deleted


_SlotsWrapped = _slots_wrapped()
check('decorated_slots_class_reaches_a_wrapped_method_in_a_function',
      (attempt(lambda: _SlotsWrapped().foo() is _SlotsWrapped), attempt(lambda: _SlotsWrapped().sup())),
      (('ok', True), ('ok', True)))
check('decorated_slots_class_reaches_a_deleter_in_a_function',
      attempt(_slots_deleter()), ('ok', True))


# -- A property's deleter, and a decorated property's setter, at module scope
# Both compile under a private selector, the getter's being taken, and that
# kept them on the text path, which reads __class__ by the name: A.

class _ModuleAccessorsA:
    @property
    @_wraps
    def x(slf):
        return __class__

    @x.setter
    def x(slf, v):
        raise LookupError(__class__)

    @x.deleter
    def x(slf):
        raise LookupError(__class__)


_ModuleAccessorsB = dataclass(slots=True)(_ModuleAccessorsA)


def _class_raised_by(fn):
    try:
        fn()
    except LookupError as e:
        return e.args[0]


def _set_x():
    _ModuleAccessorsB().x = 1


def _del_x():
    del _ModuleAccessorsB().x


# IR arm only in Grail, as manual_slots_class_answers_itself_at_module_scope.
check('a_property_deleter_answers_the_slots_class_at_module_scope',
      _class_raised_by(_del_x) is _ModuleAccessorsB, True)
check('a_decorated_property_setter_answers_the_slots_class_at_module_scope',
      _class_raised_by(_set_x) is _ModuleAccessorsB, True)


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
    print('--- deliberate Grail differences: CPython is expected to differ ---')
    for _name in sorted(GRAIL_ONLY):
        print('%-5s %s' % ('XPASS' if GRAIL_ONLY[_name] is True else 'XFAIL', _name))

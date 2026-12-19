"""Edges of the object protocol that test_class reaches.

* ``c.__new__`` on an instance answers object's ``__new__``.  Grail took
  object's two arities of ``__new__`` for a class attribute's getter and
  setter, and the read ALLOCATED an instance.
* object has no ``__getattr__``.  Grail's is the attribute-miss default, and
  ``hasattr(object(), '__getattr__')`` was True.
* A store or delete the type refuses because the name is the TYPE's -- a
  class attribute or a method on a class with no ``__dict__`` -- says the
  attribute is read-only.  Grail said the object had no such attribute.
* A comparison or binary operator whose dunder is a descriptor raising
  AttributeError takes the dunder as absent (``lookup_maybe_method``), so
  ``E() == E()`` is False, not an error.  Another exception still propagates.
* ``del a`` in a class body takes ``a`` out of the namespace, and a later
  ``a = 3`` puts it back at the end of the class's ``__dict__``.

Every expectation was measured against CPython 3.14.
"""

RESULTS = {}


def check(name, fn, want):
    got = outcome(fn)
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


class Custom:
    pass


def instance_new():
    c = Custom()
    new = c.__new__
    made = new(Custom)
    return (callable(new), type(new).__name__, new is Custom.__new__,
            type(made) is Custom, made is not c)


check('c.__new__ answers object.__new__ rather than calling it',
      instance_new, (True, 'builtin_function_or_method', True, True, True))


class WithGetattr:
    def __getattr__(self, name):
        return 'computed ' + name


class AssignedGetattr:
    __getattr__ = lambda self, name: 'assigned ' + name


class SubOfGetattr(WithGetattr):
    def __getattr__(self, name):
        return super().__getattr__(name).upper()


def getattr_visibility():
    return ([hasattr(x, '__getattr__') for x in (object, object(), Custom, Custom())],
            hasattr(WithGetattr(), '__getattr__'), WithGetattr().spam,
            hasattr(AssignedGetattr(), '__getattr__'), AssignedGetattr().eggs,
            SubOfGetattr().ham)


check('object has no __getattr__, a class that defines one does',
      getattr_visibility,
      ([False, False, False, False], True, 'computed spam', True,
       'assigned eggs', 'COMPUTED HAM'))


def missing_attribute_still_raises():
    try:
        Custom().nope
    except AttributeError as e:
        return str(e), e.name
    return 'no error'


check('a missing attribute still raises AttributeError, named',
      missing_attribute_still_raises,
      ("'Custom' object has no attribute 'nope'", 'nope'))


class Slotted:
    y = 0
    __slots__ = ('z',)

    def m(self):
        pass


def store_message(fn):
    try:
        fn()
    except AttributeError as e:
        return str(e)
    return 'no error'


def slotted_store(name):
    def go():
        setattr(Slotted(), name, 0)
    return go


def slotted_delete(name):
    def go():
        delattr(Slotted(), name)
    return go


def object_store():
    object().__eq__ = 1


check('storing a class attribute on a slotted instance is read-only',
      lambda: store_message(slotted_store('y')),
      "'Slotted' object attribute 'y' is read-only")
check('deleting a class attribute on a slotted instance is read-only',
      lambda: store_message(slotted_delete('y')),
      "'Slotted' object attribute 'y' is read-only")
check('storing over a method on a slotted instance is read-only',
      lambda: store_message(slotted_store('m')),
      "'Slotted' object attribute 'm' is read-only")
check('storing a name the type lacks still says there is no __dict__',
      lambda: store_message(slotted_store('x')),
      "'Slotted' object has no attribute 'x' and no __dict__ for setting new attributes")
check('storing over object.__eq__ on object() is read-only',
      lambda: store_message(object_store),
      "'object' object attribute '__eq__' is read-only")


def booh(self):
    raise AttributeError('booh')


def bad_value(self):
    raise ValueError('bad')


class EqProp:
    __eq__ = property(booh)


class NeProp:
    __ne__ = property(booh)


class LtProp:
    __lt__ = property(booh)


class AddProp:
    __add__ = property(booh)


class RaddProp:
    __radd__ = property(booh)


class EqValueError:
    __eq__ = property(bad_value)


class EqCallRaises:
    def __eq__(self, other):
        raise AttributeError('from the call')


def eq_prop():
    a, b = EqProp(), EqProp()
    return a == b, a == a, a != b


def ordering_prop():
    return LtProp() < LtProp()


def add_prop():
    return AddProp() + 1


def radd_prop():
    return 1 + RaddProp()


check('an __eq__ whose descriptor raises AttributeError is absent',
      eq_prop, (False, True, True))
check('an __ne__ whose descriptor raises AttributeError is absent',
      lambda: NeProp() != NeProp(), True)
check('an __lt__ whose descriptor raises AttributeError is absent',
      ordering_prop,
      "TypeError: '<' not supported between instances of 'LtProp' and 'LtProp'")
check('an __add__ whose descriptor raises AttributeError is absent',
      add_prop, "TypeError: unsupported operand type(s) for +: 'AddProp' and 'int'")
check('an __radd__ whose descriptor raises AttributeError is absent',
      radd_prop, "TypeError: unsupported operand type(s) for +: 'int' and 'RaddProp'")
check('another exception from the descriptor propagates',
      lambda: EqValueError() == EqValueError(), 'ValueError: bad')
check('an AttributeError the method itself raises propagates',
      lambda: EqCallRaises() == EqCallRaises(), 'AttributeError: from the call')


def defined(cls):
    return [k for k in cls.__dict__ if not k.startswith('__')]


def order_after_del():
    class C:
        a = 1
        b = 2
        del a
        a = 3

    class D:
        a = 1
        b = 2
        del a

    class E:
        b = 1
        a = 2
        b = 3
    return defined(C), C.a, defined(D), hasattr(D, 'a'), defined(E), E.b


check('del in a class body moves a rebound name to the end',
      order_after_del, (['b', 'a'], 3, ['b'], False, ['b', 'a'], 3))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)

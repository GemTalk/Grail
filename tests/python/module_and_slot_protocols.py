"""Module repr, a module's __getattr__ and __dir__, and how slots are declared
and pickled.

* repr(module) follows CPython's _module_repr: the spec's name and origin
  first, then the loader's own repr, ``(namespace) from [...]'' for a
  NamespaceLoader, and only then __file__.
* A module-level __getattr__ or __dir__ that cannot be called with the
  arguments the protocol passes raises TypeError, as CPython's does.  A
  ``def __getattr__():'' with no parameter lost to object's own
  __getattr__, so ``m.nope'' was an AttributeError.  dir() ignored a
  __dir__ that was not callable.
* Slots are laid out in SORTED order, so two classes declaring the same
  names in a different order can swap __class__ (test_descr test_set_class).
* ``__qualname__'' and ``__classcell__'' may be slot names when the body binds
  neither (test_descr test_slots_special2), and a class body's own value for
  either is type-checked.
* object.__getstate__ answers ``(dict or None, slots)'' with the slot names
  taken from __slotnames__ or each class's own __slots__ -- also a
  __slots__ the compiler could not read, ``__slots__ = tuple(state)''
  (test_descr test_reduce, test_issue24097).

Every expectation was measured against CPython 3.14.
"""

import copy
import importlib.machinery
import pickle
from types import ModuleType

RESULTS = {}


def check(name, fn, want):
    got = outcome(fn)
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return type(e).__name__


# -- module repr ---------------------------------------------------------

class BareLoader:
    pass


class FullLoader:
    def get_filename(self, name):
        return f'/x/{name}.py'


def module_repr(loader=None, spec=False, delete_name=False, path=None):
    m = ModuleType('foo')
    if delete_name:
        del m.__name__
    if path is not None:
        loader._path = path
    if loader is not None:
        m.__loader__ = loader
    if spec:
        m.__spec__ = importlib.machinery.ModuleSpec('foo', loader)
    return repr(m).split(' object at')[0].replace(__name__, 'M')


check('a module with a loader class',
      lambda: module_repr(BareLoader), "<module 'foo' (<class 'M.BareLoader'>)>")
check('...and no __name__',
      lambda: module_repr(BareLoader, delete_name=True), "<module '?' (<class 'M.BareLoader'>)>")
check('a loader with get_filename but no spec',
      lambda: module_repr(FullLoader), "<module 'foo' (<class 'M.FullLoader'>)>")
check('a namespace loader',
      lambda: module_repr(importlib.machinery.NamespaceLoader('foo', ['bar'], 'baz'), spec=True),
      "<module 'foo' (namespace) from ['bar']>")
check('a spec with a custom loader',
      lambda: module_repr(BareLoader(), spec=True), "<module 'foo' (<M.BareLoader")
check('a custom loader with a _path is not a namespace',
      lambda: module_repr(BareLoader(), spec=True, path=['spam']), "<module 'foo' (<M.BareLoader")


# -- module __getattr__ and __dir__ ------------------------------------------

def bad_hooks(getattr_hook, dir_hook):
    m = ModuleType('bg')
    m.x = 1
    m.__getattr__ = getattr_hook
    m.__dir__ = dir_hook
    return outcome(lambda: m.nope), outcome(lambda: dir(m))


def no_args():
    return 'no args'


def one_arg(nope):
    return []


check('a module __getattr__/__dir__ that is a str',
      lambda: bad_hooks("Surprise!", "Surprise again!"), ('TypeError', 'TypeError'))
check('a module __getattr__/__dir__ of the wrong arity',
      lambda: bad_hooks(no_args, one_arg), ('TypeError', 'TypeError'))


def direct_call():
    m = ModuleType('dc')
    m.__getattr__ = no_args
    return outcome(lambda: m.__getattr__('x'))


check('calling a zero-parameter module __getattr__ with one argument', direct_call, 'TypeError')


def good_hooks():
    m = ModuleType('gh')
    m.__getattr__ = lambda name: 'got ' + name
    m.__dir__ = lambda: ['b', 'a']
    return m.nope, dir(m)


check('a working module __getattr__ and __dir__', good_hooks, ('got nope', ['a', 'b']))


# -- slot layout -------------------------------------------------------------

def swap_class():
    class G(object):
        __slots__ = ["a", "b"]

    class H(object):
        __slots__ = ["b", "a"]
    x = G()
    x.a, x.b = 1, 2
    x.__class__ = H
    return type(x).__name__, x.a, x.b


check('__class__ swaps between the same slots in another order', swap_class, ('H', 1, 2))


def classcell_slot():
    class C1:
        def __init__(self):
            self.b = 42

    class C2(C1):
        __slots__ = ["__classcell__"]

        def __init__(self):
            super().__init__()
    c = C2()
    r = [type(C2.__dict__["__classcell__"]).__name__, c.b, hasattr(c, '__classcell__')]
    c.__classcell__ = 7
    r.append(c.__classcell__)
    return r


check('__classcell__ as a slot name', classcell_slot, ['member_descriptor', 42, False, 7])


def qualname_slot():
    class Q1:
        __slots__ = ["__qualname__"]
    q = Q1()
    r = [Q1.__qualname__.split('.')[-1], type(Q1.__dict__["__qualname__"]).__name__,
         hasattr(q, '__qualname__')]
    q.__qualname__ = 'q'
    r.append(q.__qualname__)
    return r


check('__qualname__ as a slot name', qualname_slot, ['Q1', 'member_descriptor', False, 'q'])


def body_classcell(slots):
    if slots:
        class C3:
            __classcell__ = 42
            __slots__ = ["__classcell__"]
    else:
        class C4:
            __classcell__ = 42
    return 'built'


def body_qualname(slots):
    if slots:
        class Q2:
            __qualname__ = object()
            __slots__ = ["__qualname__"]
    else:
        class Q3:
            __qualname__ = object()
    return 'built'


check('a body __classcell__ that is no cell, with the slot', lambda: body_classcell(True), 'TypeError')
check('a body __classcell__ that is no cell, without the slot', lambda: body_classcell(False), 'TypeError')
check('a body __qualname__ that is no str, with the slot', lambda: body_qualname(True), 'TypeError')
check('a body __qualname__ that is no str, without the slot', lambda: body_qualname(False), 'TypeError')


# -- __getstate__ ------------------------------------------------------------

STATE = {'cheese': -401}


class Computed:
    __slots__ = tuple(STATE)

    def __init__(self):
        for name, value in STATE.items():
            setattr(self, name, value)


class Private:
    __slots__ = tuple(['__secret', 'pub'])

    def __init__(self):
        self.__secret = 1
        self.pub = 2


class Literal:
    __slots__ = ('cheese',)

    def __init__(self):
        self.cheese = -401


class Attrs:
    def __init__(self):
        self.a = 1


check('a computed __slots__ is the slots half', lambda: Computed().__getstate__(),
      (None, {'cheese': -401}))
check('...through __reduce_ex__', lambda: Computed().__reduce_ex__(2)[2],
      (None, {'cheese': -401}))
check('...with a private name mangled', lambda: Private().__getstate__(),
      (None, {'_Private__secret': 1, 'pub': 2}))
check('a literal __slots__', lambda: Literal().__getstate__(), (None, {'cheese': -401}))
check('no slots', lambda: Attrs().__getstate__(), {'a': 1})
check('a computed-slot object copies', lambda: copy.deepcopy(Computed()).cheese, -401)
check('...and pickles', lambda: pickle.loads(pickle.dumps(Computed(), 2)).cheese, -401)


def slotnames():
    class S(str):
        pass

    class A:
        __slotnames__ = [S('spam')]

        def __getattr__(self, attr):
            if attr == 'spam':
                A.__slotnames__[:] = [S('spam')]
                return 42
            raise AttributeError
    return A().__reduce_ex__(2)[2:]


check('__slotnames__ names the slots, read as attributes', slotnames,
      ((None, {'spam': 42}), None, None))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)

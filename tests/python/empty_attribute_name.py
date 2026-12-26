"""An attribute named '' is legal, as in CPython (#2763).

``setattr(obj, '', v)'' stores it, ``getattr(obj, '')'' reads it back and
``obj.__dict__'' lists it; before one is stored, ``'' in obj.__dict__'' is
False, ``obj.__dict__['']'' is a KeyError and getattr is an AttributeError.
Grail keeps a namespace's string keys as the VM's dynamic instance variables,
which refuse an empty name with an error no ``except'' catches, so every one of
these used to stop the program.  argparse's Namespace.__contains__ asks
``key in self.__dict__'', and test_argparse asks it with ''.

Instances, modules, functions and classes, an instance that also holds a
non-string key, and an instance reading its class's '' (bound, shadowed by
its own, or overridden by a property).  A miss of '' goes to __getattr__, an
instance's or a metaclass's, as any other name's does: unittest's _FailedTest
answers the name it was built with there, and test_loader builds one with ''.

EXPECTED is CPython 3.14's output, printed by ``--emit''; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import argparse
import sys
import types

r = {}


def err(thunk):
    try:
        return thunk()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class C:
    def m(self):
        return 'm'

    @property
    def p(self):
        return 'p'


# ---- an instance, before anything is stored under ''
c = C()
c.x = 1
r["'' in c.__dict__"] = err(lambda: '' in c.__dict__)
r["c.__dict__.get('')"] = err(lambda: c.__dict__.get(''))
r["c.__dict__['']"] = err(lambda: c.__dict__[''])
r["del c.__dict__['']"] = err(lambda: c.__dict__.__delitem__(''))
r["c.__dict__.pop('', 'd')"] = err(lambda: c.__dict__.pop('', 'd'))
r["c.__dict__.pop('')"] = err(lambda: c.__dict__.pop(''))
r["hasattr(c, '')"] = err(lambda: hasattr(c, ''))
r["getattr(c, '', 'd')"] = err(lambda: getattr(c, '', 'd'))
r["getattr(c, '')"] = err(lambda: getattr(c, ''))
r["delattr(c, '')"] = err(lambda: delattr(c, ''))

# ---- stored through setattr
r["setattr(c, '', 5)"] = err(lambda: setattr(c, '', 5))
r["getattr(c, '') after setattr"] = err(lambda: getattr(c, ''))
r["hasattr(c, '') after setattr"] = err(lambda: hasattr(c, ''))
r["'' in c.__dict__ after setattr"] = err(lambda: '' in c.__dict__)
r["c.__dict__ after setattr"] = err(lambda: dict(c.__dict__))
r["list(c.__dict__) after setattr"] = err(lambda: list(c.__dict__))
r["len(c.__dict__) after setattr"] = err(lambda: len(c.__dict__))
r["vars(c)[''] after setattr"] = err(lambda: vars(c)[''])
r["c.__dict__.copy() after setattr"] = err(lambda: c.__dict__.copy())
r["c.x, c.m(), c.p after setattr"] = err(lambda: (c.x, c.m(), c.p))
r["setattr(c, '', 6) replaces"] = err(lambda: (setattr(c, '', 6), getattr(c, ''))[1])
r["delattr(c, '') after setattr"] = err(lambda: delattr(c, ''))
r["hasattr(c, '') after delattr"] = err(lambda: hasattr(c, ''))
r["c.__dict__ after delattr"] = err(lambda: dict(c.__dict__))

# ---- the other ways in
c2 = C()
r["object.__setattr__(c2, '', 7)"] = err(lambda: object.__setattr__(c2, '', 7))
r["getattr(c2, '') after object.__setattr__"] = err(lambda: getattr(c2, ''))
r["object.__delattr__(c2, '')"] = err(lambda: object.__delattr__(c2, ''))
r["c2.__dict__[''] = 8"] = err(lambda: c2.__dict__.__setitem__('', 8))
r["getattr(c2, '') after __setitem__"] = err(lambda: getattr(c2, ''))
r["c2.__dict__.pop('')"] = err(lambda: c2.__dict__.pop(''))
r["c2.__dict__.setdefault('', 9)"] = err(lambda: c2.__dict__.setdefault('', 9))
r["c2.__dict__.setdefault('', 10) keeps"] = err(lambda: c2.__dict__.setdefault('', 10))
r["c2.__dict__.update({'': 11})"] = err(lambda: c2.__dict__.update({'': 11}))
r["getattr(c2, '') after update"] = err(lambda: getattr(c2, ''))
r["c2.__dict__.clear()"] = err(lambda: c2.__dict__.clear())
r["'' in c2.__dict__ after clear"] = err(lambda: '' in c2.__dict__)

# ---- beside a non-string key
c3 = C()
c3.__dict__[0] = 'zero'
r["c3: setattr '' beside a key 0"] = err(lambda: setattr(c3, '', 'empty'))
r["c3.__dict__"] = err(lambda: sorted(c3.__dict__.items(), key=repr))
r["c3.__dict__[0], getattr(c3, '')"] = err(lambda: (c3.__dict__[0], getattr(c3, '')))

# ---- argparse.Namespace
ns = argparse.Namespace(a=1)
r["'' in Namespace(a=1)"] = err(lambda: '' in ns)
r["'a' in Namespace(a=1)"] = err(lambda: 'a' in ns)
r["'' in Namespace(**{'': 2})"] = err(lambda: '' in argparse.Namespace(**{'': 2}))
r["Namespace(**{'': 2}) == Namespace(**{'': 2})"] = err(
    lambda: argparse.Namespace(**{'': 2}) == argparse.Namespace(**{'': 2}))

# ---- a module, and globals()
m = types.ModuleType('m')
r["getattr(m, '')"] = err(lambda: getattr(m, ''))
r["setattr(m, '', 5)"] = err(lambda: setattr(m, '', 5))
r["getattr(m, '') after setattr"] = err(lambda: getattr(m, ''))
r["m.__dict__[''] after setattr"] = err(lambda: m.__dict__[''])
r["'' in vars(m) after setattr"] = err(lambda: '' in vars(m))
r["delattr(m, '')"] = err(lambda: delattr(m, ''))
r["delattr(m, '') again"] = err(lambda: delattr(m, ''))
r["'' in globals()"] = err(lambda: '' in globals())
r["globals()[''] = 1"] = err(lambda: globals().__setitem__('', 1))
r["globals()['']"] = err(lambda: globals()[''])
r["del globals()['']"] = err(lambda: globals().__delitem__(''))
r["'' in globals() after del"] = err(lambda: '' in globals())


# ---- a function
def f():
    pass


r["'' in f.__dict__"] = err(lambda: '' in f.__dict__)
r["setattr(f, '', 5)"] = err(lambda: setattr(f, '', 5))
r["getattr(f, '') after setattr"] = err(lambda: getattr(f, ''))
r["f.__dict__ after setattr"] = err(lambda: dict(f.__dict__))


# ---- a class, and its subclass
class K:
    pass


class L(K):
    pass


r["getattr(K, '')"] = err(lambda: getattr(K, ''))
r["setattr(K, '', 5)"] = err(lambda: setattr(K, '', 5))
r["getattr(K, '') after setattr"] = err(lambda: getattr(K, ''))
r["K.__dict__.get('')"] = err(lambda: K.__dict__.get(''))
r["getattr(L, '') through the MRO"] = err(lambda: getattr(L, ''))


# ...and read through an instance, as CPython's generic getattr reads: the
# class's value answers, a function binds, the instance's own '' shadows a
# plain value, and a data descriptor wins over it.
def meth(self):
    return ('bound', type(self).__name__)


k = K()
r["getattr(K(), '') from the class"] = err(lambda: getattr(k, ''))
r["getattr(L(), '') from a base"] = err(lambda: getattr(L(), ''))
r["'' in K().__dict__"] = err(lambda: '' in k.__dict__)
r["k.__dict__[''] = 'own'"] = err(lambda: k.__dict__.__setitem__('', 'own'))
r["getattr(k, '') own shadows the class's"] = err(lambda: getattr(k, ''))
r["setattr(K, '', a def)"] = err(lambda: setattr(K, '', meth))
r["getattr(L(), '')() binds the def"] = err(lambda: getattr(L(), '')())
r["setattr(K, '', a classmethod)"] = err(
    lambda: setattr(K, '', classmethod(lambda cls: cls.__name__)))
r["getattr(L(), '')() binds the classmethod"] = err(lambda: getattr(L(), '')())
r["getattr(L, '')() off the class binds the classmethod"] = err(
    lambda: getattr(L, '')())
r["setattr(K, '', a property)"] = err(
    lambda: setattr(K, '', property(lambda self: 'prop')))
r["getattr(k, '') the property wins over own"] = err(lambda: getattr(k, ''))
r["getattr(K, '') off the class is the property"] = err(
    lambda: type(getattr(K, '')).__name__)
r["setattr(K, '', 5) again"] = err(lambda: setattr(K, '', 5))

r["delattr(K, '')"] = err(lambda: delattr(K, ''))
r["getattr(K, '', 'd') after delattr"] = err(lambda: getattr(K, '', 'd'))
r["getattr(k, '') own after the class's goes"] = err(lambda: getattr(k, ''))
r["getattr(K(), '', 'd') after delattr"] = err(lambda: getattr(K(), '', 'd'))

# ---- an exception instance
e = ValueError('v')
r["setattr(e, '', 5)"] = err(lambda: setattr(e, '', 5))
r["getattr(e, '') after setattr"] = err(lambda: getattr(e, ''))


# ---- a miss of '' goes to __getattr__, as any other name's does
class Hook:
    def __getattr__(self, name):
        return 'Hook.__getattr__(%r)' % name


class Picky:
    # unittest's _FailedTest: answers only the name it was built with.
    def __init__(self, name):
        self._name = name

    def __getattr__(self, name):
        if name != self._name:
            raise AttributeError('Picky has no %r' % name)
        return 'Picky(%r)' % name


class HookMeta(type):
    def __getattr__(cls, name):
        return 'HookMeta.__getattr__(%r)' % name


class Hooked(metaclass=HookMeta):
    pass


h = Hook()
r["getattr(Hook(), '')"] = err(lambda: getattr(h, ''))
r["getattr(Hook(), '', 'd')"] = err(lambda: getattr(h, '', 'd'))
r["hasattr(Hook(), '')"] = err(lambda: hasattr(h, ''))
r["setattr(Hook(), '', 1) then getattr"] = err(
    lambda: (setattr(h, '', 1), getattr(h, ''))[1])
r["getattr(Picky(''), '')"] = err(lambda: getattr(Picky(''), ''))
r["getattr(Picky('x'), '')"] = err(lambda: getattr(Picky('x'), ''))
r["getattr(Picky('x'), '', 'd')"] = err(lambda: getattr(Picky('x'), '', 'd'))
r["getattr(Hooked, '') through the metaclass"] = err(lambda: getattr(Hooked, ''))
r["getattr(Hooked(), '') has no hook"] = err(lambda: getattr(Hooked(), ''))
r["getattr(Hook, '') off the class has no hook"] = err(lambda: getattr(Hook, ''))

EXPECTED = {
    "'' in c.__dict__": False,
    "c.__dict__.get('')": None,
    "c.__dict__['']": "KeyError: ''",
    "del c.__dict__['']": "KeyError: ''",
    "c.__dict__.pop('', 'd')": 'd',
    "c.__dict__.pop('')": "KeyError: ''",
    "hasattr(c, '')": False,
    "getattr(c, '', 'd')": 'd',
    "getattr(c, '')": "AttributeError: 'C' object has no attribute ''",
    "delattr(c, '')": "AttributeError: 'C' object has no attribute ''",
    "setattr(c, '', 5)": None,
    "getattr(c, '') after setattr": 5,
    "hasattr(c, '') after setattr": True,
    "'' in c.__dict__ after setattr": True,
    'c.__dict__ after setattr': {'x': 1, '': 5},
    'list(c.__dict__) after setattr': ['x', ''],
    'len(c.__dict__) after setattr': 2,
    "vars(c)[''] after setattr": 5,
    'c.__dict__.copy() after setattr': {'x': 1, '': 5},
    'c.x, c.m(), c.p after setattr': (1, 'm', 'p'),
    "setattr(c, '', 6) replaces": 6,
    "delattr(c, '') after setattr": None,
    "hasattr(c, '') after delattr": False,
    'c.__dict__ after delattr': {'x': 1},
    "object.__setattr__(c2, '', 7)": None,
    "getattr(c2, '') after object.__setattr__": 7,
    "object.__delattr__(c2, '')": None,
    "c2.__dict__[''] = 8": None,
    "getattr(c2, '') after __setitem__": 8,
    "c2.__dict__.pop('')": 8,
    "c2.__dict__.setdefault('', 9)": 9,
    "c2.__dict__.setdefault('', 10) keeps": 9,
    "c2.__dict__.update({'': 11})": None,
    "getattr(c2, '') after update": 11,
    'c2.__dict__.clear()': None,
    "'' in c2.__dict__ after clear": False,
    "c3: setattr '' beside a key 0": None,
    'c3.__dict__': [('', 'empty'), (0, 'zero')],
    "c3.__dict__[0], getattr(c3, '')": ('zero', 'empty'),
    "'' in Namespace(a=1)": False,
    "'a' in Namespace(a=1)": True,
    "'' in Namespace(**{'': 2})": True,
    "Namespace(**{'': 2}) == Namespace(**{'': 2})": True,
    "getattr(m, '')": "AttributeError: module 'm' has no attribute ''",
    "setattr(m, '', 5)": None,
    "getattr(m, '') after setattr": 5,
    "m.__dict__[''] after setattr": 5,
    "'' in vars(m) after setattr": True,
    "delattr(m, '')": None,
    "delattr(m, '') again": "AttributeError: 'module' object has no attribute ''",
    "'' in globals()": False,
    "globals()[''] = 1": None,
    "globals()['']": 1,
    "del globals()['']": None,
    "'' in globals() after del": False,
    "'' in f.__dict__": False,
    "setattr(f, '', 5)": None,
    "getattr(f, '') after setattr": 5,
    'f.__dict__ after setattr': {'': 5},
    "getattr(K, '')": "AttributeError: type object 'K' has no attribute ''",
    "setattr(K, '', 5)": None,
    "getattr(K, '') after setattr": 5,
    "K.__dict__.get('')": 5,
    "getattr(L, '') through the MRO": 5,
    "getattr(K(), '') from the class": 5,
    "getattr(L(), '') from a base": 5,
    "'' in K().__dict__": False,
    "k.__dict__[''] = 'own'": None,
    "getattr(k, '') own shadows the class's": 'own',
    "setattr(K, '', a def)": None,
    "getattr(L(), '')() binds the def": ('bound', 'L'),
    "setattr(K, '', a classmethod)": None,
    "getattr(L(), '')() binds the classmethod": 'L',
    "getattr(L, '')() off the class binds the classmethod": 'L',
    "setattr(K, '', a property)": None,
    "getattr(k, '') the property wins over own": 'prop',
    "getattr(K, '') off the class is the property": 'property',
    "setattr(K, '', 5) again": None,
    "delattr(K, '')": None,
    "getattr(K, '', 'd') after delattr": 'd',
    "getattr(k, '') own after the class's goes": 'own',
    "getattr(K(), '', 'd') after delattr": 'd',
    "setattr(e, '', 5)": None,
    "getattr(e, '') after setattr": 5,
    "getattr(Hook(), '')": "Hook.__getattr__('')",
    "getattr(Hook(), '', 'd')": "Hook.__getattr__('')",
    "hasattr(Hook(), '')": True,
    "setattr(Hook(), '', 1) then getattr": 1,
    "getattr(Picky(''), '')": "Picky('')",
    "getattr(Picky('x'), '')": "AttributeError: Picky has no ''",
    "getattr(Picky('x'), '', 'd')": 'd',
    "getattr(Hooked, '') through the metaclass": "HookMeta.__getattr__('')",
    "getattr(Hooked(), '') has no hook": "AttributeError: 'Hooked' object has no attribute ''",
    "getattr(Hook, '') off the class has no hook": "AttributeError: type object 'Hook' has no attribute ''",
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in r.items()}


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k, v in RESULTS.items():
            print('%-4s %s' % ('OK' if v is True else 'FAIL', k), '' if v is True else v)

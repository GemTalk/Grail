"""A function's ``__annotations__`` is one dict, and a module's namespace has
no ``__annotate__`` it did not store.

CPython computes a function's ``__annotations__`` on the first read and keeps
it, so every read answers the same dict and a key added to it stays (#2922).
Grail built a new dict on every read for a module-level function and for every
method -- through the class, through an instance, inherited, a classmethod, a
staticmethod, and a method of a class built in a function -- on both arms, so
a mutation was lost on the next read.  A nested def already kept its dict; it
is checked here as a control, as are the rules the cache must not bend: an
assignment wins, ``__annotate__ = None`` keeps a dict already read, a
redefinition starts a new one, and an annotation that raises raises on every
read.

A module's namespace (#2923): a module under ``from __future__ import
annotations``, or one with no annotations at all, has no ``__annotate__`` key
-- ``vars(mod).get('__annotate__', d)`` is d and the bare name is a NameError.
Grail answered None, the module type's getset value, for both.  Not checked:
reading ``mod.__annotate__`` stores that None in CPython's namespace, which
Grail does not do.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))


def fresh(name):
    sys.modules.pop('pkg_annotations_identity.' + name, None)
    return importlib.import_module('pkg_annotations_identity.' + name)


def outcome(call):
    try:
        return call()
    except Exception as e:
        return type(e).__name__


def kept(fn):
    """Same dict twice, and a key added to it is there on the next read."""
    same = fn.__annotations__ is fn.__annotations__
    fn.__annotations__['added'] = 1
    return [same, 'added' in fn.__annotations__]


def top(a: int, b: 'str' = '') -> bool: ...


def bare(a): ...


def redefined(a: int): ...


FIRST_REDEFINED = redefined.__annotations__


def redefined(a: str): ...


def raising(a: not_yet_bound): ...


def assignable(a: int): ...


def keepable(a: int): ...


def unread(a: int): ...


class C:
    def m(self, x: int) -> str: ...

    def u(self, x): ...

    @classmethod
    def cm(cls, x: int): ...

    @staticmethod
    def sm(x: int): ...


class D(C):
    pass


def make_local():
    class L:
        def m(self, x: int): ...
    return L


def nested_def():
    def inner(a: int): ...
    return inner


def _results():
    r = {}
    r['module function'] = kept(top)
    r['module function, unannotated'] = kept(bare)
    r['method through the class'] = kept(C.m)
    r['method through an instance'] = [C().m.__annotations__ is C.m.__annotations__,
                                       'added' in C().m.__annotations__]
    r['inherited method'] = [D.m.__annotations__ is C.m.__annotations__,
                             D().m.__annotations__ is C.m.__annotations__]
    r['method, unannotated'] = kept(C.u)
    r['classmethod'] = [C.cm.__annotations__ is C.cm.__annotations__,
                        C().cm.__annotations__ is C.cm.__annotations__]
    r['staticmethod'] = kept(C.sm)
    L = make_local()
    r['method of a local class'] = kept(L.m) + [L().m.__annotations__ is L.m.__annotations__]
    r['nested def (control)'] = kept(nested_def())
    r['each nested def its own dict (control)'] = nested_def().__annotations__ is not nested_def().__annotations__
    r['redefinition starts a new dict'] = [FIRST_REDEFINED is not redefined.__annotations__,
                                           redefined.__annotations__['a'].__name__]

    assignable.__annotations__
    assignable.__annotations__ = {'z': 1}
    r['an assignment wins'] = [assignable.__annotations__, assignable.__annotations__ is assignable.__annotations__]
    keepable.__annotations__['k'] = 1
    keepable.__annotate__ = None
    r['__annotate__ = None keeps a dict read'] = sorted(keepable.__annotations__)
    unread.__annotate__ = None
    r['__annotate__ = None before a read'] = unread.__annotations__
    r['an annotation that raises, raises every time'] = [outcome(lambda: raising.__annotations__),
                                                        outcome(lambda: raising.__annotations__)]

    m563 = fresh('pep563')
    r['PEP 563 module namespace'] = ['__annotate__' in vars(m563), vars(m563).get('__annotate__', 'absent'),
                                     m563.__annotations__, m563.BARE]
    plain = fresh('plain')
    r['module with no annotations'] = ['__annotate__' in vars(plain), vars(plain).get('__annotate__', 'absent'),
                                       plain.BARE, plain.from_a_function()]
    m649 = fresh('pep649')
    r['PEP 649 module (control)'] = ['__annotate__' in vars(m649), callable(vars(m649).get('__annotate__')),
                                     m649.__annotations__['x'].__name__]
    r['this module'] = globals().get('__annotate__', 'absent')
    return r


EXPECTED = {
    'module function': [True, True],
    'module function, unannotated': [True, True],
    'method through the class': [True, True],
    'method through an instance': [True, True],
    'inherited method': [True, True],
    'method, unannotated': [True, True],
    'classmethod': [True, True],
    'staticmethod': [True, True],
    'method of a local class': [True, True, True],
    'nested def (control)': [True, True],
    'each nested def its own dict (control)': True,
    'redefinition starts a new dict': [True, 'str'],
    'an assignment wins': [{'z': 1}, True],
    '__annotate__ = None keeps a dict read': ['a', 'k'],
    '__annotate__ = None before a read': {},
    'an annotation that raises, raises every time': ['NameError', 'NameError'],
    'PEP 563 module namespace': [False, 'absent', {'x': 'int'}, 'NameError'],
    'module with no annotations': [False, 'absent', 'NameError', 'absent'],
    'PEP 649 module (control)': [True, True, 'int'],
    'this module': 'absent',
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

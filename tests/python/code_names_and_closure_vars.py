"""A code object's co_names, and inspect.getclosurevars' globals, builtins and
unbound names.

CPython lists in ``co_names`` every name its code takes by name rather than
by slot: globals (loaded, stored or deleted), attributes, imports and a
``super().x``'s attribute, first use first.  ``inspect.getclosurevars`` reads
the bytecode for two kinds of them: each LOAD_GLOBAL names a global or a
builtin, and each LOAD_ATTR an unbound name.  Grail has no bytecode and its
code objects had no co_names, so getclosurevars answered nothing but the
nonlocals.  The compiler now records the names and how each is loaded.

test_inspect's TestGetClosureVars asks for this.  Not covered, because Grail
still differs:

* ``__builtins__`` stored into an exec's globals after the exec: reading the
  function's ``__globals__`` writes the exec's old bindings back (#3150),
  which is what test_builtins_as_dict and test_builtins_as_module need;
* ``__class__`` in the nonlocals of a nested def or a staticmethod that calls
  ``super()``, which Grail's co_freevars leaves out (#3151).

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import inspect
import sys

r = {}

_global_ref = object()
G = 1


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def names(f):
    return outcome(lambda: list(f.__code__.co_names))


def closure(f):
    """getclosurevars as sorted names: nonlocals, globals, builtins, unbound."""
    def run():
        cv = inspect.getclosurevars(f)
        return [sorted(cv.nonlocals), sorted(cv.globals), sorted(cv.builtins),
                sorted(cv.unbound)]
    return outcome(run)


def closure_names(f):
    """getclosurevars without the nonlocals: globals, builtins, unbound."""
    c = closure(f)
    return c[1:] if isinstance(c, list) else c


# --- globals, builtins, attributes ------------------------------------------

def loads(x):
    print(x, G, unknown)                          # noqa: F821
    return x.attr.other(len)


def stores():
    global G, H
    G = G + 1
    H = 2
    del H
    o = object()
    o.y = 1
    o.z += 2
    del o.w
    return [len(v) for v in range(3) if v.real]


def imports(self):
    import os.path
    import collections.abc as cabc
    from json import dumps, loads as ld
    return super().method(os, cabc, dumps, ld)


def nested_scopes():
    @staticmethod
    def inner(p=min):
        return p, max, G
    class K(Exception, metaclass=type):
        z = q                                     # noqa: F821
    return inner, K, (r for r in rng if r), lambda: lam_global  # noqa: F821


def constants_and_cells():
    x = 1
    def g():
        return x, y_global                        # noqa: F821
    return g, True, None, False, __name__


lam = lambda v: v.imag + abs(v) + G               # noqa: E731


def statements(t):
    match t:
        case Point(x=0) as p:                     # noqa: F821
            return p
        case [1, *rest]:
            return rest
    try:
        pass
    except ValueError as e:
        raise RuntimeError from e
    with open(t) as fh:
        fh.read()
    assert t, msg                                 # noqa: F821
    for i in it:                                  # noqa: F821
        pass
    while cond:                                   # noqa: F821
        break
    if sel:                                       # noqa: F821
        pass
    return f"{t.name!r:{width}}"                  # noqa: F821


class Cls:
    def m(self):
        return self.__priv, __glob_priv, Cls      # noqa: F821


class Base:
    def m(self):
        return 1


class Sub(Base):
    def m(self):
        return super().m(), super(Sub, self).m(), super().__class__

    def n(self):
        def inner(x):
            return super().zz
        return inner

    @staticmethod
    def s():
        return super().q


def underscore(x):
    return _('text'), x                           # noqa: F821


def empty():
    pass


for label, f in [
        ('globals, builtins, attributes', loads),
        ('stores, deletes, an inlined comprehension', stores),
        ('imports, and super() outside a class', imports),
        ('decorators, defaults, bases, a genexp\'s first iterable', nested_scopes),
        ('constants and cell variables', constants_and_cells),
        ('a lambda', lam),
        ('match, except, with, assert, loops, an f-string', statements),
        ('private names are mangled', Cls.m),
        ('super() in a method', Sub.m),
        ('super() in a def nested in a method', Sub().n()),
        ('super() in a staticmethod', Sub.s),
        ('the name _', underscore),
        ('nothing', empty),
        ('a lambda answering a constant', lambda: True)]:
    r['co_names: ' + label] = names(f)
    r['getclosurevars: ' + label] = closure_names(f)


# --- what test_inspect's TestGetClosureVars checks --------------------------

def name_resolution(nonlocal_ref):
    def g(local_ref):
        print(local_ref, nonlocal_ref, _global_ref, unbound_ref)  # noqa: F821
    return g


def generator_closure(nonlocal_ref):
    def g(local_ref):
        print(local_ref, nonlocal_ref, _global_ref, unbound_ref)  # noqa: F821
        yield
    return g


class Holder:
    def f(self, nonlocal_ref):
        def g(local_ref):
            print(local_ref, nonlocal_ref, _global_ref, unbound_ref)  # noqa: F821
        return g


def same_name():
    class C:
        _global_ref = object()
    def f():
        print(C._global_ref, _global_ref)
    return f


r['name resolution'] = closure(name_resolution(1))
r['a generator'] = closure(generator_closure(1))
r['a def in a method'] = closure(Holder().f(1))
r['an attribute spelled like a global'] = closure(same_name())

ns = {}
exec("def f(): print(path)", ns)
ns.pop("__builtins__", None)
r['an exec\'d def with no __builtins__'] = closure(ns["f"])

r['code.replace keeps co_names'] = outcome(
    lambda: list(loads.__code__.replace(co_name='other').co_names))


EXPECTED = {
    'a def in a method': [['nonlocal_ref'], ['_global_ref'], ['print'], ['unbound_ref']],
    'a generator': [['nonlocal_ref'], ['_global_ref'], ['print'], ['unbound_ref']],
    'an attribute spelled like a global': [['C'], ['_global_ref'], ['print'], ['_global_ref']],
    "an exec'd def with no __builtins__": [[], [], ['print'], ['path']],
    'co_names: a lambda': ['imag', 'abs', 'G'],
    'co_names: a lambda answering a constant': [],
    'co_names: constants and cell variables': ['__name__'],
    "co_names: decorators, defaults, bases, a genexp's first iterable": ['staticmethod', 'min', 'Exception', 'type', 'rng'],
    'co_names: globals, builtins, attributes': ['print', 'G', 'unknown', 'attr', 'other', 'len'],
    'co_names: imports, and super() outside a class': ['os.path', 'collections.abc', 'abc', 'json', 'dumps', 'loads', 'super', 'method'],
    'co_names: match, except, with, assert, loops, an f-string': ['Point', 'ValueError', 'RuntimeError', 'open', 'read', 'msg', 'it', 'cond', 'sel', 'name', 'width'],
    'co_names: nothing': [],
    'co_names: private names are mangled': ['_Cls__priv', '_Cls__glob_priv', 'Cls'],
    'co_names: stores, deletes, an inlined comprehension': ['G', 'H', 'object', 'y', 'z', 'w', 'range', 'real', 'len'],
    'co_names: super() in a def nested in a method': ['super', 'zz'],
    'co_names: super() in a method': ['super', 'm', 'Sub', '__class__'],
    'co_names: super() in a staticmethod': ['super', 'q'],
    'co_names: the name _': ['_'],
    'code.replace keeps co_names': ['print', 'G', 'unknown', 'attr', 'other', 'len'],
    'getclosurevars: a lambda': [['G'], ['abs'], ['imag']],
    'getclosurevars: a lambda answering a constant': [[], [], []],
    'getclosurevars: constants and cell variables': [['__name__'], [], []],
    "getclosurevars: decorators, defaults, bases, a genexp's first iterable": [[], ['Exception', 'min', 'staticmethod', 'type'], ['rng']],
    'getclosurevars: globals, builtins, attributes': [['G'], ['len', 'print'], ['attr', 'other', 'unknown']],
    'getclosurevars: imports, and super() outside a class': [[], ['super'], ['method']],
    'getclosurevars: match, except, with, assert, loops, an f-string': [[], ['RuntimeError', 'ValueError', 'open'], ['Point', 'cond', 'it', 'msg', 'name', 'read', 'sel', 'width']],
    'getclosurevars: nothing': [[], [], []],
    'getclosurevars: private names are mangled': [['Cls'], [], ['_Cls__glob_priv', '_Cls__priv']],
    'getclosurevars: stores, deletes, an inlined comprehension': [['G'], ['len', 'object', 'range'], ['real', 'z']],
    'getclosurevars: super() in a def nested in a method': [[], ['super'], []],
    'getclosurevars: super() in a method': [['Sub'], ['super'], ['__class__']],
    'getclosurevars: super() in a staticmethod': [[], ['super'], ['q']],
    'getclosurevars: the name _': [[], [], ['_']],
    'name resolution': [['nonlocal_ref'], ['_global_ref'], ['print'], ['unbound_ref']],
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

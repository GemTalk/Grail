"""A class body that declares ``__firstlineno__`` global or nonlocal (#3162).

CPython's compiler stores ``__firstlineno__`` as an ordinary name at the top of
every class body, so a ``nonlocal`` or ``global`` declaration of it sends the
store to the enclosing function or the module, and the class gets no entry of
its own.  ``inspect.getsource`` of such a class raises OSError (test_inspect's
test_getsource_on_class_without_firstlineno).  Grail set the line on the class
directly and left the declared binding alone.

Lines are reported relative to an ordinary class defined just before, whose
``__firstlineno__`` is its own line, so editing this file does not move them.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import ast
import inspect
import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def nonlocal_store():
    __firstlineno__ = 1
    class Anchor: pass
    class C:
        nonlocal __firstlineno__
    return ['__firstlineno__' in C.__dict__, __firstlineno__ - Anchor.__firstlineno__]


def read_in_body():
    __firstlineno__ = 1
    class Anchor: pass
    class C:
        nonlocal __firstlineno__
        seen = __firstlineno__
    return [C.seen - Anchor.__firstlineno__, __firstlineno__ - Anchor.__firstlineno__]


def rebind_in_body():
    __firstlineno__ = 1
    class C:
        nonlocal __firstlineno__
        __firstlineno__ = 'mine'
    return ['__firstlineno__' in C.__dict__, __firstlineno__]


def decorated():
    __firstlineno__ = 1
    class Anchor: pass
    @(lambda c: c)
    class C:
        nonlocal __firstlineno__
    return __firstlineno__ - Anchor.__firstlineno__


def global_store():
    class Anchor: pass
    class C:
        global __firstlineno__
    return ['__firstlineno__' in C.__dict__, __firstlineno__ - Anchor.__firstlineno__]


def getsource_raises():
    __firstlineno__ = 1
    class C:
        nonlocal __firstlineno__
    try:
        inspect.getsource(C)
    except OSError:
        return 'OSError'
    return 'source found'


def inherited():
    __firstlineno__ = 1
    class B: pass
    class C(B):
        nonlocal __firstlineno__
    class D:
        nonlocal __firstlineno__
    return [C.__firstlineno__ == B.__firstlineno__, '__firstlineno__' in vars(C),
            outcome(lambda: D.__firstlineno__)]


def locals_in_body():
    __firstlineno__ = 1
    class C:
        nonlocal __firstlineno__
        names = list(locals())
    return C.names


def prepared():
    __firstlineno__ = 1
    seen = []
    class Meta(type):
        @classmethod
        def __prepare__(mcls, name, bases):
            return {}
        def __new__(mcls, name, bases, ns):
            seen.append(sorted(k for k in ns if k.startswith('__')))
            return super().__new__(mcls, name, bases, ns)
    class C(metaclass=Meta):
        nonlocal __firstlineno__
    return seen


def static_attributes_kept():
    __firstlineno__ = 1
    class C:
        nonlocal __firstlineno__
        def m(self):
            self.a = 1
    return C.__static_attributes__


def nested_in_a_method():
    __firstlineno__ = 1
    class Anchor: pass
    class Outer:
        def m(self):
            class D:
                nonlocal __firstlineno__
            return D
    D = Outer().m()
    return ['__firstlineno__' in D.__dict__, __firstlineno__ - Anchor.__firstlineno__]


def undeclared():
    class Anchor: pass
    class N: pass
    return ['__firstlineno__' in N.__dict__, N.__firstlineno__ - Anchor.__firstlineno__,
            '__static_attributes__' in N.__dict__]


def tree_unchanged():
    src = ('def f():\n'
           '    __firstlineno__ = 1\n'
           '    class C:\n'
           '        nonlocal __firstlineno__\n')
    cls = ast.parse(src).body[0].body[1]
    return [type(s).__name__ for s in cls.body]


r['nonlocal: the line goes to the enclosing variable'] = outcome(nonlocal_store)
r['the body reads the enclosing variable'] = outcome(read_in_body)
r['the body can rebind it'] = outcome(rebind_in_body)
r["a decorated class: its first decorator's line"] = outcome(decorated)
r['global: the line goes to the module'] = outcome(global_store)
r['inspect.getsource raises OSError'] = outcome(getsource_raises)
r['the attribute is then inherited, or missing'] = outcome(inherited)
r['locals() in the body'] = outcome(locals_in_body)
r['a __prepare__ namespace'] = outcome(prepared)
r["__static_attributes__ is still the class's own"] = outcome(static_attributes_kept)
r['a class nested in a method'] = outcome(nested_in_a_method)
r['an undeclared class keeps its own'] = outcome(undeclared)
r['ast.parse shows only the declaration'] = outcome(tree_unchanged)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    "__static_attributes__ is still the class's own": ('a',),
    'a __prepare__ namespace': [['__module__', '__qualname__', '__static_attributes__']],
    'a class nested in a method': [False, 3],
    "a decorated class: its first decorator's line": 1,
    'an undeclared class keeps its own': [True, 1, True],
    'ast.parse shows only the declaration': ['Nonlocal'],
    'global: the line goes to the module': [False, 1],
    'inspect.getsource raises OSError': 'OSError',
    'locals() in the body': ['__module__', '__qualname__'],
    'nonlocal: the line goes to the enclosing variable': [False, 1],
    'the attribute is then inherited, or missing': [True, False, 'AttributeError'],
    'the body can rebind it': [False, 'mine'],
    'the body reads the enclosing variable': [1, 1],
}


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

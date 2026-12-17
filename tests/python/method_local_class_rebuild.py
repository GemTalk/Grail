"""Fixture: method-local, nested and PEP 695 classes whose IR defs install
DIRECTLY (P4.6c).

Such a class's defs are built when the ENCLOSING def is built, and memoized for
the session (the memo): its class statement runs on every call of that def,
and each run installs the memoized builds on the new class.  In a later
session -- a committed module, warm-bound, called again -- there is no memo,
and the enclosing def is rebuilt from the module's source to make one
(``ii:rebuilt'' once, then ``ii:memo'').  MethodLocalClassRebuildTestCase
loads this file, forgets the memo and calls each maker again.

The shapes: a local class in an instance method, in a @classmethod and in a
top-level def; a class two defs deep and one in a method of a local class; a
PEP 695 class in a function; a class nested in a class body, in a function
and at module level; a class in a method of a local class whose metaclass is
the outer def's parameter; a PEP 695 class at module level and one nested in a
class body.  The values are CPython's (run this file).
"""

r = {}


def record(key, fn):
    try:
        r[key] = repr(fn())
    except Exception as exc:
        r[key] = '%s: %s' % (type(exc).__name__, exc)


class Host:
    def make(self, k):
        class InMethod:
            def get(self):
                return ('in_method', k)

            @classmethod
            def name(cls):
                return cls.__name__
        return InMethod

    @classmethod
    def cmake(cls, k):
        # Not cls: a local class reading the classmethod's cls is a codegen
        # gap on both arms (its own issue).
        class InClassMethod:
            def get(self):
                return ('in_classmethod', k)
        return InClassMethod


def in_def(k):
    class InDef:
        def get(self):
            return ('in_def', k)

        @property
        def twice(self):
            return k * 2

        @staticmethod
        def add(a, b):
            return a + b
    return InDef


def two_deep(k):
    def middle(j):
        class Deep:
            def get(self):
                class Deeper:
                    def get(self):
                        return ('deeper', k, j)
                return (Deeper().get(), type(Deeper()).__qualname__)
        return Deep
    return middle(k + 1)


def generic(k):
    class Box[T]:
        def get(self, x: T) -> T:
            return ('box', k, x)
    return Box


def nested_in_body(k):
    class Outer:
        class Inner:
            def get(self):
                return ('inner', k)
    return Outer


def factory(meta, k):
    # test_abc's shape: a class in a method of a local class, whose metaclass
    # is the outer def's parameter.
    class Case:
        def make(self):
            class C(metaclass=meta):
                def get(self):
                    return ('factory', k)
            return C
    return Case


def factory_case():
    return factory(type, 0)


class ModOuter:
    class ModInner:
        def get(self):
            return 'mod_inner'

    class ModGenericInner[T]:
        def get(self):
            return 'mod_generic_inner'


class ModGeneric[T]:
    def get(self):
        return 'mod_generic'


def run():
    record('in_method', lambda: (Host().make(1)().get(), Host().make(2).name()))
    record('in_classmethod', lambda: Host.cmake(3)().get())
    record('in_def', lambda: (in_def(4)().get(), in_def(5)().twice, in_def(6).add(1, 2)))
    record('two_deep', lambda: two_deep(7)().get())
    record('generic', lambda: (generic(8)().get(9), generic(8).__type_params__[0].__name__))
    record('nested_in_body', lambda: nested_in_body(10).Inner().get())
    record('factory', lambda: factory(type, 11)().make()().get())
    record('mod_nested', lambda: (ModOuter.ModInner().get(), ModOuter.ModGenericInner().get(),
                                  ModGeneric().get()))
    return r


run()

EXPECTED = {
    'in_method': "(('in_method', 1), 'InMethod')",
    'in_classmethod': "('in_classmethod', 3)",
    'in_def': "(('in_def', 4), 10, 3)",
    'two_deep': "(('deeper', 7, 8), 'two_deep.<locals>.middle.<locals>.Deep.get.<locals>.Deeper')",
    'generic': "(('box', 8, 9), 'T')",
    'factory': "('factory', 11)",
    'nested_in_body': "('inner', 10)",
    'mod_nested': "('mod_inner', 'mod_generic_inner', 'mod_generic')",
}


def disagreements():
    return [k for k in sorted(EXPECTED) if r.get(k) != EXPECTED[k]]


if __name__ == '__main__':
    for k in sorted(EXPECTED):
        actual = r[k]
        print('%-15s %s %s' % (k, 'OK ' if actual == EXPECTED[k] else 'DIFF', actual))

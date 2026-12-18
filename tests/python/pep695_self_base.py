"""Fixture: a PEP 695 class whose header reads its own name reads the EARLIER
binding (#2441).

CPython builds ``class C[T](C): body`` in an annotation scope that binds the
type parameters and NOT the class's name: the statement's result is stored in
the enclosing scope after the scope returns.  So a base, a keyword value or a
lazy bound that names the class reads whatever the enclosing scope holds --
the earlier class while the header runs, the new one afterwards.  Grail's
scope function used to bind the name itself, so the base read was an
UnboundLocalError.  Checked at module level, in an ``if'', in a function and
in a class body, where the scope reads the class namespace.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

r = {}


def deco(cls):
    cls.decorated = True
    return cls


class Same:
    def f(self):
        return 'S1'


@deco
class Same[T](Same):
    def f(self):
        return 'S2>' + super().f()

    def me(self):
        return Same


r['module'] = (Same().f(), Same.__mro__[1].__name__, Same.__type_params__[0].__name__,
               getattr(Same, 'decorated', False), Same().me() is Same)

if True:
    class InIf:
        tag = 'old'

    class InIf[T](InIf, metaclass=type(InIf)):
        pass

r['in_if'] = (InIf.tag, InIf.__mro__[1] is not InIf, type(InIf).__name__)


def local():
    class L:
        def f(self):
            return 'L1'

    class L[T](L):
        def f(self):
            return 'L2>' + super().f()

        def me(self):
            return L

    return L().f(), L().me() is L, L.__qualname__


r['function'] = local()


class Outer:
    class Inner:
        def f(self):
            return 'I1'

    class Inner[T](Inner):
        def g(self):
            return 'g'


r['class_body'] = (Outer.Inner().f(), Outer.Inner().g(), Outer.Inner.__qualname__,
                   Outer.Inner.__mro__[1].__qualname__)


class Later:
    pass


class Later[T: Later](Later):
    pass


r['lazy_bound_reads_new'] = Later.__type_params__[0].__bound__ is Later


try:
    class Missing[T](MissingName):  # noqa: F821
        pass
except NameError as e:
    r['unbound'] = str(e)


EXPECTED = {
    'module': ('S2>S1', 'Same', 'T', True, True),
    'in_if': ('old', True, 'type'),
    'function': ('L2>L1', True, 'local.<locals>.L'),
    'class_body': ('I1', 'g', 'Outer.Inner', 'Outer.Inner'),
    'lazy_bound_reads_new': True,
    'unbound': "name 'MissingName' is not defined",
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-22s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)

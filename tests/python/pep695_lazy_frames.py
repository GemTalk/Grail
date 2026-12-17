"""Fixture: a lazy PEP 695 value that raises does so from a frame named for
its parameter or alias, with nothing of the TypeVar's machinery (#2442).

CPython evaluates a bound, a constraint tuple, a default or an alias's value
in a function of its own named for the parameter (``T``) or alias, called
straight from the attribute read or from ``evaluate_bound`` and its siblings.
Grail's ``_typing`` reads the value through a ``__getattr__`` hook and an
``evaluate`` wrapper around the parser's lambda, and all three showed:
``['__getattr__', 'evaluate', '<lambda>', 'boom']`` (``<nested>`` on the IR
arm).  Checked for each kind of value, for a class in a function made more
than once, for ``evaluate_bound(1)``, and through ``sys._getframe``.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""
import sys
import traceback

r = {}


def boom():
    raise KeyError('lazy')


def names(read):
    # The frames below ``read``: names itself and the reading lambda go.
    try:
        read()
    except KeyError as e:
        return [fs.name for fs in traceback.extract_tb(e.__traceback__)][2:]
    return None


class B[T: boom()]:
    pass


class C[U: (int, boom())]:
    pass


class D[V = boom()]:
    pass


class E[*Ts = boom()]:
    pass


class F[**P = boom()]:
    pass


type G[W] = boom()

r['bound'] = names(lambda: B.__type_params__[0].__bound__)
r['constraints'] = names(lambda: C.__type_params__[0].__constraints__)
r['default'] = names(lambda: D.__type_params__[0].__default__)
r['typevartuple_default'] = names(lambda: E.__type_params__[0].__default__)
r['paramspec_default'] = names(lambda: F.__type_params__[0].__default__)
r['alias_value'] = names(lambda: G.__value__)
r['evaluate_bound'] = names(lambda: B.__type_params__[0].evaluate_bound(1))
r['raises_again'] = names(lambda: B.__type_params__[0].__bound__)


def make():
    class Local[X: boom()]:
        pass
    return Local


r['made_twice'] = [names(lambda: make().__type_params__[0].__bound__) for _ in range(2)]


def where():
    return [sys._getframe(i).f_code.co_name for i in range(3)]


def reader():
    return H.__type_params__[0].__bound__


class H[Y: where()]:
    pass


r['getframe'] = reader()
r['value_after_error'] = (B.__type_params__[0].evaluate_bound.__name__,
                          H.__type_params__[0].__bound__)


EXPECTED = {
    'bound': ['T', 'boom'],
    'constraints': ['U', 'boom'],
    'default': ['V', 'boom'],
    'typevartuple_default': ['Ts', 'boom'],
    'paramspec_default': ['P', 'boom'],
    'alias_value': ['G', 'boom'],
    'evaluate_bound': ['T', 'boom'],
    'raises_again': ['T', 'boom'],
    'made_twice': [['X', 'boom'], ['X', 'boom']],
    'getframe': ['where', 'Y', 'reader'],
    'value_after_error': ('T', ['where', 'Y', 'reader']),
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-22s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)

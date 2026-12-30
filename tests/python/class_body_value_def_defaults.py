"""A class-body def the body binds as a value evaluates its defaults once.

A def the body takes back with a later ``del`` (#2402), a def of a body that
can unbind names dynamically (``exec``, ``locals()``; #2840, #3035) and a def
of a name the body declares ``global`` or ``nonlocal`` are built where they
stand, as values, and their closure evaluates each default there.  The class
body also stored per-class defaults for every class-body def with defaults,
so each such default was evaluated a second time, into a store nothing read
(#3187).  A def that stays a method evaluates its defaults once, as before.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

CALLS = []


def note(tag, value=1):
    CALLS.append(tag)
    return value


def taken_back():
    del CALLS[:]

    class E:
        def m(self, k=note('E')):
            return k
        g = m
        del m
    return CALLS[:], E().g(), hasattr(E, 'm')


def taken_back_in_a_method_local_class():
    del CALLS[:]

    def outer():
        class L:
            def m(self, k=note('L')):
                return k
            g = m
            del m
        return L().g()
    return outer(), CALLS[:]


def keyword_only_default():
    del CALLS[:]

    class K:
        def m(self, *, k=note('K', 5)):
            return k
        g = m
        del m
    return CALLS[:], K().g(), K().g(k=6)


def a_body_that_runs_exec():
    del CALLS[:]

    class D:
        def __init__(self, k=note('D__init__', 2)):
            self.k = k

        def _sunder_(self, k=note('D_sunder_', 3)):
            return k

        def plain(self, k=note('Dplain', 4)):
            return k
        exec('pass')
    return sorted(CALLS), D().k, D()._sunder_(), D().plain()


def exec_deletes_the_def():
    del CALLS[:]

    class G:
        def m(self, k=note('G')):
            return k
        exec('del m')
    return CALLS[:], hasattr(G, 'm')


def a_global_declared_def():
    del CALLS[:]

    class H:
        global _module_level_fn

        def _module_level_fn(k=note('H', 7)):
            return k
    return CALLS[:], _module_level_fn(), hasattr(H, '_module_level_fn')


def a_nonlocal_declared_def():
    del CALLS[:]
    fn = None

    class N:
        nonlocal fn

        def fn(k=note('N', 8)):
            return k
    return CALLS[:], fn(), hasattr(N, 'fn')


def a_method_is_unchanged():
    del CALLS[:]

    class M:
        def m(self, k=note('M', [])):
            k.append(1)
            return len(k)
    return CALLS[:], M().m(), M().m(), M.m.__defaults__


def taken_back_then_called_in_the_body():
    del CALLS[:]

    class B:
        def helper(k=note('B', 9)):
            return k
        value = helper()
        del helper
    return CALLS[:], B.value, hasattr(B, 'helper')


RESULTS = {}
for _f in (taken_back, taken_back_in_a_method_local_class, keyword_only_default,
           a_body_that_runs_exec, exec_deletes_the_def, a_global_declared_def,
           a_nonlocal_declared_def, a_method_is_unchanged,
           taken_back_then_called_in_the_body):
    try:
        RESULTS[_f.__name__] = _f()
    except Exception as _e:
        RESULTS[_f.__name__] = 'raised %s: %s' % (type(_e).__name__, _e)


EXPECTED = {
    'taken_back': (['E'], 1, False),
    'taken_back_in_a_method_local_class': (1, ['L']),
    'keyword_only_default': (['K'], 5, 6),
    'a_body_that_runs_exec': (['D__init__', 'D_sunder_', 'Dplain'], 2, 3, 4),
    'exec_deletes_the_def': (['G'], False),
    'a_global_declared_def': (['H'], 7, False),
    'a_nonlocal_declared_def': (['N'], 8, False),
    'a_method_is_unchanged': (['M'], 1, 2, ([1, 1],)),
    'taken_back_then_called_in_the_body': (['B'], 9, False),
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

"""A class attribute whose name has the shape of Grail's internal ones --
``___``, ``____``, ``___y___``, ``___b__`` -- is in the class's ``__dict__``
and in ``dir()``.

Grail names its own helpers ``___name___``, and the class ``__dict__`` and
``dir()`` dropped every name of that shape, so a method or value a class body
defined under one was found by an attribute read and listed nowhere (#2855).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


def plain(names):
    """The names, without the dunders CPython and Grail keep differently."""
    return sorted(n for n in names
                  if not (len(n) > 4 and n[:2] == '__' and n[-2:] == '__'
                          and n[2] != '_' and n[-3] != '_'))


def make():
    class C:
        def ___(self): return 3
        def ____(self): return 4
        def ___y___(self): return 6
        def ___b__(self): return 5
        def _z(self): return 7
        def m(self, a=1): return a
        ___v___ = 8
        @classmethod
        def ___k___(cls): return 9
        @staticmethod
        def ___s___(): return 10
        @property
        def ___p___(self): return 11
    return C


def make_subclass():
    class D(make()):
        def own(self): return 12
    return D


RESULTS = {}

RESULTS['the class __dict__'] = observe(lambda: plain(make().__dict__))
RESULTS['dir of the class'] = observe(lambda: plain(dir(make())))
RESULTS['dir of an instance'] = observe(lambda: plain(dir(make()())))
RESULTS['what the __dict__ holds'] = observe(lambda: {
    k: type(v).__name__ for k, v in make().__dict__.items()
    if k in ('___', '___y___', '___v___', '___k___', '___s___', '___p___')})
RESULTS['attribute reads'] = observe(lambda: (
    make()().___(), make()().____(), make()().___y___(), make()().___b__(),
    make().___v___, make().___k___(), make().___s___(), make()().___p___))
RESULTS['a subclass __dict__'] = observe(lambda: plain(make_subclass().__dict__))
RESULTS['dir of a subclass'] = observe(lambda: plain(dir(make_subclass())))
RESULTS['vars of the class'] = observe(lambda: plain(vars(make())))


EXPECTED = {
    'the class __dict__': ['___', '____', '___b__', '___k___', '___p___', '___s___', '___v___', '___y___', '_z', 'm'],
    'dir of the class': ['___', '____', '___b__', '___k___', '___p___', '___s___', '___v___', '___y___', '_z', 'm'],
    'dir of an instance': ['___', '____', '___b__', '___k___', '___p___', '___s___', '___v___', '___y___', '_z', 'm'],
    'what the __dict__ holds': {'___': 'function', '___y___': 'function', '___v___': 'int', '___k___': 'classmethod', '___s___': 'staticmethod', '___p___': 'property'},
    'attribute reads': (3, 4, 6, 5, 8, 9, 10, 11),
    'a subclass __dict__': ['own'],
    'dir of a subclass': ['___', '____', '___b__', '___k___', '___p___', '___s___', '___v___', '___y___', '_z', 'm', 'own'],
    'vars of the class': ['___', '____', '___b__', '___k___', '___p___', '___s___', '___v___', '___y___', '_z', 'm'],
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

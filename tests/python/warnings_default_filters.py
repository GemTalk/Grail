"""warnings starts with CPython's five default filters, and a filter is a tuple.

CPython's C _warnings module installs five filters at start-up, so a library's
DeprecationWarning, PendingDeprecationWarning, ImportWarning or ResourceWarning
is hidden unless a program asks for it, and a DeprecationWarning blamed on
__main__ is shown.  Grail started with an empty list and showed them all
(#3409).

The first default names its module as the plain str '__main__', which CPython
compares exactly rather than as a pattern.  A filter is a tuple with None for
an absent pattern.  Grail's were Arrays holding nil, which printed as lists
with ``<UndefinedObject object>`` in them.

The default list is read before anything else is imported, so nothing the
fixture does can have changed it yet.  Every other check runs inside
catch_warnings(), which restores the list afterwards.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import warnings

_AT_START = [(f[0], f[1], f[2].__name__, f[3], f[4]) for f in warnings.filters]

import sys

EXPECTED = {
    'a DeprecationWarning blamed on __main__ is shown': 1,
    "a filter's repr is a tuple's": "('ignore', None, <class 'DeprecationWarning'>, None, 0)",
    'a hand-built str module filter matches only that module': ('error', 'default'),
    'a library DeprecationWarning is hidden': 0,
    'a library ImportWarning is hidden': 0,
    'a library PendingDeprecationWarning is hidden': 0,
    'a library ResourceWarning is hidden': 0,
    'a library UserWarning is still shown': 1,
    'filterwarnings(module=) still matches as a pattern': 'error',
    'resetwarnings() empties the list': 0,
    'simplefilter() installs a tuple holding None': ('tuple', ('error', None, 'UserWarning', None, 0)),
    'the default filters': [
        ('default', None, 'DeprecationWarning', '__main__', 0),
        ('ignore', None, 'DeprecationWarning', None, 0),
        ('ignore', None, 'PendingDeprecationWarning', None, 0),
        ('ignore', None, 'ImportWarning', None, 0),
        ('ignore', None, 'ResourceWarning', None, 0),
    ],
}


def _shown(category, module):
    with warnings.catch_warnings(record=True) as w:
        warnings.warn_explicit('m', category, 'lib.py', 1, module=module,
                               registry={})
    return len(w)


def _outcome(module):
    try:
        with warnings.catch_warnings(record=True) as w:
            warnings.warn_explicit('m', UserWarning, 'lib.py', 1, module=module,
                                   registry={})
    except UserWarning:
        return 'error'
    return 'default' if w else 'ignored'


def _hand_built():
    with warnings.catch_warnings():
        # Each warn_explicit passes a fresh registry, so no cached verdict
        # can hide the inserted filter.
        warnings.filters.insert(0, ('error', None, UserWarning, 'exactmod', 0))
        return (_outcome('exactmod'), _outcome('exactmod2'))


def _pattern_module():
    with warnings.catch_warnings():
        warnings.filterwarnings('error', module='mylib.*')
        return _outcome('mylib.sub')


def _simplefilter_tuple():
    with warnings.catch_warnings():
        warnings.simplefilter('error', UserWarning)
        f = warnings.filters[0]
        return (type(f).__name__, (f[0], f[1], f[2].__name__, f[3], f[4]))


def _reset():
    with warnings.catch_warnings():
        warnings.resetwarnings()
        return len(warnings.filters)


def _repr():
    return repr(warnings.filters[1]) if len(warnings.filters) > 1 else None


CHECKS = [
    ('the default filters', lambda: _AT_START),
    ('a library DeprecationWarning is hidden',
     lambda: _shown(DeprecationWarning, 'somelib')),
    ('a DeprecationWarning blamed on __main__ is shown',
     lambda: _shown(DeprecationWarning, '__main__')),
    ('a library PendingDeprecationWarning is hidden',
     lambda: _shown(PendingDeprecationWarning, 'somelib')),
    ('a library ImportWarning is hidden', lambda: _shown(ImportWarning, 'somelib')),
    ('a library ResourceWarning is hidden', lambda: _shown(ResourceWarning, 'somelib')),
    ('a library UserWarning is still shown', lambda: _shown(UserWarning, 'somelib')),
    ('a hand-built str module filter matches only that module', _hand_built),
    ('filterwarnings(module=) still matches as a pattern', _pattern_module),
    ('simplefilter() installs a tuple holding None', _simplefilter_tuple),
    ('resetwarnings() empties the list', _reset),
    ("a filter's repr is a tuple's", _repr),
]


def _results():
    out = {}
    for key, check in CHECKS:
        try:
            out[key] = check()
        except BaseException as exc:
            out[key] = 'raised %s: %s' % (type(exc).__name__, exc)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in sorted(_results().items()):
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

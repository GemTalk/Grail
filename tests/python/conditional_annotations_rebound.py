"""A rebound ``__conditional_annotations__`` raises TypeError, as in CPython 3.14.8.

A module records which of its annotations ran in a set, its global
``__conditional_annotations__``, and its ``__annotate__`` reads that set.
User code can rebind the name.  CPython 3.14.8 checks the record when it
adds to it (gh-154902): anything but an exact set is ``TypeError: 'int'
object is not a set``, raised after an annotated assignment has stored its
value.  The annotate function reads the record with ``in``, so a list
works there and an int is ``argument of type 'int' is not a container or
iterable``.

Grail sent the record ``includes:`` and ``add:``.  With the name rebound
to anything but a set, the program stopped with ``SmallInteger does not
understand #includes:``, which no except clause could catch.

Each check runs one module body with exec() and records the exception it
raised, what its ``__annotate__(1)`` answers (or raises), and whether ``x``
was bound.  The ``record step`` checks keep only the exception: what the
annotate function's ``in`` says about a str or None is the ``in``
operator's own message, not the record's.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import sys
import types


def run(code, ns=None):
    ns = {} if ns is None else ns
    try:
        exec(code, ns)
        out = 'ran'
    except Exception as e:
        out = '%s: %s' % (type(e).__name__, e)
    ann = ns.get('__annotate__')
    try:
        got = ann(1) if ann else None
    except Exception as e:
        got = '%s: %s' % (type(e).__name__, e)
    return [out, repr(got), 'x' in ns]


VALUES = ('0', '{}', '[]', 'object()', 'frozenset()', 'set()', '{1}')
# The record step alone: the annotate function's ``in'' on these is the
# ``in'' operator's own business, not the record's.
RECORD_ONLY = ("''", 'None', '1.5', 'b""', '()', 'range(3)')
LEFTS = ('__conditional_annotations__', 'globals()["__conditional_annotations__"]')

OTHER = [
    # a set subclass is not a set here: CPython checks for an exact set
    'class S(set): pass\n__conditional_annotations__ = S()\nx: int\n',
    # rebound after the annotation ran: the annotate function reads it with in
    'x: int\n__conditional_annotations__ = 0\n',
    'x: int\n__conditional_annotations__ = [0]\n',
    'x: int\n__conditional_annotations__ = []\n',
    'x: int\n__conditional_annotations__ = set()\n',
    'x: int\n__conditional_annotations__ = {0: 1}\n',
    # an annotated assignment stores its value before the record is checked
    '__conditional_annotations__ = 0\nx: int = 1\n',
    '__conditional_annotations__ = 0\nif 1:\n    x: int\n',
    '__conditional_annotations__ = 0\nfor i in [1]:\n    x: int\n',
    # a set works, and keeps what was in it
    '__conditional_annotations__ = set()\nx: int\ny: str\n',
    '__conditional_annotations__ = {5}\nx: int\n',
    # controls
    'x: int\ny: str = "s"\n',
    'if 0:\n    x: int\ny: str\n',
    '__conditional_annotations__ = 0\n',
    'def f():\n    __conditional_annotations__ = 0\n    x: int\n    return 1\nr = f()\n',
]


def _results():
    out = {}
    for left in LEFTS:
        for value in VALUES:
            out['%s = %s' % (left, value)] = run('%s = %s\nx: int\n' % (left, value))
    for value in RECORD_ONLY:
        out['record step: %s' % value] = run('__conditional_annotations__ = %s\nx: int\n' % value)[0]
    for code in OTHER:
        out[code] = run(code)
    out['a set subclass named by its module'] = run(
        'class S(set): pass\n__conditional_annotations__ = S()\nx: int\n',
        types.ModuleType('mm').__dict__)
    return out


EXPECTED = {
    '__conditional_annotations__ = 0': ["TypeError: 'int' object is not a set", '"TypeError: argument of type \'int\' is not a container or iterable"', False],
    '__conditional_annotations__ = {}': ["TypeError: 'dict' object is not a set", '{}', False],
    '__conditional_annotations__ = []': ["TypeError: 'list' object is not a set", '{}', False],
    '__conditional_annotations__ = object()': ["TypeError: 'object' object is not a set", '"TypeError: argument of type \'object\' is not a container or iterable"', False],
    '__conditional_annotations__ = frozenset()': ["TypeError: 'frozenset' object is not a set", '{}', False],
    '__conditional_annotations__ = set()': ['ran', "{'x': <class 'int'>}", False],
    '__conditional_annotations__ = {1}': ['ran', "{'x': <class 'int'>}", False],
    'globals()["__conditional_annotations__"] = 0': ["TypeError: 'int' object is not a set", '"TypeError: argument of type \'int\' is not a container or iterable"', False],
    'globals()["__conditional_annotations__"] = {}': ["TypeError: 'dict' object is not a set", '{}', False],
    'globals()["__conditional_annotations__"] = []': ["TypeError: 'list' object is not a set", '{}', False],
    'globals()["__conditional_annotations__"] = object()': ["TypeError: 'object' object is not a set", '"TypeError: argument of type \'object\' is not a container or iterable"', False],
    'globals()["__conditional_annotations__"] = frozenset()': ["TypeError: 'frozenset' object is not a set", '{}', False],
    'globals()["__conditional_annotations__"] = set()': ['ran', "{'x': <class 'int'>}", False],
    'globals()["__conditional_annotations__"] = {1}': ['ran', "{'x': <class 'int'>}", False],
    "record step: ''": "TypeError: 'str' object is not a set",
    'record step: None': "TypeError: 'NoneType' object is not a set",
    'record step: 1.5': "TypeError: 'float' object is not a set",
    'record step: b""': "TypeError: 'bytes' object is not a set",
    'record step: ()': "TypeError: 'tuple' object is not a set",
    'record step: range(3)': "TypeError: 'range' object is not a set",
    'class S(set): pass\n__conditional_annotations__ = S()\nx: int\n': ["TypeError: 'S' object is not a set", '{}', False],
    'x: int\n__conditional_annotations__ = 0\n': ['ran', '"TypeError: argument of type \'int\' is not a container or iterable"', False],
    'x: int\n__conditional_annotations__ = [0]\n': ['ran', "{'x': <class 'int'>}", False],
    'x: int\n__conditional_annotations__ = []\n': ['ran', '{}', False],
    'x: int\n__conditional_annotations__ = set()\n': ['ran', '{}', False],
    'x: int\n__conditional_annotations__ = {0: 1}\n': ['ran', "{'x': <class 'int'>}", False],
    '__conditional_annotations__ = 0\nx: int = 1\n': ["TypeError: 'int' object is not a set", '"TypeError: argument of type \'int\' is not a container or iterable"', True],
    '__conditional_annotations__ = 0\nif 1:\n    x: int\n': ["TypeError: 'int' object is not a set", '"TypeError: argument of type \'int\' is not a container or iterable"', False],
    '__conditional_annotations__ = 0\nfor i in [1]:\n    x: int\n': ["TypeError: 'int' object is not a set", '"TypeError: argument of type \'int\' is not a container or iterable"', False],
    '__conditional_annotations__ = set()\nx: int\ny: str\n': ['ran', "{'x': <class 'int'>, 'y': <class 'str'>}", False],
    '__conditional_annotations__ = {5}\nx: int\n': ['ran', "{'x': <class 'int'>}", False],
    'x: int\ny: str = "s"\n': ['ran', "{'x': <class 'int'>, 'y': <class 'str'>}", False],
    'if 0:\n    x: int\ny: str\n': ['ran', "{'y': <class 'str'>}", False],
    '__conditional_annotations__ = 0\n': ['ran', 'None', False],
    'def f():\n    __conditional_annotations__ = 0\n    x: int\n    return 1\nr = f()\n': ['ran', 'None', False],
    'a set subclass named by its module': ["TypeError: 'mm.S' object is not a set", '{}', False],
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

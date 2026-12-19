"""A ``from ... import`` statement and its names carry their columns.

ast.parse gave an ImportFrom node, and every alias in it, a lineno and an
end_lineno but no col_offset or end_col_offset.  The parser had located
them; the export placed a column by reading the module's source through
``node.module``, which an ImportFrom answers with the name it imports FROM,
and the error that raised was swallowed.  An alias asked its ImportFrom, so
it lost its columns the same way.  pyclbr tells a nested import from a
top-level one by ``node.col_offset != 0``, so readmodule_ex raised
AttributeError on any module with a ``from`` import inside a function.

Each check is a tree ``ast.parse`` answers (``ast.dump`` with its
positions), a source segment, or what a reader of the positions sees.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import ast
import sys
import traceback

SOURCES = [
    "from a import b",
    "from a.b import c as d, e",
    "from . import x",
    "from .. import x as y",
    "from .m import (a,\n    b as c,\n)",
    "from a import *",
    "import a; from b import c",
    "def f():\n    from a import b\n    return b",
    "class C:\n    from a import b as c",
    "if x:\n  from a import (b)",
    "from \u00e9t\u00e9 import \u00e0 as \u00e7",
]


def dumped(source):
    try:
        tree = ast.parse(source)
    except SyntaxError as e:
        return '%s: %s' % (type(e).__name__, e)
    return [ast.dump(n, include_attributes=True)
            for n in ast.walk(tree) if isinstance(n, ast.ImportFrom)]


def segments(source):
    tree = ast.parse(source)
    return [ast.get_source_segment(source, n) for n in ast.walk(tree)
            if isinstance(n, (ast.ImportFrom, ast.alias))]


def failing_import_frame():
    def f():
        from os import no_such_name_here  # noqa: F401
    try:
        f()
    except ImportError as e:
        frame = traceback.extract_tb(e.__traceback__)[-1]
        return (frame.name, frame.line, frame.lineno - f.__code__.co_firstlineno)


def _results():
    results = {}
    for i, src in enumerate(SOURCES):
        results['%02d %r' % (i, src)] = dumped(src)
    results['segments'] = segments('from a.b import (c as d,\n  e)\n')
    results['nested imports, by column'] = [
        n.col_offset for n in ast.walk(ast.parse(
            'from a import b\ndef f():\n    from c import d\n'))
        if isinstance(n, ast.ImportFrom)]
    results['a failing import in a traceback'] = failing_import_frame()
    return results


EXPECTED = {
    "00 'from a import b'": ["ImportFrom(module='a', names=[alias(name='b', lineno=1, col_offset=14, end_lineno=1, end_col_offset=15)], level=0, lineno=1, col_offset=0, end_lineno=1, end_col_offset=15)"],
    "01 'from a.b import c as d, e'": ["ImportFrom(module='a.b', names=[alias(name='c', asname='d', lineno=1, col_offset=16, end_lineno=1, end_col_offset=22), alias(name='e', lineno=1, col_offset=24, end_lineno=1, end_col_offset=25)], level=0, lineno=1, col_offset=0, end_lineno=1, end_col_offset=25)"],
    "02 'from . import x'": ["ImportFrom(names=[alias(name='x', lineno=1, col_offset=14, end_lineno=1, end_col_offset=15)], level=1, lineno=1, col_offset=0, end_lineno=1, end_col_offset=15)"],
    "03 'from .. import x as y'": ["ImportFrom(names=[alias(name='x', asname='y', lineno=1, col_offset=15, end_lineno=1, end_col_offset=21)], level=2, lineno=1, col_offset=0, end_lineno=1, end_col_offset=21)"],
    "04 'from .m import (a,\\n    b as c,\\n)'": ["ImportFrom(module='m', names=[alias(name='a', lineno=1, col_offset=16, end_lineno=1, end_col_offset=17), alias(name='b', asname='c', lineno=2, col_offset=4, end_lineno=2, end_col_offset=10)], level=1, lineno=1, col_offset=0, end_lineno=3, end_col_offset=1)"],
    "05 'from a import *'": ["ImportFrom(module='a', names=[alias(name='*', lineno=1, col_offset=14, end_lineno=1, end_col_offset=15)], level=0, lineno=1, col_offset=0, end_lineno=1, end_col_offset=15)"],
    "06 'import a; from b import c'": ["ImportFrom(module='b', names=[alias(name='c', lineno=1, col_offset=24, end_lineno=1, end_col_offset=25)], level=0, lineno=1, col_offset=10, end_lineno=1, end_col_offset=25)"],
    "07 'def f():\\n    from a import b\\n    return b'": ["ImportFrom(module='a', names=[alias(name='b', lineno=2, col_offset=18, end_lineno=2, end_col_offset=19)], level=0, lineno=2, col_offset=4, end_lineno=2, end_col_offset=19)"],
    "08 'class C:\\n    from a import b as c'": ["ImportFrom(module='a', names=[alias(name='b', asname='c', lineno=2, col_offset=18, end_lineno=2, end_col_offset=24)], level=0, lineno=2, col_offset=4, end_lineno=2, end_col_offset=24)"],
    "09 'if x:\\n  from a import (b)'": ["ImportFrom(module='a', names=[alias(name='b', lineno=2, col_offset=17, end_lineno=2, end_col_offset=18)], level=0, lineno=2, col_offset=2, end_lineno=2, end_col_offset=19)"],
    "10 'from été import à as ç'": ["ImportFrom(module='été', names=[alias(name='à', asname='ç', lineno=1, col_offset=18, end_lineno=1, end_col_offset=26)], level=0, lineno=1, col_offset=0, end_lineno=1, end_col_offset=26)"],
    'segments': ['from a.b import (c as d,\n  e)', 'c as d', 'e'],
    'nested imports, by column': [0, 4],
    'a failing import in a traceback': ('f', 'from os import no_such_name_here  # noqa: F401', 1),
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

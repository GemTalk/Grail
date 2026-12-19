"""ast.parse(..., feature_version=(3, N)) refuses syntax newer than 3.N.

CPython's grammar checks the version for each construct that a later Python
added (CHECK_VERSION in Grammar/python.gram, and the number token in
Parser/pegen.c), raising ``<feature> only supported in Python 3.N and
greater``.  It does so only for a parse that builds a tree: compile() honours
``_feature_version`` only with PyCF_ONLY_AST.  Grail accepted
``feature_version`` and ignored it, so every construct parsed at every
version (test_type_comments: test_asynccomp, test_matmul,
test_underscorednumber, ...).

When a construct holds another one that is also too new, the inner one is
reported: CPython checks each construct as it finishes it.

Each check reads the outcome at every feature_version from 4 to 15, as
ranges: ``4-7: SyntaxError: ... | 8-15: ok``.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import ast
import importlib
import os
import shutil
import sys
import tempfile

SOURCES = [
    # one construct each
    'x: int',
    'x: int = 1',
    '(x): int',
    'a.b: int',
    'a @ b',
    'a @= b',
    'a = b @ c @ d',
    'def f(a, /): pass',
    'lambda a, /: a',
    'async def f(): pass',
    'async def f():\n    async for x in y: pass\n',
    'async def f():\n    async with a: pass\n',
    'async def f():\n    await x\n',
    'async def f():\n    return [x async for x in y]\n',
    'try:\n    pass\nexcept* E:\n    pass\n',
    'try:\n    pass\nexcept A, B:\n    pass\n',
    'match x:\n    case 1: pass\n',
    'type X = int',
    'def f[T](): pass',
    'class C[T]: pass',
    'def f[T=int](): pass',
    '(y := 1)',
    '[z for x in y if (z := x)]',
    "t'x'",
    '1_000',
    '0x_ff',
    '1e1_0',
    '1_0j',
    "f'{1_0}'",
    # an inner construct is reported before the one holding it
    'async def f():\n    async for x in y:\n        await z\n',
    'try:\n    pass\nexcept* A, B:\n    pass\n',
    'type X[T] = int',
    'class C[T=int]: pass',
    'async def f(a, /): pass',
    'x: int = (y := 1)',
    'def f(a, /, b=(c := 1)): pass',
    # an error at every version, worded by the version
    'match x\n    pass\n',
    # nothing to refuse
    'x = 1',
    "f'{x}'",
    'with (a as b, c as d): pass',
    '@dec\ndef f(): pass',
    'try:\n    pass\nexcept (A, B):\n    pass\n',
    'def f(*, a): pass',
    'match = 1',
    'type = 1',
]

VERSIONS = range(4, 16)


def outcome(source, version, mode='exec'):
    try:
        ast.parse(source, mode=mode, feature_version=version)
        return 'ok'
    except SyntaxError as e:
        return '%s: %s' % (type(e).__name__, e.msg)


def ranges(source):
    runs = []
    for v in VERSIONS:
        o = outcome(source, (3, v))
        if runs and runs[-1][2] == o:
            runs[-1][1] = v
        else:
            runs.append([v, v, o])
    return ' | '.join('%d-%d: %s' % tuple(r) if r[0] != r[1] else '%d: %s' % (r[0], r[2])
                      for r in runs)


def call(fn):
    try:
        fn()
        return 'ok'
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class _ImportOnExit:
    """Import a module from __exit__, which runs before a failed parse has
    unwound: unittest's assertRaises imports ``re`` there."""

    def __init__(self, name):
        self.name = name
        self.result = 'no exception reached __exit__'

    def __enter__(self):
        return self

    def __exit__(self, typ, exc, tb):
        if typ is None:
            return False
        try:
            self.result = importlib.import_module(self.name).result
        except BaseException as e:
            self.result = '%s: %s' % (type(e).__name__, e)
        return True


def imported_on_exit(source, version):
    directory = tempfile.mkdtemp()
    name = '_ast_feature_version_%d' % os.getpid()
    with open(os.path.join(directory, name + '.py'), 'w') as f:
        f.write(source)
    sys.path.insert(0, directory)
    try:
        with _ImportOnExit(name) as cm:
            ast.parse('a @ b', feature_version=version)
        return cm.result
    finally:
        sys.path.remove(directory)
        sys.modules.pop(name, None)
        shutil.rmtree(directory, ignore_errors=True)


def _results():
    results = {}
    for i, src in enumerate(SOURCES):
        results['%02d %r' % (i, src)] = ranges(src)
    # The forms of feature_version.
    results['int form'] = outcome('a @ b', 4)
    results['int form, new enough'] = outcome('a @ b', 5)
    results['None'] = outcome("t'x'", None)
    results['-1'] = outcome("t'x'", -1)
    results['negative'] = outcome("t'x'", -5)
    results['0'] = outcome('x: int', 0)
    results['past the current version'] = outcome("t'x'", (3, 100))
    results['major 2'] = call(lambda: ast.parse('x', feature_version=(2, 7)))
    results['major 4'] = call(lambda: ast.parse('x', feature_version=(4, 0)))
    results['one-tuple'] = call(lambda: ast.parse('x', feature_version=(3,)))
    results['eval mode'] = outcome('a @ b', (3, 4), mode='eval')
    results['single mode'] = outcome('a @ b', (3, 4), mode='single')
    # Only a parse that builds a tree is checked.
    results['compile, no PyCF_ONLY_AST'] = call(
        lambda: compile('a @ b', '<s>', 'eval', 0, _feature_version=4))
    results['compile, PyCF_ONLY_AST'] = call(
        lambda: compile('a @ b', '<s>', 'eval', ast.PyCF_ONLY_AST, _feature_version=4))
    results['compile, a str version'] = call(
        lambda: compile('x', '<s>', 'exec', ast.PyCF_ONLY_AST, _feature_version='4'))
    # The version does not stay behind after the parse.
    ast.parse('x', feature_version=(3, 4))
    results['after a low parse'] = outcome('a @ b', None)
    try:
        ast.parse('a @ b', feature_version=(3, 4))
    except SyntaxError:
        pass
    results['after a refused parse'] = call(lambda: compile('a @ b', '<s>', 'eval'))
    # Nor while its error is being handled: a module imported then parses as
    # an import does, at the current version.
    results['imported in __exit__ of a refused parse'] = imported_on_exit(
        'def f(x):\n    if (y := x) > 0:\n        return y\nresult = f(3)\n', (3, 4))
    return results


EXPECTED = {
    "00 'x: int'": '4-5: SyntaxError: Variable annotation syntax is only supported in Python 3.6 and greater | 6-15: ok',
    "01 'x: int = 1'": '4-5: SyntaxError: Variable annotation syntax is only supported in Python 3.6 and greater | 6-15: ok',
    "02 '(x): int'": '4-5: SyntaxError: Variable annotations syntax is only supported in Python 3.6 and greater | 6-15: ok',
    "03 'a.b: int'": '4-5: SyntaxError: Variable annotations syntax is only supported in Python 3.6 and greater | 6-15: ok',
    "04 'a @ b'": "4: SyntaxError: The '@' operator is only supported in Python 3.5 and greater | 5-15: ok",
    "05 'a @= b'": "4: SyntaxError: The '@' operator is only supported in Python 3.5 and greater | 5-15: ok",
    "06 'a = b @ c @ d'": "4: SyntaxError: The '@' operator is only supported in Python 3.5 and greater | 5-15: ok",
    "07 'def f(a, /): pass'": '4-7: SyntaxError: Positional-only parameters are only supported in Python 3.8 and greater | 8-15: ok',
    "08 'lambda a, /: a'": '4-7: SyntaxError: Positional-only parameters are only supported in Python 3.8 and greater | 8-15: ok',
    "09 'async def f(): pass'": '4: SyntaxError: Async functions are only supported in Python 3.5 and greater | 5-15: ok',
    "10 'async def f():\\n    async for x in y: pass\\n'": '4: SyntaxError: Async for loops are only supported in Python 3.5 and greater | 5-15: ok',
    "11 'async def f():\\n    async with a: pass\\n'": '4: SyntaxError: Async with statements are only supported in Python 3.5 and greater | 5-15: ok',
    "12 'async def f():\\n    await x\\n'": '4: SyntaxError: Await expressions are only supported in Python 3.5 and greater | 5-15: ok',
    "13 'async def f():\\n    return [x async for x in y]\\n'": '4-5: SyntaxError: Async comprehensions are only supported in Python 3.6 and greater | 6-15: ok',
    "14 'try:\\n    pass\\nexcept* E:\\n    pass\\n'": '4-10: SyntaxError: Exception groups are only supported in Python 3.11 and greater | 11-15: ok',
    "15 'try:\\n    pass\\nexcept A, B:\\n    pass\\n'": '4-13: SyntaxError: except expressions without parentheses are only supported in Python 3.14 and greater | 14-15: ok',
    "16 'match x:\\n    case 1: pass\\n'": '4-9: SyntaxError: Pattern matching is only supported in Python 3.10 and greater | 10-15: ok',
    "17 'type X = int'": '4-11: SyntaxError: Type statement is only supported in Python 3.12 and greater | 12-15: ok',
    "18 'def f[T](): pass'": '4-11: SyntaxError: Type parameter lists are only supported in Python 3.12 and greater | 12-15: ok',
    "19 'class C[T]: pass'": '4-11: SyntaxError: Type parameter lists are only supported in Python 3.12 and greater | 12-15: ok',
    "20 'def f[T=int](): pass'": '4-12: SyntaxError: Type parameter defaults are only supported in Python 3.13 and greater | 13-15: ok',
    "21 '(y := 1)'": '4-7: SyntaxError: Assignment expressions are only supported in Python 3.8 and greater | 8-15: ok',
    "22 '[z for x in y if (z := x)]'": '4-7: SyntaxError: Assignment expressions are only supported in Python 3.8 and greater | 8-15: ok',
    '23 "t\'x\'"': '4-13: SyntaxError: t-strings are only supported in Python 3.14 and greater | 14-15: ok',
    "24 '1_000'": '4-5: SyntaxError: Underscores in numeric literals are only supported in Python 3.6 and greater | 6-15: ok',
    "25 '0x_ff'": '4-5: SyntaxError: Underscores in numeric literals are only supported in Python 3.6 and greater | 6-15: ok',
    "26 '1e1_0'": '4-5: SyntaxError: Underscores in numeric literals are only supported in Python 3.6 and greater | 6-15: ok',
    "27 '1_0j'": '4-5: SyntaxError: Underscores in numeric literals are only supported in Python 3.6 and greater | 6-15: ok',
    '28 "f\'{1_0}\'"': '4-5: SyntaxError: Underscores in numeric literals are only supported in Python 3.6 and greater | 6-15: ok',
    "29 'async def f():\\n    async for x in y:\\n        await z\\n'": '4: SyntaxError: Await expressions are only supported in Python 3.5 and greater | 5-15: ok',
    "30 'try:\\n    pass\\nexcept* A, B:\\n    pass\\n'": '4-13: SyntaxError: except expressions without parentheses are only supported in Python 3.14 and greater | 14-15: ok',
    "31 'type X[T] = int'": '4-11: SyntaxError: Type parameter lists are only supported in Python 3.12 and greater | 12-15: ok',
    "32 'class C[T=int]: pass'": '4-12: SyntaxError: Type parameter defaults are only supported in Python 3.13 and greater | 13-15: ok',
    "33 'async def f(a, /): pass'": '4-7: SyntaxError: Positional-only parameters are only supported in Python 3.8 and greater | 8-15: ok',
    "34 'x: int = (y := 1)'": '4-7: SyntaxError: Assignment expressions are only supported in Python 3.8 and greater | 8-15: ok',
    "35 'def f(a, /, b=(c := 1)): pass'": '4-7: SyntaxError: Assignment expressions are only supported in Python 3.8 and greater | 8-15: ok',
    "36 'match x\\n    pass\\n'": "4-15: SyntaxError: expected ':'",
    "37 'x = 1'": '4-15: ok',
    '38 "f\'{x}\'"': '4-15: ok',
    "39 'with (a as b, c as d): pass'": '4-15: ok',
    "40 '@dec\\ndef f(): pass'": '4-15: ok',
    "41 'try:\\n    pass\\nexcept (A, B):\\n    pass\\n'": '4-15: ok',
    "42 'def f(*, a): pass'": '4-15: ok',
    "43 'match = 1'": '4-15: ok',
    "44 'type = 1'": '4-15: ok',
    'int form': "SyntaxError: The '@' operator is only supported in Python 3.5 and greater",
    'int form, new enough': 'ok',
    'None': 'ok',
    '-1': 'ok',
    'negative': 'ok',
    '0': 'SyntaxError: Variable annotation syntax is only supported in Python 3.6 and greater',
    'past the current version': 'ok',
    'major 2': 'ValueError: Unsupported major version: 2',
    'major 4': 'ValueError: Unsupported major version: 4',
    'one-tuple': 'ValueError: not enough values to unpack (expected 2, got 1)',
    'eval mode': "SyntaxError: The '@' operator is only supported in Python 3.5 and greater",
    'single mode': "SyntaxError: The '@' operator is only supported in Python 3.5 and greater",
    'compile, no PyCF_ONLY_AST': 'ok',
    'compile, PyCF_ONLY_AST': "SyntaxError: The '@' operator is only supported in Python 3.5 and greater (<s>, line 1)",
    'compile, a str version': "TypeError: 'str' object cannot be interpreted as an integer",
    'after a low parse': 'ok',
    'after a refused parse': 'ok',
    'imported in __exit__ of a refused parse': 3,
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

"""ast.parse warns as CPython's parser does: once, and only the parser.

compile(..., PyCF_ONLY_AST), which is what ast.parse calls, stops after the
parse.  So it gives the tokenizer's and the parser's warnings (an invalid
escape, ``1if x else y``) once each, and none of the code generator's
(``x is 1``, ``assert (x, 'msg')``, a literal called where a comma was
meant), which only a compile that makes code gives.  Grail parsed the source
twice for a tree, so each parser warning came twice, and gave the code
generator's warnings as well.

Each check lists the warnings one call gives, as (category, message, line),
or the exception it raises when warnings are errors.

What a parse sets up for itself also ends with it when it fails.  A
with-statement's __exit__ runs before the failed parse has unwound, and
unittest's assertRaises imports ``re`` there: a module compiled then was
parsed as a tree, and with the caller's type comments.  The last checks
import a module from such an __exit__.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import ast
import importlib
import os
import shutil
import sys
import tempfile
import warnings

SOURCES = [
    # the tokenizer's and the parser's: once each
    "'\\d'",
    "'\\400'",
    "x = '\\d' + '\\q'",
    "1if x else y",
    "0x1for x in y",
    "'\\d'\nx = 1\n'\\e'\n",
    "f'\\d{x}'",
    # the code generator's: none from a parse
    "x is 1",
    "x is not 'a'",
    "assert (x, 'msg')",
    "'str'()",
    "[1, 2] [0, 1]",
    "(1, 2)(3)",
    "def f():\n    try:\n        pass\n    finally:\n        return 1\n",
    # nothing to warn about
    "x = 1",
]


def warned(fn):
    with warnings.catch_warnings(record=True) as w:
        warnings.simplefilter('always')
        fn()
    return [(c.category.__name__, str(c.message), c.lineno) for c in w]


def as_error(fn):
    with warnings.catch_warnings():
        warnings.simplefilter('error')
        try:
            fn()
            return 'ok'
        except Exception as e:
            return '%s: %s' % (type(e).__name__, getattr(e, 'msg', e))


# Modules imported from an __exit__, each sensitive to one piece of a parse's
# state: a bare ``*'' with a type comment is refused only when type comments
# were asked for, and an f-string parsed as a tree is not one Grail's code
# generator can compile.
IMPORTED = {
    'bare * with a type comment':
        "def f(*,  # type: int\n         a):\n    return a\nresult = f(a=1)\n",
    'an f-string in a function':
        "def h(x):\n    for i in range(x):\n        if i > 5:\n"
        "            raise ValueError(f'bad {i}')\n    return x\nresult = h(3)\n",
}


class _ImportOnExit:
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
            self.result = '%s: %s' % (type(e).__name__, getattr(e, 'msg', e))
        return True


def imported_on_exit(index, source, **parse_kw):
    directory = tempfile.mkdtemp()
    name = '_ast_parse_state_%d_%d' % (os.getpid(), index)
    with open(os.path.join(directory, name + '.py'), 'w') as f:
        f.write(source)
    sys.path.insert(0, directory)
    try:
        with _ImportOnExit(name) as cm:
            ast.parse('x = = 1', **parse_kw)
        return cm.result
    finally:
        sys.path.remove(directory)
        sys.modules.pop(name, None)
        shutil.rmtree(directory, ignore_errors=True)


def _results():
    results = {}
    for i, src in enumerate(SOURCES):
        key = '%02d %r' % (i, src)
        results[key + ' ast.parse'] = warned(lambda: ast.parse(src))
        results[key + ' compile, PyCF_ONLY_AST'] = warned(
            lambda: compile(src, '<s>', 'exec', ast.PyCF_ONLY_AST))
        results[key + ' compile'] = warned(lambda: compile(src, '<s>', 'exec'))
        results[key + ' ast.parse, warnings as errors'] = as_error(lambda: ast.parse(src))
    # eval mode parses once too, and still takes one expression only
    results['eval mode'] = warned(lambda: ast.parse("'\\d'", mode='eval'))
    results['eval mode, a statement'] = as_error(lambda: ast.parse('x = 1', mode='eval'))
    # the tree is still the parse's
    with warnings.catch_warnings():
        warnings.simplefilter('ignore')
        results['tree'] = ast.dump(ast.parse("x = '\\d' if y is 1 else z"))
        results['eval tree'] = ast.dump(ast.parse('a + b', mode='eval'))
        results['round trip'] = eval(compile(ast.parse('1 + 2', mode='eval'), '<s>', 'eval'))
    # a failed parse leaves nothing behind for a handler's import
    for i, (what, source) in enumerate(IMPORTED.items()):
        results['imported in __exit__: ' + what] = imported_on_exit(
            i, source, type_comments=True)
    return results


EXPECTED = {
    '00 "\'\\\\d\'" ast.parse': [('SyntaxWarning', '"\\d" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\d"? A raw string is also an option.', 1)],
    '00 "\'\\\\d\'" compile, PyCF_ONLY_AST': [('SyntaxWarning', '"\\d" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\d"? A raw string is also an option.', 1)],
    '00 "\'\\\\d\'" compile': [('SyntaxWarning', '"\\d" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\d"? A raw string is also an option.', 1)],
    '00 "\'\\\\d\'" ast.parse, warnings as errors': 'SyntaxError: "\\d" is an invalid escape sequence. Did you mean "\\\\d"? A raw string is also an option.',
    '01 "\'\\\\400\'" ast.parse': [('SyntaxWarning', '"\\400" is an invalid octal escape sequence. Such sequences will not work in the future. Did you mean "\\\\400"? A raw string is also an option.', 1)],
    '01 "\'\\\\400\'" compile, PyCF_ONLY_AST': [('SyntaxWarning', '"\\400" is an invalid octal escape sequence. Such sequences will not work in the future. Did you mean "\\\\400"? A raw string is also an option.', 1)],
    '01 "\'\\\\400\'" compile': [('SyntaxWarning', '"\\400" is an invalid octal escape sequence. Such sequences will not work in the future. Did you mean "\\\\400"? A raw string is also an option.', 1)],
    '01 "\'\\\\400\'" ast.parse, warnings as errors': 'SyntaxError: "\\400" is an invalid octal escape sequence. Did you mean "\\\\400"? A raw string is also an option.',
    '02 "x = \'\\\\d\' + \'\\\\q\'" ast.parse': [('SyntaxWarning', '"\\d" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\d"? A raw string is also an option.', 1), ('SyntaxWarning', '"\\q" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\q"? A raw string is also an option.', 1)],
    '02 "x = \'\\\\d\' + \'\\\\q\'" compile, PyCF_ONLY_AST': [('SyntaxWarning', '"\\d" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\d"? A raw string is also an option.', 1), ('SyntaxWarning', '"\\q" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\q"? A raw string is also an option.', 1)],
    '02 "x = \'\\\\d\' + \'\\\\q\'" compile': [('SyntaxWarning', '"\\d" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\d"? A raw string is also an option.', 1), ('SyntaxWarning', '"\\q" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\q"? A raw string is also an option.', 1)],
    '02 "x = \'\\\\d\' + \'\\\\q\'" ast.parse, warnings as errors': 'SyntaxError: "\\d" is an invalid escape sequence. Did you mean "\\\\d"? A raw string is also an option.',
    "03 '1if x else y' ast.parse": [('SyntaxWarning', 'invalid decimal literal', 1)],
    "03 '1if x else y' compile, PyCF_ONLY_AST": [('SyntaxWarning', 'invalid decimal literal', 1)],
    "03 '1if x else y' compile": [('SyntaxWarning', 'invalid decimal literal', 1)],
    "03 '1if x else y' ast.parse, warnings as errors": 'SyntaxError: invalid decimal literal',
    "04 '0x1for x in y' ast.parse": [('SyntaxWarning', 'invalid hexadecimal literal', 1)],
    "04 '0x1for x in y' compile, PyCF_ONLY_AST": [('SyntaxWarning', 'invalid hexadecimal literal', 1)],
    "04 '0x1for x in y' compile": [('SyntaxWarning', 'invalid hexadecimal literal', 1)],
    "04 '0x1for x in y' ast.parse, warnings as errors": 'SyntaxError: invalid hexadecimal literal',
    '05 "\'\\\\d\'\\nx = 1\\n\'\\\\e\'\\n" ast.parse': [('SyntaxWarning', '"\\d" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\d"? A raw string is also an option.', 1), ('SyntaxWarning', '"\\e" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\e"? A raw string is also an option.', 3)],
    '05 "\'\\\\d\'\\nx = 1\\n\'\\\\e\'\\n" compile, PyCF_ONLY_AST': [('SyntaxWarning', '"\\d" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\d"? A raw string is also an option.', 1), ('SyntaxWarning', '"\\e" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\e"? A raw string is also an option.', 3)],
    '05 "\'\\\\d\'\\nx = 1\\n\'\\\\e\'\\n" compile': [('SyntaxWarning', '"\\d" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\d"? A raw string is also an option.', 1), ('SyntaxWarning', '"\\e" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\e"? A raw string is also an option.', 3)],
    '05 "\'\\\\d\'\\nx = 1\\n\'\\\\e\'\\n" ast.parse, warnings as errors': 'SyntaxError: "\\d" is an invalid escape sequence. Did you mean "\\\\d"? A raw string is also an option.',
    '06 "f\'\\\\d{x}\'" ast.parse': [('SyntaxWarning', '"\\d" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\d"? A raw string is also an option.', 1)],
    '06 "f\'\\\\d{x}\'" compile, PyCF_ONLY_AST': [('SyntaxWarning', '"\\d" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\d"? A raw string is also an option.', 1)],
    '06 "f\'\\\\d{x}\'" compile': [('SyntaxWarning', '"\\d" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\d"? A raw string is also an option.', 1)],
    '06 "f\'\\\\d{x}\'" ast.parse, warnings as errors': 'SyntaxError: "\\d" is an invalid escape sequence. Did you mean "\\\\d"? A raw string is also an option.',
    "07 'x is 1' ast.parse": [],
    "07 'x is 1' compile, PyCF_ONLY_AST": [],
    "07 'x is 1' compile": [('SyntaxWarning', '"is" with \'int\' literal. Did you mean "=="?', 1)],
    "07 'x is 1' ast.parse, warnings as errors": 'ok',
    '08 "x is not \'a\'" ast.parse': [],
    '08 "x is not \'a\'" compile, PyCF_ONLY_AST': [],
    '08 "x is not \'a\'" compile': [('SyntaxWarning', '"is not" with \'str\' literal. Did you mean "!="?', 1)],
    '08 "x is not \'a\'" ast.parse, warnings as errors': 'ok',
    '09 "assert (x, \'msg\')" ast.parse': [],
    '09 "assert (x, \'msg\')" compile, PyCF_ONLY_AST': [],
    '09 "assert (x, \'msg\')" compile': [('SyntaxWarning', 'assertion is always true, perhaps remove parentheses?', 1)],
    '09 "assert (x, \'msg\')" ast.parse, warnings as errors': 'ok',
    '10 "\'str\'()" ast.parse': [],
    '10 "\'str\'()" compile, PyCF_ONLY_AST': [],
    '10 "\'str\'()" compile': [('SyntaxWarning', "'str' object is not callable; perhaps you missed a comma?", 1)],
    '10 "\'str\'()" ast.parse, warnings as errors': 'ok',
    "11 '[1, 2] [0, 1]' ast.parse": [],
    "11 '[1, 2] [0, 1]' compile, PyCF_ONLY_AST": [],
    "11 '[1, 2] [0, 1]' compile": [('SyntaxWarning', 'list indices must be integers or slices, not tuple; perhaps you missed a comma?', 1)],
    "11 '[1, 2] [0, 1]' ast.parse, warnings as errors": 'ok',
    "12 '(1, 2)(3)' ast.parse": [],
    "12 '(1, 2)(3)' compile, PyCF_ONLY_AST": [],
    "12 '(1, 2)(3)' compile": [('SyntaxWarning', "'tuple' object is not callable; perhaps you missed a comma?", 1)],
    "12 '(1, 2)(3)' ast.parse, warnings as errors": 'ok',
    "13 'def f():\\n    try:\\n        pass\\n    finally:\\n        return 1\\n' ast.parse": [],
    "13 'def f():\\n    try:\\n        pass\\n    finally:\\n        return 1\\n' compile, PyCF_ONLY_AST": [],
    "13 'def f():\\n    try:\\n        pass\\n    finally:\\n        return 1\\n' compile": [('SyntaxWarning', "'return' in a 'finally' block", 5)],
    "13 'def f():\\n    try:\\n        pass\\n    finally:\\n        return 1\\n' ast.parse, warnings as errors": 'ok',
    "14 'x = 1' ast.parse": [],
    "14 'x = 1' compile, PyCF_ONLY_AST": [],
    "14 'x = 1' compile": [],
    "14 'x = 1' ast.parse, warnings as errors": 'ok',
    'eval mode': [('SyntaxWarning', '"\\d" is an invalid escape sequence. Such sequences will not work in the future. Did you mean "\\\\d"? A raw string is also an option.', 1)],
    'eval mode, a statement': 'SyntaxError: invalid syntax',
    'tree': "Module(body=[Assign(targets=[Name(id='x', ctx=Store())], value=IfExp(test=Compare(left=Name(id='y', ctx=Load()), ops=[Is()], comparators=[Constant(value=1)]), body=Constant(value='\\\\d'), orelse=Name(id='z', ctx=Load())))])",
    'eval tree': "Expression(body=BinOp(left=Name(id='a', ctx=Load()), op=Add(), right=Name(id='b', ctx=Load())))",
    'round trip': 3,
    'imported in __exit__: bare * with a type comment': 1,
    'imported in __exit__: an f-string in a function': 3,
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

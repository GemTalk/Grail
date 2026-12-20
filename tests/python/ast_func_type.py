"""ast.parse(..., mode='func_type') parses a function's type.

``(int, *str, **Any) -> float`` is how a ``# type:`` comment on a def writes
the def's type, and CPython parses one with
``compile(src, f, 'func_type', PyCF_ONLY_AST)``, which ``ast.parse`` passes
on, into a FunctionType(argtypes, returns).  Its grammar is
``'(' [type_expressions] ')' '->' expression NEWLINE* ENDMARKER``, where
type_expressions is expressions, then at most one ``*`` expression, then at
most one ``**`` one.  Grail accepted the mode name and parsed the text as a
module, so ``() -> int`` was "invalid syntax" and test_type_comments'
test_func_type_input failed.

Each source check is the tree ``ast.parse`` answers (``ast.dump`` with its
positions), or the error it raises with its location (lineno, offset,
end_lineno, end_offset).

An error at the end of the input when nothing follows it (``()``,
``() ->``) is located at offset 0, as CPython locates one in eval and single
mode too.  An unclosed bracket is left out: Grail's tokenizer reports it
before the parse begins, in every mode.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import ast
import sys

SOURCES = [
    # the types the grammar takes
    "() -> int",
    "(int) -> List[str]",
    "(int, *str, **Any) -> float",
    "(*str) -> None",
    "(**Any) -> None",
    "(*str, **Any) -> None",
    "(int, str) -> int | None",
    "(a.b, c[d], 'e', 1) -> f()",
    "(x := 1) -> y",
    "(lambda: 1) -> x if y else z",
    "(int,\n str) -> None",
    "() -> int\n\n",
    "() -> int  # type: x",
    # and the ones it refuses
    "(int, *str, *Any) -> float",
    "(int, **str, Any) -> float",
    "(**int, **str) -> float",
    "(*a, b) -> x",
    "(**a, *b) -> x",
    "(a, *b, **c, d) -> x",
    "(int, * *a) -> x",
    "(* *a) -> x",
    "(*) -> x",
    "(**) -> x",
    "(**a, ) -> x",
    "(a, *b, ) -> x",
    "(int,) -> x",
    "(a, b=1) -> x",
    "int -> x",
    "(int) x",
    "() -> int x",
    "() -> *x",
    "() -> **x",
    "() -> yield",
    "() ->\n",
    "()",
    "() ->",
    "(int, str)",
    "(int)\n-> str",
    "() -> int\n() -> int",
    "  () -> int",
]


def parsed(source, **kw):
    try:
        return ast.dump(ast.parse(source, '<unknown>', 'func_type', **kw),
                        include_attributes=True)
    except SyntaxError as e:
        return '%s: %s %r' % (type(e).__name__, e.msg,
                              (e.lineno, e.offset, e.end_lineno, e.end_offset))


def call(fn):
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def _results():
    results = {}
    for i, src in enumerate(SOURCES):
        results['%02d %r' % (i, src)] = parsed(src)
    # compile() parses func_type for a tree and nothing else.
    results['compile: the tree'] = call(lambda: ast.dump(compile(
        '(int, *str) -> bool', '<s>', 'func_type', ast.PyCF_ONLY_AST)))
    results['compile: no PyCF_ONLY_AST'] = call(lambda: compile(
        '() -> int', '<s>', 'func_type'))
    results['compile: a bad mode, PyCF_ONLY_AST'] = call(lambda: compile(
        'x', '<s>', 'bogus', ast.PyCF_ONLY_AST))
    results['compile: a bad mode'] = call(lambda: compile('x', '<s>', 'bogus'))
    results['ast.parse: a bad mode'] = call(lambda: ast.parse('x', mode='bogus'))
    results['compile: keywords'] = call(lambda: type(compile(
        source='() -> int', filename='<s>', mode='func_type',
        flags=ast.PyCF_ONLY_AST)).__name__)
    results['ast.parse: bytes'] = call(lambda: ast.dump(
        ast.parse(b'(int) -> str', mode='func_type')))
    results['ast.parse: type_comments'] = call(lambda: ast.dump(
        ast.parse('(int) -> str  # type: x', mode='func_type', type_comments=True)))
    # The optimiser leaves a FunctionType alone.
    results['ast.parse: optimize=1'] = call(lambda: ast.dump(
        ast.parse('(__debug__) -> __debug__', mode='func_type', optimize=1)))
    results['compile: PyCF_OPTIMIZED_AST'] = call(lambda: ast.dump(compile(
        '(__debug__) -> __debug__', '<s>', 'func_type', ast.PyCF_OPTIMIZED_AST)))
    # A tree handed back to compile().
    tree = ast.parse('(__debug__) -> int', mode='func_type')
    results['compile a FunctionType: func_type'] = call(lambda: ast.dump(compile(
        tree, '<s>', 'func_type', ast.PyCF_ONLY_AST)))
    results['compile a FunctionType: optimized'] = call(lambda: ast.dump(compile(
        tree, '<s>', 'func_type', ast.PyCF_OPTIMIZED_AST)))
    results['compile a FunctionType: no PyCF_ONLY_AST'] = call(lambda: compile(
        tree, '<s>', 'func_type'))
    results['compile a FunctionType: exec'] = call(lambda: compile(
        tree, '<s>', 'exec'))
    results['compile a FunctionType: eval'] = call(lambda: compile(
        tree, '<s>', 'eval'))
    results['compile a Module: func_type'] = call(lambda: compile(
        ast.parse('x'), '<s>', 'func_type', ast.PyCF_ONLY_AST))
    results['compile an Expression: func_type'] = call(lambda: compile(
        ast.parse('x', mode='eval'), '<s>', 'func_type', ast.PyCF_ONLY_AST))
    # The node itself.
    tree = ast.parse('(int, *str, **Any) -> float', mode='func_type')
    results['node: a mod'] = isinstance(tree, ast.mod)
    results['node: fields'] = tree._fields
    results['node: no position'] = [a for a in ('lineno', 'col_offset', 'end_lineno',
                                                'end_col_offset') if hasattr(tree, a)]
    results['node: walk'] = [type(n).__name__ for n in ast.walk(tree)]
    results['node: unparse'] = call(lambda: ast.unparse(tree))
    # What it is for: the type comment of a def.
    module = ast.parse('def f(a, b):\n    # type: (int, str) -> bool\n    pass\n',
                       type_comments=True)
    results["a def's type comment"] = call(lambda: ast.dump(
        ast.parse(module.body[0].type_comment, mode='func_type')))
    return results


EXPECTED = {
    "00 '() -> int'": "FunctionType(returns=Name(id='int', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=9))",
    "01 '(int) -> List[str]'": "FunctionType(argtypes=[Name(id='int', ctx=Load(), lineno=1, col_offset=1, end_lineno=1, end_col_offset=4)], returns=Subscript(value=Name(id='List', ctx=Load(), lineno=1, col_offset=9, end_lineno=1, end_col_offset=13), slice=Name(id='str', ctx=Load(), lineno=1, col_offset=14, end_lineno=1, end_col_offset=17), ctx=Load(), lineno=1, col_offset=9, end_lineno=1, end_col_offset=18))",
    "02 '(int, *str, **Any) -> float'": "FunctionType(argtypes=[Name(id='int', ctx=Load(), lineno=1, col_offset=1, end_lineno=1, end_col_offset=4), Name(id='str', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=10), Name(id='Any', ctx=Load(), lineno=1, col_offset=14, end_lineno=1, end_col_offset=17)], returns=Name(id='float', ctx=Load(), lineno=1, col_offset=22, end_lineno=1, end_col_offset=27))",
    "03 '(*str) -> None'": "FunctionType(argtypes=[Name(id='str', ctx=Load(), lineno=1, col_offset=2, end_lineno=1, end_col_offset=5)], returns=Constant(value=None, lineno=1, col_offset=10, end_lineno=1, end_col_offset=14))",
    "04 '(**Any) -> None'": "FunctionType(argtypes=[Name(id='Any', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=6)], returns=Constant(value=None, lineno=1, col_offset=11, end_lineno=1, end_col_offset=15))",
    "05 '(*str, **Any) -> None'": "FunctionType(argtypes=[Name(id='str', ctx=Load(), lineno=1, col_offset=2, end_lineno=1, end_col_offset=5), Name(id='Any', ctx=Load(), lineno=1, col_offset=9, end_lineno=1, end_col_offset=12)], returns=Constant(value=None, lineno=1, col_offset=17, end_lineno=1, end_col_offset=21))",
    "06 '(int, str) -> int | None'": "FunctionType(argtypes=[Name(id='int', ctx=Load(), lineno=1, col_offset=1, end_lineno=1, end_col_offset=4), Name(id='str', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=9)], returns=BinOp(left=Name(id='int', ctx=Load(), lineno=1, col_offset=14, end_lineno=1, end_col_offset=17), op=BitOr(), right=Constant(value=None, lineno=1, col_offset=20, end_lineno=1, end_col_offset=24), lineno=1, col_offset=14, end_lineno=1, end_col_offset=24))",
    '07 "(a.b, c[d], \'e\', 1) -> f()"': "FunctionType(argtypes=[Attribute(value=Name(id='a', ctx=Load(), lineno=1, col_offset=1, end_lineno=1, end_col_offset=2), attr='b', ctx=Load(), lineno=1, col_offset=1, end_lineno=1, end_col_offset=4), Subscript(value=Name(id='c', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7), slice=Name(id='d', ctx=Load(), lineno=1, col_offset=8, end_lineno=1, end_col_offset=9), ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=10), Constant(value='e', lineno=1, col_offset=12, end_lineno=1, end_col_offset=15), Constant(value=1, lineno=1, col_offset=17, end_lineno=1, end_col_offset=18)], returns=Call(func=Name(id='f', ctx=Load(), lineno=1, col_offset=23, end_lineno=1, end_col_offset=24), lineno=1, col_offset=23, end_lineno=1, end_col_offset=26))",
    "08 '(x := 1) -> y'": 'SyntaxError: invalid syntax (1, 4, 1, 6)',
    "09 '(lambda: 1) -> x if y else z'": "FunctionType(argtypes=[Lambda(args=arguments(), body=Constant(value=1, lineno=1, col_offset=9, end_lineno=1, end_col_offset=10), lineno=1, col_offset=1, end_lineno=1, end_col_offset=10)], returns=IfExp(test=Name(id='y', ctx=Load(), lineno=1, col_offset=20, end_lineno=1, end_col_offset=21), body=Name(id='x', ctx=Load(), lineno=1, col_offset=15, end_lineno=1, end_col_offset=16), orelse=Name(id='z', ctx=Load(), lineno=1, col_offset=27, end_lineno=1, end_col_offset=28), lineno=1, col_offset=15, end_lineno=1, end_col_offset=28))",
    "10 '(int,\\n str) -> None'": "FunctionType(argtypes=[Name(id='int', ctx=Load(), lineno=1, col_offset=1, end_lineno=1, end_col_offset=4), Name(id='str', ctx=Load(), lineno=2, col_offset=1, end_lineno=2, end_col_offset=4)], returns=Constant(value=None, lineno=2, col_offset=9, end_lineno=2, end_col_offset=13))",
    "11 '() -> int\\n\\n'": "FunctionType(returns=Name(id='int', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=9))",
    "12 '() -> int  # type: x'": "FunctionType(returns=Name(id='int', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=9))",
    "13 '(int, *str, *Any) -> float'": 'SyntaxError: invalid syntax (1, 13, 1, 14)',
    "14 '(int, **str, Any) -> float'": 'SyntaxError: invalid syntax (1, 12, 1, 13)',
    "15 '(**int, **str) -> float'": 'SyntaxError: invalid syntax (1, 7, 1, 8)',
    "16 '(*a, b) -> x'": 'SyntaxError: invalid syntax (1, 6, 1, 7)',
    "17 '(**a, *b) -> x'": 'SyntaxError: invalid syntax (1, 5, 1, 6)',
    "18 '(a, *b, **c, d) -> x'": 'SyntaxError: invalid syntax (1, 12, 1, 13)',
    "19 '(int, * *a) -> x'": 'SyntaxError: invalid syntax (1, 9, 1, 10)',
    "20 '(* *a) -> x'": 'SyntaxError: invalid syntax (1, 4, 1, 5)',
    "21 '(*) -> x'": 'SyntaxError: invalid syntax (1, 3, 1, 4)',
    "22 '(**) -> x'": 'SyntaxError: invalid syntax (1, 4, 1, 5)',
    "23 '(**a, ) -> x'": 'SyntaxError: invalid syntax (1, 5, 1, 6)',
    "24 '(a, *b, ) -> x'": 'SyntaxError: invalid syntax (1, 9, 1, 10)',
    "25 '(int,) -> x'": 'SyntaxError: invalid syntax (1, 6, 1, 7)',
    "26 '(a, b=1) -> x'": 'SyntaxError: invalid syntax (1, 6, 1, 7)',
    "27 'int -> x'": 'SyntaxError: invalid syntax (1, 1, 1, 4)',
    "28 '(int) x'": 'SyntaxError: invalid syntax (1, 7, 1, 8)',
    "29 '() -> int x'": 'SyntaxError: invalid syntax (1, 11, 1, 12)',
    "30 '() -> *x'": 'SyntaxError: invalid syntax (1, 7, 1, 8)',
    "31 '() -> **x'": 'SyntaxError: invalid syntax (1, 7, 1, 9)',
    "32 '() -> yield'": 'SyntaxError: invalid syntax (1, 7, 1, 12)',
    "33 '() ->\\n'": 'SyntaxError: invalid syntax (1, 6, 1, 7)',
    "34 '()'": 'SyntaxError: invalid syntax (1, 0, 1, 0)',
    "35 '() ->'": 'SyntaxError: invalid syntax (1, 0, 1, 0)',
    "36 '(int, str)'": 'SyntaxError: invalid syntax (1, 0, 1, 0)',
    "37 '(int)\\n-> str'": 'SyntaxError: invalid syntax (1, 6, 1, 7)',
    "38 '() -> int\\n() -> int'": 'SyntaxError: invalid syntax (2, 1, 2, 2)',
    "39 '  () -> int'": 'IndentationError: unexpected indent (1, 2, 1, -1)',
    'compile: the tree': "FunctionType(argtypes=[Name(id='int', ctx=Load()), Name(id='str', ctx=Load())], returns=Name(id='bool', ctx=Load()))",
    'compile: no PyCF_ONLY_AST': "ValueError: compile() mode 'func_type' requires flag PyCF_ONLY_AST",
    'compile: a bad mode, PyCF_ONLY_AST': "ValueError: compile() mode must be 'exec', 'eval', 'single' or 'func_type'",
    'compile: a bad mode': "ValueError: compile() mode must be 'exec', 'eval' or 'single'",
    'ast.parse: a bad mode': "ValueError: compile() mode must be 'exec', 'eval', 'single' or 'func_type'",
    'compile: keywords': 'FunctionType',
    'ast.parse: bytes': "FunctionType(argtypes=[Name(id='int', ctx=Load())], returns=Name(id='str', ctx=Load()))",
    'ast.parse: type_comments': 'SyntaxError: invalid syntax (<unknown>, line 1)',
    'ast.parse: optimize=1': "FunctionType(argtypes=[Name(id='__debug__', ctx=Load())], returns=Name(id='__debug__', ctx=Load()))",
    'compile: PyCF_OPTIMIZED_AST': "FunctionType(argtypes=[Name(id='__debug__', ctx=Load())], returns=Name(id='__debug__', ctx=Load()))",
    'compile a FunctionType: func_type': "FunctionType(argtypes=[Name(id='__debug__', ctx=Load())], returns=Name(id='int', ctx=Load()))",
    'compile a FunctionType: optimized': "FunctionType(argtypes=[Name(id='__debug__', ctx=Load())], returns=Name(id='int', ctx=Load()))",
    'compile a FunctionType: no PyCF_ONLY_AST': "ValueError: compile() mode 'func_type' requires flag PyCF_ONLY_AST",
    'compile a FunctionType: exec': 'TypeError: expected Module node, got FunctionType',
    'compile a FunctionType: eval': 'TypeError: expected Expression node, got FunctionType',
    'compile a Module: func_type': 'TypeError: expected FunctionType node, got Module',
    'compile an Expression: func_type': 'TypeError: expected FunctionType node, got Expression',
    'node: a mod': True,
    'node: fields': ('argtypes', 'returns'),
    'node: no position': [],
    'node: walk': ['FunctionType', 'Name', 'Name', 'Name', 'Name', 'Load', 'Load', 'Load', 'Load'],
    'node: unparse': '(int, str, Any) -> float',
    "a def's type comment": "FunctionType(argtypes=[Name(id='int', ctx=Load()), Name(id='str', ctx=Load())], returns=Name(id='bool', ctx=Load()))",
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

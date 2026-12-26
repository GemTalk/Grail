"""Errors after a def's ``->``, reported where CPython reports them.

CPython's ``function_def_raw`` reads ``['->' z=expression] &&':'``.  The
annotation is optional, so where no expression follows the arrow the option
fails and the forced colon is checked at the arrow itself: ``def f() ->:`` is
``expected ':'`` over the ``->``.  Grail parsed the annotation as soon as it
had read the arrow, and the generic error escaped from the missing expression
(#3232).  Where an expression does follow but no colon after it, the error is
at the token after the longest prefix that parses as an expression:
``def f() -> a +:`` is ``expected ':'`` at the ``+``.  An error with a message
of its own, raised while that expression is parsed, comes first, and so does
the hint for a Python 2 ``print`` or ``exec``.

Not covered: a bracket left open at the end of the source (#3244).  A
conditional whose condition is followed by an operator or a dot is in
conditional_expected_else.py (#3225).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import ast
import sys
import traceback


def error_of(src):
    try:
        compile(src, '?', 'exec')
        return 'compiled'
    except SyntaxError as e:
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)


def returns_of(src):
    node = ast.parse(src).body[0]
    if isinstance(node, ast.ClassDef):
        node = node.body[0]
    return ast.dump(node.returns)


def rendered(src):
    try:
        compile(src, '?', 'exec')
        return 'compiled'
    except SyntaxError as e:
        return traceback.format_exception_only(e)[1:-1]


CASES = {
    # Moved: no expression follows the arrow, so the colon is expected over it.
    'nothing after the arrow': 'def f() ->\n  pass\n',
    'a colon right after the arrow': 'def f() ->:\n  pass\n',
    'a space and a colon after the arrow': 'def f() -> :\n  pass\n',
    'async def': 'async def f() ->\n  pass\n',
    'a method': 'class C:\n  def m(self) ->\n    pass\n',
    'type parameters': 'def f[T]() ->: pass\n',
    'parameters': 'def f(a, b) ->: pass\n',
    'a comment after the arrow': 'def f() ->  # c\n  pass\n',
    'a line continuation after the arrow': 'def f() -> \\\n: pass\n',
    'the end of the input': 'def f() ->',
    'a newline and the end of the input': 'def f() ->\n',
    'a starred annotation': 'def f() -> *a: pass\n',
    'a starred annotation and a name': 'def f() -> *a, b: pass\n',
    'a double star': 'def f() -> **a: pass\n',
    'yield': 'def f() -> yield: pass\n',
    'yield and a value': 'def f() -> yield x: pass\n',
    'not alone': 'def f() -> not: pass\n',
    'a minus alone': 'def f() -> -: pass\n',
    'a tilde alone': 'def f() -> ~: pass\n',
    'a lambda with no body': 'def f() -> lambda: pass\n',
    'a lambda with a parameter and no body': 'def f() -> lambda x: pass\n',
    'an equals sign': 'def f() -> =: pass\n',
    'an equals sign and a value': 'def f() -> = 1: pass\n',
    'a second arrow': 'def f() -> -> int: pass\n',
    'await alone': 'def f() -> await: pass\n',
    'an unfinished comprehension': 'def f() -> [x for x in]: pass\n',
    'pass': 'def f() -> pass\n',
    'return': 'def f() -> return: pass\n',
    'if': 'def f() -> if: pass\n',
    'def': 'def f() -> def: pass\n',
    'async': 'def f() -> async: pass\n',
    # Moved: a shorter expression parses, and the colon is expected after it.
    'an operator with no operand': 'def f() -> a +: pass\n',
    'if with no condition': 'def f() -> a if: pass\n',
    'if after a number': 'def f() -> 1 if: pass\n',
    'a walrus': 'def f() -> x := 1: pass\n',
    'a walrus with no space before it': 'def f() -> x:= 1: pass\n',
    'a dot with no name': 'def f() -> a.: pass\n',
    'a second dot with no name': 'def f() -> a.b.: pass\n',
    'a dot after a subscript': 'def f() -> a[1].: pass\n',
    'not in with no operand': 'def f() -> a not in: pass\n',
    'or with no operand': 'def f() -> a or: pass\n',
    'and not with no operand': 'def f() -> a and not: pass\n',
    'a comparison with no operand': 'def f() -> a < : pass\n',
    'a power with no operand': 'def f() -> a ** : pass\n',
    'an operator after a lambda body': 'def f() -> lambda: x +: pass\n',
    # Moved: the Python 2 print or exec.
    'print and a name': 'def f() -> print x: pass\n',
    'print, a name and another': 'def f() -> print x y: pass\n',
    'print, a name and an operator': 'def f() -> print x +: pass\n',
    'exec and a name': 'def f() -> exec x: pass\n',
    # Stay: right before the change.
    'a name and no colon': 'def f() -> int\n  pass\n',
    'a name at the end of the input': 'def f() -> int',
    'None and a newline': 'def f() -> None\n',
    'a name after the annotation': 'def f() -> a b: pass\n',
    'a conditional with no else': 'def f() -> a if b c: pass\n',
    'a conditional with no else, and a newline': 'def f() -> a if b\n',
    'else with no expression': 'def f() -> a if b else: pass\n',
    'a conditional and a number': 'def f() -> 1 if 2 else 3 4: pass\n',
    'a trailing comma': 'def f() -> a,: pass\n',
    'a tuple': 'def f() -> a, b: pass\n',
    'a comma and a newline': 'def f() -> a,\n',
    'for after the annotation': 'def f() -> x for x in y: pass\n',
    'not after the annotation': 'def f() -> a not: pass\n',
    'two numbers': 'def f() -> 1 2: pass\n',
    'a missing comma in parentheses': 'def f() -> (a b): pass\n',
    'a missing comma in a call': 'def f() -> f(a b): pass\n',
    'a missing comma in a set': 'def f() -> {a b}: pass\n',
    'a generator argument': 'def f() -> f(x for x in y, 1): pass\n',
    'not after an operator': 'def f() -> a + not b: pass\n',
    'a walrus in parentheses': 'def f() -> (x := 1): pass\n',
    'await and a value': 'def f() -> await x: pass\n',
    'an unmatched parenthesis': 'def f() -> ):\n  pass\n',
    'an unclosed subscript': 'def f() -> a[: pass\n',
    'a semicolon': 'def f() -> a; pass\n',
    'an equals sign after the annotation': 'def f() -> a = 1: pass\n',
    'a second colon': 'def f() -> a: b: pass\n',
    'a print call and a name': 'def f() -> print(x) y: pass\n',
    'print and a newline': 'def f() -> print\n',
    'a name after a lambda body': 'def f() -> lambda: x y: pass\n',
    'strings and a name': "def f() -> 'a' 'b' c: pass\n",
    'True and False': 'def f() -> True False: pass\n',
    'a subscript and a name': 'def f() -> a[1] b: pass\n',
    'a negated name and a name': 'def f() -> -a b: pass\n',
    'an f-string and a name': "def f() -> f'x' y: pass\n",
    'an attribute of None and a name': 'def f() -> None.x y: pass\n',
}

RESULTS = {name: error_of(src) for name, src in CASES.items()}

VALID = {
    'a name': 'def f() -> int: pass\n',
    'a lambda': 'def f() -> lambda: 1: pass\n',
    'an ellipsis': 'def f() -> ...: pass\n',
    'print alone': 'def f() -> print: pass\n',
    'a call': 'def f() -> a(): pass\n',
    'a subscript': 'def f() -> list[int]: pass\n',
    'a conditional': 'def f() -> a if b else c: pass\n',
    'a union': 'def f() -> int | None: pass\n',
    'a string': "def f() -> 'C': pass\n",
    'async def': 'async def f() -> int: pass\n',
    'a method': "class C:\n  def m(self) -> 'C': pass\n",
    'type parameters': 'def f[T]() -> T: pass\n',
}

for name, src in VALID.items():
    RESULTS['valid, ' + name] = returns_of(src)

RESULTS['nothing after the arrow, rendered'] = rendered('def f() ->\n  pass\n')
RESULTS['an operator with no operand, rendered'] = rendered('def f() -> a +: pass\n')


EXPECTED = {
    'nothing after the arrow': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'a colon right after the arrow': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'a space and a colon after the arrow': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'async def': ('SyntaxError', "expected ':'", 1, 15, 1, 17),
    'a method': ('SyntaxError', "expected ':'", 2, 15, 2, 17),
    'type parameters': ('SyntaxError', "expected ':'", 1, 12, 1, 14),
    'parameters': ('SyntaxError', "expected ':'", 1, 13, 1, 15),
    'a comment after the arrow': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'a line continuation after the arrow': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'the end of the input': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'a newline and the end of the input': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'a starred annotation': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'a starred annotation and a name': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'a double star': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'yield': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'yield and a value': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'not alone': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'a minus alone': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'a tilde alone': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'a lambda with no body': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'a lambda with a parameter and no body': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'an equals sign': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'an equals sign and a value': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'a second arrow': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'await alone': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'an unfinished comprehension': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'pass': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'return': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'if': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'def': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'async': ('SyntaxError', "expected ':'", 1, 9, 1, 11),
    'an operator with no operand': ('SyntaxError', "expected ':'", 1, 14, 1, 15),
    'if with no condition': ('SyntaxError', "expected ':'", 1, 14, 1, 16),
    'if after a number': ('SyntaxError', "expected ':'", 1, 14, 1, 16),
    'a walrus': ('SyntaxError', "expected ':'", 1, 14, 1, 16),
    'a walrus with no space before it': ('SyntaxError', "expected ':'", 1, 13, 1, 15),
    'a dot with no name': ('SyntaxError', "expected ':'", 1, 13, 1, 14),
    'a second dot with no name': ('SyntaxError', "expected ':'", 1, 15, 1, 16),
    'a dot after a subscript': ('SyntaxError', "expected ':'", 1, 16, 1, 17),
    'not in with no operand': ('SyntaxError', "expected ':'", 1, 14, 1, 17),
    'or with no operand': ('SyntaxError', "expected ':'", 1, 14, 1, 16),
    'and not with no operand': ('SyntaxError', "expected ':'", 1, 14, 1, 17),
    'a comparison with no operand': ('SyntaxError', "expected ':'", 1, 14, 1, 15),
    'a power with no operand': ('SyntaxError', "expected ':'", 1, 14, 1, 16),
    'an operator after a lambda body': ('SyntaxError', "expected ':'", 1, 22, 1, 23),
    'print and a name': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 12, 1, 19),
    'print, a name and another': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 12, 1, 19),
    'print, a name and an operator': ('SyntaxError', "Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 12, 1, 19),
    'exec and a name': ('SyntaxError', "Missing parentheses in call to 'exec'. Did you mean exec(...)?", 1, 12, 1, 18),
    'a name and no colon': ('SyntaxError', "expected ':'", 1, 15, 1, 16),
    'a name at the end of the input': ('SyntaxError', "expected ':'", 1, 15, 1, 16),
    'None and a newline': ('SyntaxError', "expected ':'", 1, 16, 1, 17),
    'a name after the annotation': ('SyntaxError', "expected ':'", 1, 14, 1, 15),
    'a conditional with no else': ('SyntaxError', "expected 'else' after 'if' expression", 1, 12, 1, 18),
    'a conditional with no else, and a newline': ('SyntaxError', "expected 'else' after 'if' expression", 1, 12, 1, 18),
    'else with no expression': ('SyntaxError', "expected expression after 'else', but statement is given", 1, 23, 1, 24),
    'a conditional and a number': ('SyntaxError', "expected ':'", 1, 26, 1, 27),
    'a trailing comma': ('SyntaxError', "expected ':'", 1, 13, 1, 14),
    'a tuple': ('SyntaxError', "expected ':'", 1, 13, 1, 14),
    'a comma and a newline': ('SyntaxError', "expected ':'", 1, 13, 1, 14),
    'for after the annotation': ('SyntaxError', "expected ':'", 1, 14, 1, 17),
    'not after the annotation': ('SyntaxError', "expected ':'", 1, 14, 1, 17),
    'two numbers': ('SyntaxError', "expected ':'", 1, 14, 1, 15),
    'a missing comma in parentheses': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 13, 1, 16),
    'a missing comma in a call': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 14, 1, 17),
    'a missing comma in a set': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 13, 1, 16),
    'a generator argument': ('SyntaxError', 'Generator expression must be parenthesized', 1, 14, 1, 26),
    'not after an operator': ('SyntaxError', "'not' after an operator must be parenthesized", 1, 16, 1, 21),
    'a walrus in parentheses': ('SyntaxError', 'named expression cannot be used within an annotation', 1, 13, 1, 19),
    'await and a value': ('SyntaxError', 'await expression cannot be used within an annotation', 1, 12, 1, 19),
    'an unmatched parenthesis': ('SyntaxError', "unmatched ')'", 1, 12, 1, 12),
    'an unclosed subscript': ('SyntaxError', "'[' was never closed", 1, 13, 1, 0),
    'a semicolon': ('SyntaxError', "expected ':'", 1, 13, 1, 14),
    'an equals sign after the annotation': ('SyntaxError', "expected ':'", 1, 14, 1, 15),
    'a second colon': ('SyntaxError', 'invalid syntax', 1, 18, 1, 22),
    'a print call and a name': ('SyntaxError', "expected ':'", 1, 21, 1, 22),
    'print and a newline': ('SyntaxError', "expected ':'", 1, 17, 1, 18),
    'a name after a lambda body': ('SyntaxError', "expected ':'", 1, 22, 1, 23),
    'strings and a name': ('SyntaxError', "expected ':'", 1, 20, 1, 21),
    'True and False': ('SyntaxError', "expected ':'", 1, 17, 1, 22),
    'a subscript and a name': ('SyntaxError', "expected ':'", 1, 17, 1, 18),
    'a negated name and a name': ('SyntaxError', "expected ':'", 1, 15, 1, 16),
    'an f-string and a name': ('SyntaxError', "expected ':'", 1, 17, 1, 18),
    'an attribute of None and a name': ('SyntaxError', "expected ':'", 1, 19, 1, 20),
    'valid, a name': "Name(id='int', ctx=Load())",
    'valid, a lambda': 'Lambda(args=arguments(), body=Constant(value=1))',
    'valid, an ellipsis': 'Constant(value=Ellipsis)',
    'valid, print alone': "Name(id='print', ctx=Load())",
    'valid, a call': "Call(func=Name(id='a', ctx=Load()))",
    'valid, a subscript': "Subscript(value=Name(id='list', ctx=Load()), slice=Name(id='int', ctx=Load()), ctx=Load())",
    'valid, a conditional': "IfExp(test=Name(id='b', ctx=Load()), body=Name(id='a', ctx=Load()), orelse=Name(id='c', ctx=Load()))",
    'valid, a union': "BinOp(left=Name(id='int', ctx=Load()), op=BitOr(), right=Constant(value=None))",
    'valid, a string': "Constant(value='C')",
    'valid, async def': "Name(id='int', ctx=Load())",
    'valid, a method': "Constant(value='C')",
    'valid, type parameters': "Name(id='T', ctx=Load())",
    'nothing after the arrow, rendered': ['    def f() ->\n', '            ^^\n'],
    'an operator with no operand, rendered': ['    def f() -> a +: pass\n', '                 ^\n'],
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

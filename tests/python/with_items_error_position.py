"""Errors in a ``with`` statement's items, reported where CPython reports them.

CPython's ``with_stmt`` tries the parenthesized items list
``'(' ','.with_item+ ','? ')'`` before the plain form, which reads the
parentheses as part of the first item's expression.  Both of its passes try
them in that order.  So when neither form parses, the error is a message of
the list's own if it has one, then one of the plain form's, and otherwise
the generic error at the furthest token the first pass read.  Grail always
reported the plain form's error, which stops at the first ``as``:
``with (a as b -): pass`` was invalid syntax at the ``as`` (#3220).

After an ``as``, CPython's ``with_item`` takes a target only where a comma,
``)`` or ``:`` follows it.  Otherwise its second pass reads an expression
there (``invalid_with_item``), which brings the missing-comma hint inside
the parentheses, ``expected 'else'``, and ``cannot assign to`` an
expression that is no target.  Grail read a target and checked it at once.

Not covered: a starred context manager, which Grail accepts (#3236).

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


def items_of(src):
    tree = ast.parse(src)
    node = tree.body[0]
    if isinstance(node, ast.AsyncFunctionDef):
        node = node.body[0]
    return [(ast.dump(item.context_expr), item.optional_vars and ast.dump(item.optional_vars))
            for item in node.items]


def rendered(src):
    try:
        compile(src, '?', 'exec')
        return 'compiled'
    except SyntaxError as e:
        return traceback.format_exception_only(e)[1:-1]


CASES = {
    # Moved: the parenthesized list's error.
    'a name after the target': 'with (a as b c): pass\n',
    'an operator after the target': 'with (a as b -): pass\n',
    'a dot after the target': 'with (a as b.): pass\n',
    'not after the target': 'with (a as b not): pass\n',
    'a name after the second target': 'with (a as b, c as d e): pass\n',
    'a name after the third item': 'with (a as b, c as d, e f): pass\n',
    'a dot after the second target': 'with (a as b, c as d.): pass\n',
    'a name after the list': 'with (a as b) c: pass\n',
    'as after the list': 'with (a as b) as c: pass\n',
    'a comma after the list': 'with (a as b), c: pass\n',
    'an operator after the list': 'with (a as b) + c: pass\n',
    'if after the list': 'with (a as b) if c: pass\n',
    'two commas': 'with (a as b,, c): pass\n',
    'a literal target': 'with (a as 1): pass\n',
    'a call target': 'with (a as f()): pass\n',
    'a literal second target': 'with (a as b, c as 1): pass\n',
    'None as the target': 'with (a as None): pass\n',
    'a lambda target': 'with (a as lambda: 1): pass\n',
    'a list target and a name': 'with (a as [b, c] d): pass\n',
    'True and a name': 'with (a as True c): pass\n',
    'an attribute target and a name': 'with (a as b.c d): pass\n',
    'a subscript target and a name': 'with (a as b[0] c): pass\n',
    'a name and a trailing comma': 'with (a as b c,): pass\n',
    'a name on the next line': 'with (a as b\n  c): pass\n',
    'a conditional target with no else': 'with (a as b if c): pass\n',
    'for after the target': 'with (a as b for b in c): pass\n',
    'an equals sign after the target': 'with (a as b = c): pass\n',
    'a walrus after the target': 'with (a as b := c): pass\n',
    'a colon inside the parentheses': 'with (a as b:): pass\n',
    'a string after the target': 'with (a as b "s"): pass\n',
    'a keyword argument as an item': 'with (a as b, c=1): pass\n',
    'async with, a name after the target': 'async def f():\n  async with (a as b c): pass\n',
    'a missing comma between items': 'with (a as b, c d): pass\n',

    # Moved: the plain form, a target checked only where it ends.
    'plain, a lambda target': 'with a as lambda: 1: pass\n',
    'plain, True and a name': 'with a as True c: pass\n',

    # Already right.
    'plain, a name after the target': 'with a as b c: pass\n',
    'plain, an operator after the target': 'with a as b -: pass\n',
    'plain, a missing comma between items': 'with a as b, c d: pass\n',
    'plain, a dot after the target': 'with a as b.: pass\n',
    'plain, a literal target': 'with a as 1: pass\n',
    'plain, a call target': 'with a as f(): pass\n',
    'plain, a conditional target with no else': 'with a as b if c: pass\n',
    'plain, an equals sign after the target': 'with a as b = c: pass\n',
    'plain, a list target and a name': 'with a as [b, c] d: pass\n',
    'plain, None as the target': 'with a as None: pass\n',
    'plain, a string after the target': 'with a as b "s": pass\n',
    'plain, for after the target': 'with a as b for b in c: pass\n',
    'plain, an attribute target and a name': 'with a as b.c d: pass\n',
    'a group with no as and a name': 'with (a b): pass\n',
    'a missing comma in a group': 'with (a, b c): pass\n',
    'an operator with no operand': 'with (a + ): pass\n',
    'a starred target': 'with (a as *b): pass\n',
    'a tuple target': 'with (a as (b, c)): pass\n',
    'an unclosed subscript target': 'with (a as b[): pass\n',
    'a generator argument': 'with (f(x for x in y, 1) as b): pass\n',
    'the list with no colon': 'with (a as b)\n  pass\n',
    'two items with no colon': 'with (a as b, c as d)\n  pass\n',
    'a starred group with as': 'with (*a) as b: pass\n',
}

RESULTS = {name: error_of(src) for name, src in CASES.items()}

VALID = {
    'two items': 'with (a as b, c as d): pass\n',
    'two items and a trailing comma': 'with (a as b, c as d,): pass\n',
    'two bare items': 'with (a, b): pass\n',
    'a tuple as one item': 'with (a, b) as c: pass\n',
    'a group': 'with (a + b): pass\n',
    'a generator expression': 'with (x for x in y): pass\n',
    'one item in parentheses': 'with (a as b): pass\n',
    'a group as one item': 'with (a) as b: pass\n',
    'an attribute and a subscript target': 'with (a as b.c, d as e[0]): pass\n',
    'a tuple target': 'with (a as (b, c)): pass\n',
    'plain items': 'with a as b, c as d: pass\n',
    'async with': 'async def f():\n  async with (a as b, c): pass\n',
}

for name, src in VALID.items():
    RESULTS['valid, ' + name] = items_of(src)

RESULTS['a name after the target, rendered'] = rendered('with (a as b c): pass\n')
RESULTS['an operator after the target, rendered'] = rendered('with (a as b -): pass\n')


EXPECTED = {
    'a name after the target': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 15),
    'an operator after the target': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'a dot after the target': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'not after the target': ('SyntaxError', 'invalid syntax', 1, 14, 1, 17),
    'a name after the second target': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 20, 1, 23),
    'a name after the third item': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 23, 1, 26),
    'a dot after the second target': ('SyntaxError', 'invalid syntax', 1, 22, 1, 23),
    'a name after the list': ('SyntaxError', 'invalid syntax', 1, 15, 1, 16),
    'as after the list': ('SyntaxError', 'invalid syntax', 1, 15, 1, 17),
    'a comma after the list': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'an operator after the list': ('SyntaxError', 'invalid syntax', 1, 15, 1, 16),
    'if after the list': ('SyntaxError', 'invalid syntax', 1, 15, 1, 17),
    'two commas': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'a literal target': ('SyntaxError', 'cannot assign to literal', 1, 12, 1, 13),
    'a call target': ('SyntaxError', 'cannot assign to function call', 1, 12, 1, 15),
    'a literal second target': ('SyntaxError', 'cannot assign to literal', 1, 20, 1, 21),
    'None as the target': ('SyntaxError', 'cannot assign to None', 1, 12, 1, 16),
    'a lambda target': ('SyntaxError', 'cannot assign to lambda', 1, 12, 1, 21),
    'a list target and a name': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 20),
    'True and a name': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 18),
    'an attribute target and a name': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 17),
    'a subscript target and a name': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 18),
    'a name and a trailing comma': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 15),
    'a name on the next line': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 12, 2, 4),
    'a conditional target with no else': ('SyntaxError', "expected 'else' after 'if' expression", 1, 12, 1, 18),
    'for after the target': ('SyntaxError', 'invalid syntax', 1, 14, 1, 17),
    'an equals sign after the target': ('SyntaxError', 'invalid syntax', 1, 14, 1, 15),
    'a walrus after the target': ('SyntaxError', 'invalid syntax', 1, 14, 1, 16),
    'a colon inside the parentheses': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'a string after the target': ('SyntaxError', 'invalid syntax', 1, 14, 1, 17),
    'a keyword argument as an item': ('SyntaxError', 'invalid syntax', 1, 16, 1, 17),
    'async with, a name after the target': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 2, 20, 2, 23),
    'a missing comma between items': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 15, 1, 18),
    'plain, a lambda target': ('SyntaxError', 'cannot assign to lambda', 1, 11, 1, 20),
    'plain, True and a name': ('SyntaxError', 'invalid syntax', 1, 16, 1, 17),
    'plain, a name after the target': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'plain, an operator after the target': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'plain, a missing comma between items': ('SyntaxError', 'invalid syntax', 1, 16, 1, 17),
    'plain, a dot after the target': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'plain, a literal target': ('SyntaxError', 'cannot assign to literal', 1, 11, 1, 12),
    'plain, a call target': ('SyntaxError', 'cannot assign to function call', 1, 11, 1, 14),
    'plain, a conditional target with no else': ('SyntaxError', 'invalid syntax', 1, 13, 1, 15),
    'plain, an equals sign after the target': ('SyntaxError', 'invalid syntax', 1, 13, 1, 14),
    'plain, a list target and a name': ('SyntaxError', 'invalid syntax', 1, 18, 1, 19),
    'plain, None as the target': ('SyntaxError', 'cannot assign to None', 1, 11, 1, 15),
    'plain, a string after the target': ('SyntaxError', 'invalid syntax', 1, 13, 1, 16),
    'plain, for after the target': ('SyntaxError', 'invalid syntax', 1, 13, 1, 16),
    'plain, an attribute target and a name': ('SyntaxError', 'invalid syntax', 1, 15, 1, 16),
    'a group with no as and a name': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10),
    'a missing comma in a group': ('SyntaxError', 'invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13),
    'an operator with no operand': ('SyntaxError', 'invalid syntax', 1, 11, 1, 12),
    'a starred target': ('SyntaxError', 'starred assignment target must be in a list or tuple', 1, 12, 1, 14),
    'a tuple target': 'compiled',
    'an unclosed subscript target': ('SyntaxError', "closing parenthesis ')' does not match opening parenthesis '['", 1, 14, 1, 14),
    'a generator argument': ('SyntaxError', 'Generator expression must be parenthesized', 1, 9, 1, 21),
    'the list with no colon': ('SyntaxError', "expected ':'", 1, 14, 1, 15),
    'two items with no colon': ('SyntaxError', "expected ':'", 1, 22, 1, 23),
    'a starred group with as': ('SyntaxError', 'cannot use starred expression here', 1, 7, 1, 9),
    'valid, two items': [("Name(id='a', ctx=Load())", "Name(id='b', ctx=Store())"), ("Name(id='c', ctx=Load())", "Name(id='d', ctx=Store())")],
    'valid, two items and a trailing comma': [("Name(id='a', ctx=Load())", "Name(id='b', ctx=Store())"), ("Name(id='c', ctx=Load())", "Name(id='d', ctx=Store())")],
    'valid, two bare items': [("Name(id='a', ctx=Load())", None), ("Name(id='b', ctx=Load())", None)],
    'valid, a tuple as one item': [("Tuple(elts=[Name(id='a', ctx=Load()), Name(id='b', ctx=Load())], ctx=Load())", "Name(id='c', ctx=Store())")],
    'valid, a group': [("BinOp(left=Name(id='a', ctx=Load()), op=Add(), right=Name(id='b', ctx=Load()))", None)],
    'valid, a generator expression': [("GeneratorExp(elt=Name(id='x', ctx=Load()), generators=[comprehension(target=Name(id='x', ctx=Store()), iter=Name(id='y', ctx=Load()), is_async=0)])", None)],
    'valid, one item in parentheses': [("Name(id='a', ctx=Load())", "Name(id='b', ctx=Store())")],
    'valid, a group as one item': [("Name(id='a', ctx=Load())", "Name(id='b', ctx=Store())")],
    'valid, an attribute and a subscript target': [("Name(id='a', ctx=Load())", "Attribute(value=Name(id='b', ctx=Load()), attr='c', ctx=Store())"), ("Name(id='d', ctx=Load())", "Subscript(value=Name(id='e', ctx=Load()), slice=Constant(value=0), ctx=Store())")],
    'valid, a tuple target': [("Name(id='a', ctx=Load())", "Tuple(elts=[Name(id='b', ctx=Store()), Name(id='c', ctx=Store())], ctx=Store())")],
    'valid, plain items': [("Name(id='a', ctx=Load())", "Name(id='b', ctx=Store())"), ("Name(id='c', ctx=Load())", "Name(id='d', ctx=Store())")],
    'valid, async with': [("Name(id='a', ctx=Load())", "Name(id='b', ctx=Store())"), ("Name(id='c', ctx=Load())", None)],
    'a name after the target, rendered': ['    with (a as b c): pass\n', '               ^^^\n'],
    'an operator after the target, rendered': ['    with (a as b -): pass\n', '                 ^\n'],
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

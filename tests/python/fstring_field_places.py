"""Places inside an f-string field: after a comment, and in its own brackets.

- A comment in a field left the text Grail parses, so everything after it moved:
  the nodes ast.parse answers and the error a later token has were on the wrong
  column, and with two comments on the wrong line (issue #4071).
- The hint ``Maybe you meant '==' or ':=' instead of '='?`` is not CPython's for
  ``f'{a = b c}'``, where the braces are no brackets, but it is for
  ``f'{(a = 1)}'``.  Grail dropped it for both and said that a valid expression
  was expected after the brace (issue #4072).

Run with --emit to print EXPECTED from CPython.
"""
import ast
import sys

r = {}


def answer(source):
    try:
        return ast.dump(ast.parse(source).body[0].value, include_attributes=True)
    except SyntaxError as e:
        return (e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset, e.text)


COMMENTED = [
    'a # c\n', 'a +\n# a comment\n b', 'a +# a comment\n b', 'a + # x\n b=', '(a, # \u00e9\n b)!r:>{w # z\n}',
    '"#"  # "\n', "'a' # '\n 'b'", '{{a: 1, # one\n b: 2 # two\n}}[c]'.replace('{{', ' {').replace('}}', '}'),
    'f(a, # x\n  b=f"{c # y\n}")', '[x # 1\n for x in y # 2\n if z # 3\n]',
    'a # c\n b', 'a +# a comment\n b c', 'a + # x\n b c=', 'f(a, # x\n b=1, c)', 'a # x\n!x:', 'a # x\n!r c',
    'a # x\n$', '# x\n', '# x\n *', 'a[1 # x\n', 'a:{b # x\n c}', 'a # x\n + # y\n b.c d',
]
for e in COMMENTED:
    for q in ('f"""{%s}"""', 't"""{%s}"""', 'x = f"""a {b # 0\n}{%s}"""'):
        source = q % e
        r[source] = answer(source)

HINTED = [
    '(a = 1)', '[a = 1]', 'f(a, (b = 1))', ' {a = 1}', 'x[a = 1]', '(a) = 1', '(b)(a = 1)', '(a := 1) = 2', 'a = 1',
    '(a = 1) b', '(a.b = 1)', '((a = 1))', '(\n a = 1)', '(1, a = 2, 3)', '"(" a = 1', '(a = b c)', '(a = 1).b',
    '(a b = 1)', 'lambda: (a = 1)', '(a = 1 if b)', '(a if b = 1 else c)',
]
for e in HINTED:
    for q in ('f"""{%s}"""', 'f"""{%s!r:>3}"""', 'f"""{%s=}"""', 't"""{%s}"""', 'f"""{a:{%s}}"""'):
        source = q % e
        r[source] = answer(source)

EXPECTED = {
    'f"""{a # c\n}"""': "JoinedStr(values=[FormattedValue(value=Name(id='a', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), conversion=-1, lineno=1, col_offset=4, end_lineno=2, end_col_offset=1)], lineno=1, col_offset=0, end_lineno=2, end_col_offset=4)",
    't"""{a # c\n}"""': "TemplateStr(values=[Interpolation(value=Name(id='a', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), str='a \\n', conversion=-1, lineno=1, col_offset=4, end_lineno=2, end_col_offset=1)], lineno=1, col_offset=0, end_lineno=2, end_col_offset=4)",
    'x = f"""a {b # 0\n}{a # c\n}"""': "JoinedStr(values=[Constant(value='a ', lineno=1, col_offset=8, end_lineno=1, end_col_offset=10), FormattedValue(value=Name(id='b', ctx=Load(), lineno=1, col_offset=11, end_lineno=1, end_col_offset=12), conversion=-1, lineno=1, col_offset=10, end_lineno=2, end_col_offset=1), FormattedValue(value=Name(id='a', ctx=Load(), lineno=2, col_offset=2, end_lineno=2, end_col_offset=3), conversion=-1, lineno=2, col_offset=1, end_lineno=3, end_col_offset=1)], lineno=1, col_offset=4, end_lineno=3, end_col_offset=4)",
    'f"""{a +\n# a comment\n b}"""': "JoinedStr(values=[FormattedValue(value=BinOp(left=Name(id='a', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), op=Add(), right=Name(id='b', ctx=Load(), lineno=3, col_offset=1, end_lineno=3, end_col_offset=2), lineno=1, col_offset=5, end_lineno=3, end_col_offset=2), conversion=-1, lineno=1, col_offset=4, end_lineno=3, end_col_offset=3)], lineno=1, col_offset=0, end_lineno=3, end_col_offset=6)",
    't"""{a +\n# a comment\n b}"""': "TemplateStr(values=[Interpolation(value=BinOp(left=Name(id='a', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), op=Add(), right=Name(id='b', ctx=Load(), lineno=3, col_offset=1, end_lineno=3, end_col_offset=2), lineno=1, col_offset=5, end_lineno=3, end_col_offset=2), str='a +\\n\\n b', conversion=-1, lineno=1, col_offset=4, end_lineno=3, end_col_offset=3)], lineno=1, col_offset=0, end_lineno=3, end_col_offset=6)",
    'x = f"""a {b # 0\n}{a +\n# a comment\n b}"""': "JoinedStr(values=[Constant(value='a ', lineno=1, col_offset=8, end_lineno=1, end_col_offset=10), FormattedValue(value=Name(id='b', ctx=Load(), lineno=1, col_offset=11, end_lineno=1, end_col_offset=12), conversion=-1, lineno=1, col_offset=10, end_lineno=2, end_col_offset=1), FormattedValue(value=BinOp(left=Name(id='a', ctx=Load(), lineno=2, col_offset=2, end_lineno=2, end_col_offset=3), op=Add(), right=Name(id='b', ctx=Load(), lineno=4, col_offset=1, end_lineno=4, end_col_offset=2), lineno=2, col_offset=2, end_lineno=4, end_col_offset=2), conversion=-1, lineno=2, col_offset=1, end_lineno=4, end_col_offset=3)], lineno=1, col_offset=4, end_lineno=4, end_col_offset=6)",
    'f"""{a +# a comment\n b}"""': "JoinedStr(values=[FormattedValue(value=BinOp(left=Name(id='a', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), op=Add(), right=Name(id='b', ctx=Load(), lineno=2, col_offset=1, end_lineno=2, end_col_offset=2), lineno=1, col_offset=5, end_lineno=2, end_col_offset=2), conversion=-1, lineno=1, col_offset=4, end_lineno=2, end_col_offset=3)], lineno=1, col_offset=0, end_lineno=2, end_col_offset=6)",
    't"""{a +# a comment\n b}"""': "TemplateStr(values=[Interpolation(value=BinOp(left=Name(id='a', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), op=Add(), right=Name(id='b', ctx=Load(), lineno=2, col_offset=1, end_lineno=2, end_col_offset=2), lineno=1, col_offset=5, end_lineno=2, end_col_offset=2), str='a +\\n b', conversion=-1, lineno=1, col_offset=4, end_lineno=2, end_col_offset=3)], lineno=1, col_offset=0, end_lineno=2, end_col_offset=6)",
    'x = f"""a {b # 0\n}{a +# a comment\n b}"""': "JoinedStr(values=[Constant(value='a ', lineno=1, col_offset=8, end_lineno=1, end_col_offset=10), FormattedValue(value=Name(id='b', ctx=Load(), lineno=1, col_offset=11, end_lineno=1, end_col_offset=12), conversion=-1, lineno=1, col_offset=10, end_lineno=2, end_col_offset=1), FormattedValue(value=BinOp(left=Name(id='a', ctx=Load(), lineno=2, col_offset=2, end_lineno=2, end_col_offset=3), op=Add(), right=Name(id='b', ctx=Load(), lineno=3, col_offset=1, end_lineno=3, end_col_offset=2), lineno=2, col_offset=2, end_lineno=3, end_col_offset=2), conversion=-1, lineno=2, col_offset=1, end_lineno=3, end_col_offset=3)], lineno=1, col_offset=4, end_lineno=3, end_col_offset=6)",
    'f"""{a + # x\n b=}"""': "JoinedStr(values=[Constant(value='a + \\n b=', lineno=1, col_offset=5, end_lineno=2, end_col_offset=3), FormattedValue(value=BinOp(left=Name(id='a', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), op=Add(), right=Name(id='b', ctx=Load(), lineno=2, col_offset=1, end_lineno=2, end_col_offset=2), lineno=1, col_offset=5, end_lineno=2, end_col_offset=2), conversion=114, lineno=1, col_offset=4, end_lineno=2, end_col_offset=4)], lineno=1, col_offset=0, end_lineno=2, end_col_offset=7)",
    't"""{a + # x\n b=}"""': "TemplateStr(values=[Constant(value='a + \\n b=', lineno=1, col_offset=5, end_lineno=2, end_col_offset=3), Interpolation(value=BinOp(left=Name(id='a', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), op=Add(), right=Name(id='b', ctx=Load(), lineno=2, col_offset=1, end_lineno=2, end_col_offset=2), lineno=1, col_offset=5, end_lineno=2, end_col_offset=2), str='a + \\n b', conversion=114, lineno=1, col_offset=4, end_lineno=2, end_col_offset=4)], lineno=1, col_offset=0, end_lineno=2, end_col_offset=7)",
    'x = f"""a {b # 0\n}{a + # x\n b=}"""': "JoinedStr(values=[Constant(value='a ', lineno=1, col_offset=8, end_lineno=1, end_col_offset=10), FormattedValue(value=Name(id='b', ctx=Load(), lineno=1, col_offset=11, end_lineno=1, end_col_offset=12), conversion=-1, lineno=1, col_offset=10, end_lineno=2, end_col_offset=1), Constant(value='a + \\n b=', lineno=2, col_offset=2, end_lineno=3, end_col_offset=3), FormattedValue(value=BinOp(left=Name(id='a', ctx=Load(), lineno=2, col_offset=2, end_lineno=2, end_col_offset=3), op=Add(), right=Name(id='b', ctx=Load(), lineno=3, col_offset=1, end_lineno=3, end_col_offset=2), lineno=2, col_offset=2, end_lineno=3, end_col_offset=2), conversion=114, lineno=2, col_offset=1, end_lineno=3, end_col_offset=4)], lineno=1, col_offset=4, end_lineno=3, end_col_offset=7)",
    'f"""{(a, # é\n b)!r:>{w # z\n}}"""': "JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id='a', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7), Name(id='b', ctx=Load(), lineno=2, col_offset=1, end_lineno=2, end_col_offset=2)], ctx=Load(), lineno=1, col_offset=5, end_lineno=2, end_col_offset=3), conversion=114, format_spec=JoinedStr(values=[Constant(value='>', lineno=2, col_offset=6, end_lineno=2, end_col_offset=7), FormattedValue(value=Name(id='w', ctx=Load(), lineno=2, col_offset=8, end_lineno=2, end_col_offset=9), conversion=-1, lineno=2, col_offset=7, end_lineno=3, end_col_offset=1)], lineno=2, col_offset=5, end_lineno=3, end_col_offset=1), lineno=1, col_offset=4, end_lineno=3, end_col_offset=2)], lineno=1, col_offset=0, end_lineno=3, end_col_offset=5)",
    't"""{(a, # é\n b)!r:>{w # z\n}}"""': "TemplateStr(values=[Interpolation(value=Tuple(elts=[Name(id='a', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7), Name(id='b', ctx=Load(), lineno=2, col_offset=1, end_lineno=2, end_col_offset=2)], ctx=Load(), lineno=1, col_offset=5, end_lineno=2, end_col_offset=3), str='(a, \\n b)', conversion=114, format_spec=JoinedStr(values=[Constant(value='>', lineno=2, col_offset=6, end_lineno=2, end_col_offset=7), FormattedValue(value=Name(id='w', ctx=Load(), lineno=2, col_offset=8, end_lineno=2, end_col_offset=9), conversion=-1, lineno=2, col_offset=7, end_lineno=3, end_col_offset=1)], lineno=2, col_offset=5, end_lineno=3, end_col_offset=1), lineno=1, col_offset=4, end_lineno=3, end_col_offset=2)], lineno=1, col_offset=0, end_lineno=3, end_col_offset=5)",
    'x = f"""a {b # 0\n}{(a, # é\n b)!r:>{w # z\n}}"""': "JoinedStr(values=[Constant(value='a ', lineno=1, col_offset=8, end_lineno=1, end_col_offset=10), FormattedValue(value=Name(id='b', ctx=Load(), lineno=1, col_offset=11, end_lineno=1, end_col_offset=12), conversion=-1, lineno=1, col_offset=10, end_lineno=2, end_col_offset=1), FormattedValue(value=Tuple(elts=[Name(id='a', ctx=Load(), lineno=2, col_offset=3, end_lineno=2, end_col_offset=4), Name(id='b', ctx=Load(), lineno=3, col_offset=1, end_lineno=3, end_col_offset=2)], ctx=Load(), lineno=2, col_offset=2, end_lineno=3, end_col_offset=3), conversion=114, format_spec=JoinedStr(values=[Constant(value='>', lineno=3, col_offset=6, end_lineno=3, end_col_offset=7), FormattedValue(value=Name(id='w', ctx=Load(), lineno=3, col_offset=8, end_lineno=3, end_col_offset=9), conversion=-1, lineno=3, col_offset=7, end_lineno=4, end_col_offset=1)], lineno=3, col_offset=5, end_lineno=4, end_col_offset=1), lineno=2, col_offset=1, end_lineno=4, end_col_offset=2)], lineno=1, col_offset=4, end_lineno=4, end_col_offset=5)",
    'f"""{"#"  # "\n}"""': "JoinedStr(values=[FormattedValue(value=Constant(value='#', lineno=1, col_offset=5, end_lineno=1, end_col_offset=8), conversion=-1, lineno=1, col_offset=4, end_lineno=2, end_col_offset=1)], lineno=1, col_offset=0, end_lineno=2, end_col_offset=4)",
    't"""{"#"  # "\n}"""': 'TemplateStr(values=[Interpolation(value=Constant(value=\'#\', lineno=1, col_offset=5, end_lineno=1, end_col_offset=8), str=\'"#"  \\n\', conversion=-1, lineno=1, col_offset=4, end_lineno=2, end_col_offset=1)], lineno=1, col_offset=0, end_lineno=2, end_col_offset=4)',
    'x = f"""a {b # 0\n}{"#"  # "\n}"""': "JoinedStr(values=[Constant(value='a ', lineno=1, col_offset=8, end_lineno=1, end_col_offset=10), FormattedValue(value=Name(id='b', ctx=Load(), lineno=1, col_offset=11, end_lineno=1, end_col_offset=12), conversion=-1, lineno=1, col_offset=10, end_lineno=2, end_col_offset=1), FormattedValue(value=Constant(value='#', lineno=2, col_offset=2, end_lineno=2, end_col_offset=5), conversion=-1, lineno=2, col_offset=1, end_lineno=3, end_col_offset=1)], lineno=1, col_offset=4, end_lineno=3, end_col_offset=4)",
    'f"""{\'a\' # \'\n \'b\'}"""': "JoinedStr(values=[FormattedValue(value=Constant(value='ab', lineno=1, col_offset=5, end_lineno=2, end_col_offset=4), conversion=-1, lineno=1, col_offset=4, end_lineno=2, end_col_offset=5)], lineno=1, col_offset=0, end_lineno=2, end_col_offset=8)",
    't"""{\'a\' # \'\n \'b\'}"""': 'TemplateStr(values=[Interpolation(value=Constant(value=\'ab\', lineno=1, col_offset=5, end_lineno=2, end_col_offset=4), str="\'a\' \\n \'b\'", conversion=-1, lineno=1, col_offset=4, end_lineno=2, end_col_offset=5)], lineno=1, col_offset=0, end_lineno=2, end_col_offset=8)',
    'x = f"""a {b # 0\n}{\'a\' # \'\n \'b\'}"""': "JoinedStr(values=[Constant(value='a ', lineno=1, col_offset=8, end_lineno=1, end_col_offset=10), FormattedValue(value=Name(id='b', ctx=Load(), lineno=1, col_offset=11, end_lineno=1, end_col_offset=12), conversion=-1, lineno=1, col_offset=10, end_lineno=2, end_col_offset=1), FormattedValue(value=Constant(value='ab', lineno=2, col_offset=2, end_lineno=3, end_col_offset=4), conversion=-1, lineno=2, col_offset=1, end_lineno=3, end_col_offset=5)], lineno=1, col_offset=4, end_lineno=3, end_col_offset=8)",
    'f"""{ {a: 1, # one\n b: 2 # two\n}[c]}"""': "JoinedStr(values=[FormattedValue(value=Subscript(value=Dict(keys=[Name(id='a', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=8), Name(id='b', ctx=Load(), lineno=2, col_offset=1, end_lineno=2, end_col_offset=2)], values=[Constant(value=1, lineno=1, col_offset=10, end_lineno=1, end_col_offset=11), Constant(value=2, lineno=2, col_offset=4, end_lineno=2, end_col_offset=5)], lineno=1, col_offset=6, end_lineno=3, end_col_offset=1), slice=Name(id='c', ctx=Load(), lineno=3, col_offset=2, end_lineno=3, end_col_offset=3), ctx=Load(), lineno=1, col_offset=6, end_lineno=3, end_col_offset=4), conversion=-1, lineno=1, col_offset=4, end_lineno=3, end_col_offset=5)], lineno=1, col_offset=0, end_lineno=3, end_col_offset=8)",
    't"""{ {a: 1, # one\n b: 2 # two\n}[c]}"""': "TemplateStr(values=[Interpolation(value=Subscript(value=Dict(keys=[Name(id='a', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=8), Name(id='b', ctx=Load(), lineno=2, col_offset=1, end_lineno=2, end_col_offset=2)], values=[Constant(value=1, lineno=1, col_offset=10, end_lineno=1, end_col_offset=11), Constant(value=2, lineno=2, col_offset=4, end_lineno=2, end_col_offset=5)], lineno=1, col_offset=6, end_lineno=3, end_col_offset=1), slice=Name(id='c', ctx=Load(), lineno=3, col_offset=2, end_lineno=3, end_col_offset=3), ctx=Load(), lineno=1, col_offset=6, end_lineno=3, end_col_offset=4), str=' {a: 1, \\n b: 2 \\n}[c]', conversion=-1, lineno=1, col_offset=4, end_lineno=3, end_col_offset=5)], lineno=1, col_offset=0, end_lineno=3, end_col_offset=8)",
    'x = f"""a {b # 0\n}{ {a: 1, # one\n b: 2 # two\n}[c]}"""': "JoinedStr(values=[Constant(value='a ', lineno=1, col_offset=8, end_lineno=1, end_col_offset=10), FormattedValue(value=Name(id='b', ctx=Load(), lineno=1, col_offset=11, end_lineno=1, end_col_offset=12), conversion=-1, lineno=1, col_offset=10, end_lineno=2, end_col_offset=1), FormattedValue(value=Subscript(value=Dict(keys=[Name(id='a', ctx=Load(), lineno=2, col_offset=4, end_lineno=2, end_col_offset=5), Name(id='b', ctx=Load(), lineno=3, col_offset=1, end_lineno=3, end_col_offset=2)], values=[Constant(value=1, lineno=2, col_offset=7, end_lineno=2, end_col_offset=8), Constant(value=2, lineno=3, col_offset=4, end_lineno=3, end_col_offset=5)], lineno=2, col_offset=3, end_lineno=4, end_col_offset=1), slice=Name(id='c', ctx=Load(), lineno=4, col_offset=2, end_lineno=4, end_col_offset=3), ctx=Load(), lineno=2, col_offset=3, end_lineno=4, end_col_offset=4), conversion=-1, lineno=2, col_offset=1, end_lineno=4, end_col_offset=5)], lineno=1, col_offset=4, end_lineno=4, end_col_offset=8)",
    'f"""{f(a, # x\n  b=f"{c # y\n}")}"""': "JoinedStr(values=[FormattedValue(value=Call(func=Name(id='f', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), args=[Name(id='a', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=8)], keywords=[keyword(arg='b', value=JoinedStr(values=[FormattedValue(value=Name(id='c', ctx=Load(), lineno=2, col_offset=7, end_lineno=2, end_col_offset=8), conversion=-1, lineno=2, col_offset=6, end_lineno=3, end_col_offset=1)], lineno=2, col_offset=4, end_lineno=3, end_col_offset=2), lineno=2, col_offset=2, end_lineno=3, end_col_offset=2)], lineno=1, col_offset=5, end_lineno=3, end_col_offset=3), conversion=-1, lineno=1, col_offset=4, end_lineno=3, end_col_offset=4)], lineno=1, col_offset=0, end_lineno=3, end_col_offset=7)",
    't"""{f(a, # x\n  b=f"{c # y\n}")}"""': 'TemplateStr(values=[Interpolation(value=Call(func=Name(id=\'f\', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), args=[Name(id=\'a\', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=8)], keywords=[keyword(arg=\'b\', value=JoinedStr(values=[FormattedValue(value=Name(id=\'c\', ctx=Load(), lineno=2, col_offset=7, end_lineno=2, end_col_offset=8), conversion=-1, lineno=2, col_offset=6, end_lineno=3, end_col_offset=1)], lineno=2, col_offset=4, end_lineno=3, end_col_offset=2), lineno=2, col_offset=2, end_lineno=3, end_col_offset=2)], lineno=1, col_offset=5, end_lineno=3, end_col_offset=3), str=\'f(a, \\n  b=f"{c # y\\n}")\', conversion=-1, lineno=1, col_offset=4, end_lineno=3, end_col_offset=4)], lineno=1, col_offset=0, end_lineno=3, end_col_offset=7)',
    'x = f"""a {b # 0\n}{f(a, # x\n  b=f"{c # y\n}")}"""': "JoinedStr(values=[Constant(value='a ', lineno=1, col_offset=8, end_lineno=1, end_col_offset=10), FormattedValue(value=Name(id='b', ctx=Load(), lineno=1, col_offset=11, end_lineno=1, end_col_offset=12), conversion=-1, lineno=1, col_offset=10, end_lineno=2, end_col_offset=1), FormattedValue(value=Call(func=Name(id='f', ctx=Load(), lineno=2, col_offset=2, end_lineno=2, end_col_offset=3), args=[Name(id='a', ctx=Load(), lineno=2, col_offset=4, end_lineno=2, end_col_offset=5)], keywords=[keyword(arg='b', value=JoinedStr(values=[FormattedValue(value=Name(id='c', ctx=Load(), lineno=3, col_offset=7, end_lineno=3, end_col_offset=8), conversion=-1, lineno=3, col_offset=6, end_lineno=4, end_col_offset=1)], lineno=3, col_offset=4, end_lineno=4, end_col_offset=2), lineno=3, col_offset=2, end_lineno=4, end_col_offset=2)], lineno=2, col_offset=2, end_lineno=4, end_col_offset=3), conversion=-1, lineno=2, col_offset=1, end_lineno=4, end_col_offset=4)], lineno=1, col_offset=4, end_lineno=4, end_col_offset=7)",
    'f"""{[x # 1\n for x in y # 2\n if z # 3\n]}"""': "JoinedStr(values=[FormattedValue(value=ListComp(elt=Name(id='x', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7), generators=[comprehension(target=Name(id='x', ctx=Store(), lineno=2, col_offset=5, end_lineno=2, end_col_offset=6), iter=Name(id='y', ctx=Load(), lineno=2, col_offset=10, end_lineno=2, end_col_offset=11), ifs=[Name(id='z', ctx=Load(), lineno=3, col_offset=4, end_lineno=3, end_col_offset=5)], is_async=0)], lineno=1, col_offset=5, end_lineno=4, end_col_offset=1), conversion=-1, lineno=1, col_offset=4, end_lineno=4, end_col_offset=2)], lineno=1, col_offset=0, end_lineno=4, end_col_offset=5)",
    't"""{[x # 1\n for x in y # 2\n if z # 3\n]}"""': "TemplateStr(values=[Interpolation(value=ListComp(elt=Name(id='x', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7), generators=[comprehension(target=Name(id='x', ctx=Store(), lineno=2, col_offset=5, end_lineno=2, end_col_offset=6), iter=Name(id='y', ctx=Load(), lineno=2, col_offset=10, end_lineno=2, end_col_offset=11), ifs=[Name(id='z', ctx=Load(), lineno=3, col_offset=4, end_lineno=3, end_col_offset=5)], is_async=0)], lineno=1, col_offset=5, end_lineno=4, end_col_offset=1), str='[x \\n for x in y \\n if z \\n]', conversion=-1, lineno=1, col_offset=4, end_lineno=4, end_col_offset=2)], lineno=1, col_offset=0, end_lineno=4, end_col_offset=5)",
    'x = f"""a {b # 0\n}{[x # 1\n for x in y # 2\n if z # 3\n]}"""': "JoinedStr(values=[Constant(value='a ', lineno=1, col_offset=8, end_lineno=1, end_col_offset=10), FormattedValue(value=Name(id='b', ctx=Load(), lineno=1, col_offset=11, end_lineno=1, end_col_offset=12), conversion=-1, lineno=1, col_offset=10, end_lineno=2, end_col_offset=1), FormattedValue(value=ListComp(elt=Name(id='x', ctx=Load(), lineno=2, col_offset=3, end_lineno=2, end_col_offset=4), generators=[comprehension(target=Name(id='x', ctx=Store(), lineno=3, col_offset=5, end_lineno=3, end_col_offset=6), iter=Name(id='y', ctx=Load(), lineno=3, col_offset=10, end_lineno=3, end_col_offset=11), ifs=[Name(id='z', ctx=Load(), lineno=4, col_offset=4, end_lineno=4, end_col_offset=5)], is_async=0)], lineno=2, col_offset=2, end_lineno=5, end_col_offset=1), conversion=-1, lineno=2, col_offset=1, end_lineno=5, end_col_offset=2)], lineno=1, col_offset=4, end_lineno=5, end_col_offset=5)",
    'f"""{a # c\n b}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 2, 3, 'f"""{a # c'),
    't"""{a # c\n b}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 2, 3, 't"""{a # c'),
    'x = f"""a {b # 0\n}{a # c\n b}"""': ('invalid syntax. Perhaps you forgot a comma?', 2, 3, 3, 3, '}{a # c'),
    'f"""{a +# a comment\n b c}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 2, 5, 'f"""{a +# a comment'),
    't"""{a +# a comment\n b c}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 2, 5, 't"""{a +# a comment'),
    'x = f"""a {b # 0\n}{a +# a comment\n b c}"""': ('invalid syntax. Perhaps you forgot a comma?', 2, 3, 3, 5, '}{a +# a comment'),
    'f"""{a + # x\n b c=}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 2, 5, 'f"""{a + # x'),
    't"""{a + # x\n b c=}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 2, 5, 't"""{a + # x'),
    'x = f"""a {b # 0\n}{a + # x\n b c=}"""': ('invalid syntax. Perhaps you forgot a comma?', 2, 3, 3, 5, '}{a + # x'),
    'f"""{f(a, # x\n b=1, c)}"""': ('positional argument follows keyword argument', 2, 8, 2, 9, ' b=1, c)}"""\n'),
    't"""{f(a, # x\n b=1, c)}"""': ('positional argument follows keyword argument', 2, 8, 2, 9, ' b=1, c)}"""\n'),
    'x = f"""a {b # 0\n}{f(a, # x\n b=1, c)}"""': ('positional argument follows keyword argument', 3, 8, 3, 9, ' b=1, c)}"""\n'),
    'f"""{a # x\n!x:}"""': ("f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 2, 2, 2, 3, '!x:}"""\n'),
    't"""{a # x\n!x:}"""': ("t-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 2, 2, 2, 3, '!x:}"""\n'),
    'x = f"""a {b # 0\n}{a # x\n!x:}"""': ("f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 3, 2, 3, 3, '!x:}"""\n'),
    'f"""{a # x\n!r c}"""': ("f-string: expecting ':' or '}'", 2, 4, 2, 5, '!r c}"""\n'),
    't"""{a # x\n!r c}"""': ("t-string: expecting ':' or '}'", 2, 4, 2, 5, '!r c}"""\n'),
    'x = f"""a {b # 0\n}{a # x\n!r c}"""': ("f-string: expecting ':' or '}'", 3, 4, 3, 5, '!r c}"""\n'),
    'f"""{a # x\n$}"""': ("f-string: expecting '=', or '!', or ':', or '}'", 2, 1, 2, 2, '$}"""\n'),
    't"""{a # x\n$}"""': ("t-string: expecting '=', or '!', or ':', or '}'", 2, 1, 2, 2, '$}"""\n'),
    'x = f"""a {b # 0\n}{a # x\n$}"""': ("f-string: expecting '=', or '!', or ':', or '}'", 3, 1, 3, 2, '$}"""\n'),
    'f"""{# x\n}"""': ("f-string: valid expression required before '}'", 2, 1, 2, 2, '}"""\n'),
    't"""{# x\n}"""': ("t-string: valid expression required before '}'", 2, 1, 2, 2, '}"""\n'),
    'x = f"""a {b # 0\n}{# x\n}"""': ("f-string: valid expression required before '}'", 3, 1, 3, 2, '}"""\n'),
    'f"""{# x\n *}"""': ("f-string: expecting a valid expression after '{'", 2, 2, 2, 3, ' *}"""\n'),
    't"""{# x\n *}"""': ("t-string: expecting a valid expression after '{'", 2, 2, 2, 3, ' *}"""\n'),
    'x = f"""a {b # 0\n}{# x\n *}"""': ("f-string: expecting a valid expression after '{'", 3, 2, 3, 3, ' *}"""\n'),
    'f"""{a[1 # x\n}"""': ("closing parenthesis '}' does not match opening parenthesis '[' on line 1", 2, 1, 2, 1, '}"""'),
    't"""{a[1 # x\n}"""': ("closing parenthesis '}' does not match opening parenthesis '[' on line 1", 2, 1, 2, 1, '}"""'),
    'x = f"""a {b # 0\n}{a[1 # x\n}"""': ("closing parenthesis '}' does not match opening parenthesis '[' on line 2", 3, 1, 3, 1, '}"""'),
    'f"""{a:{b # x\n c}}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 9, 2, 3, 'f"""{a:{b # x'),
    't"""{a:{b # x\n c}}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 9, 2, 3, 't"""{a:{b # x'),
    'x = f"""a {b # 0\n}{a:{b # x\n c}}"""': ('invalid syntax. Perhaps you forgot a comma?', 2, 6, 3, 3, '}{a:{b # x'),
    'f"""{a # x\n + # y\n b.c d}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 3, 7, 'f"""{a # x'),
    't"""{a # x\n + # y\n b.c d}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 3, 7, 't"""{a # x'),
    'x = f"""a {b # 0\n}{a # x\n + # y\n b.c d}"""': ('invalid syntax. Perhaps you forgot a comma?', 2, 3, 4, 7, '}{a # x'),
    'f"""{(a = 1)}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{(a = 1)}"""\n'),
    'f"""{(a = 1)!r:>3}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{(a = 1)!r:>3}"""\n'),
    'f"""{(a = 1)=}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{(a = 1)=}"""\n'),
    't"""{(a = 1)}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 't"""{(a = 1)}"""\n'),
    'f"""{a:{(a = 1)}}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 10, 1, 15, 'f"""{a:{(a = 1)}}"""\n'),
    'f"""{[a = 1]}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{[a = 1]}"""\n'),
    'f"""{[a = 1]!r:>3}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{[a = 1]!r:>3}"""\n'),
    'f"""{[a = 1]=}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{[a = 1]=}"""\n'),
    't"""{[a = 1]}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 't"""{[a = 1]}"""\n'),
    'f"""{a:{[a = 1]}}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 10, 1, 15, 'f"""{a:{[a = 1]}}"""\n'),
    'f"""{f(a, (b = 1))}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 12, 1, 17, 'f"""{f(a, (b = 1))}"""\n'),
    'f"""{f(a, (b = 1))!r:>3}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 12, 1, 17, 'f"""{f(a, (b = 1))!r:>3}"""\n'),
    'f"""{f(a, (b = 1))=}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 12, 1, 17, 'f"""{f(a, (b = 1))=}"""\n'),
    't"""{f(a, (b = 1))}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 12, 1, 17, 't"""{f(a, (b = 1))}"""\n'),
    'f"""{a:{f(a, (b = 1))}}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 15, 1, 20, 'f"""{a:{f(a, (b = 1))}}"""\n'),
    'f"""{ {a = 1}}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 8, 1, 13, 'f"""{ {a = 1}}"""\n'),
    'f"""{ {a = 1}!r:>3}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 8, 1, 13, 'f"""{ {a = 1}!r:>3}"""\n'),
    'f"""{ {a = 1}=}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 8, 1, 13, 'f"""{ {a = 1}=}"""\n'),
    't"""{ {a = 1}}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 8, 1, 13, 't"""{ {a = 1}}"""\n'),
    'f"""{a:{ {a = 1}}}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 11, 1, 16, 'f"""{a:{ {a = 1}}}"""\n'),
    'f"""{x[a = 1]}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 8, 1, 13, 'f"""{x[a = 1]}"""\n'),
    'f"""{x[a = 1]!r:>3}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 8, 1, 13, 'f"""{x[a = 1]!r:>3}"""\n'),
    'f"""{x[a = 1]=}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 8, 1, 13, 'f"""{x[a = 1]=}"""\n'),
    't"""{x[a = 1]}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 8, 1, 13, 't"""{x[a = 1]}"""\n'),
    'f"""{a:{x[a = 1]}}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 11, 1, 16, 'f"""{a:{x[a = 1]}}"""\n'),
    'f"""{(a) = 1}"""': ("f-string: expecting '!', or ':', or '}'", 1, 12, 1, 13, 'f"""{(a) = 1}"""\n'),
    'f"""{(a) = 1!r:>3}"""': ("f-string: expecting '!', or ':', or '}'", 1, 12, 1, 13, 'f"""{(a) = 1!r:>3}"""\n'),
    'f"""{(a) = 1=}"""': ("f-string: expecting '!', or ':', or '}'", 1, 12, 1, 13, 'f"""{(a) = 1=}"""\n'),
    't"""{(a) = 1}"""': ("t-string: expecting '!', or ':', or '}'", 1, 12, 1, 13, 't"""{(a) = 1}"""\n'),
    'f"""{a:{(a) = 1}}"""': ("f-string: expecting '!', or ':', or '}'", 1, 15, 1, 16, 'f"""{a:{(a) = 1}}"""\n'),
    'f"""{(b)(a = 1)}"""': "JoinedStr(values=[FormattedValue(value=Call(func=Name(id='b', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7), keywords=[keyword(arg='a', value=Constant(value=1, lineno=1, col_offset=13, end_lineno=1, end_col_offset=14), lineno=1, col_offset=9, end_lineno=1, end_col_offset=14)], lineno=1, col_offset=5, end_lineno=1, end_col_offset=15), conversion=-1, lineno=1, col_offset=4, end_lineno=1, end_col_offset=16)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=19)",
    'f"""{(b)(a = 1)!r:>3}"""': "JoinedStr(values=[FormattedValue(value=Call(func=Name(id='b', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7), keywords=[keyword(arg='a', value=Constant(value=1, lineno=1, col_offset=13, end_lineno=1, end_col_offset=14), lineno=1, col_offset=9, end_lineno=1, end_col_offset=14)], lineno=1, col_offset=5, end_lineno=1, end_col_offset=15), conversion=114, format_spec=JoinedStr(values=[Constant(value='>3', lineno=1, col_offset=18, end_lineno=1, end_col_offset=20)], lineno=1, col_offset=17, end_lineno=1, end_col_offset=20), lineno=1, col_offset=4, end_lineno=1, end_col_offset=21)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=24)",
    'f"""{(b)(a = 1)=}"""': "JoinedStr(values=[Constant(value='(b)(a = 1)=', lineno=1, col_offset=5, end_lineno=1, end_col_offset=16), FormattedValue(value=Call(func=Name(id='b', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7), keywords=[keyword(arg='a', value=Constant(value=1, lineno=1, col_offset=13, end_lineno=1, end_col_offset=14), lineno=1, col_offset=9, end_lineno=1, end_col_offset=14)], lineno=1, col_offset=5, end_lineno=1, end_col_offset=15), conversion=114, lineno=1, col_offset=4, end_lineno=1, end_col_offset=17)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=20)",
    't"""{(b)(a = 1)}"""': "TemplateStr(values=[Interpolation(value=Call(func=Name(id='b', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7), keywords=[keyword(arg='a', value=Constant(value=1, lineno=1, col_offset=13, end_lineno=1, end_col_offset=14), lineno=1, col_offset=9, end_lineno=1, end_col_offset=14)], lineno=1, col_offset=5, end_lineno=1, end_col_offset=15), str='(b)(a = 1)', conversion=-1, lineno=1, col_offset=4, end_lineno=1, end_col_offset=16)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=19)",
    'f"""{a:{(b)(a = 1)}}"""': "JoinedStr(values=[FormattedValue(value=Name(id='a', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), conversion=-1, format_spec=JoinedStr(values=[FormattedValue(value=Call(func=Name(id='b', ctx=Load(), lineno=1, col_offset=9, end_lineno=1, end_col_offset=10), keywords=[keyword(arg='a', value=Constant(value=1, lineno=1, col_offset=16, end_lineno=1, end_col_offset=17), lineno=1, col_offset=12, end_lineno=1, end_col_offset=17)], lineno=1, col_offset=8, end_lineno=1, end_col_offset=18), conversion=-1, lineno=1, col_offset=7, end_lineno=1, end_col_offset=19)], lineno=1, col_offset=6, end_lineno=1, end_col_offset=19), lineno=1, col_offset=4, end_lineno=1, end_col_offset=20)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=23)",
    'f"""{(a := 1) = 2}"""': ("f-string: expecting '!', or ':', or '}'", 1, 17, 1, 18, 'f"""{(a := 1) = 2}"""\n'),
    'f"""{(a := 1) = 2!r:>3}"""': ("f-string: expecting '!', or ':', or '}'", 1, 17, 1, 18, 'f"""{(a := 1) = 2!r:>3}"""\n'),
    'f"""{(a := 1) = 2=}"""': ("f-string: expecting '!', or ':', or '}'", 1, 17, 1, 18, 'f"""{(a := 1) = 2=}"""\n'),
    't"""{(a := 1) = 2}"""': ("t-string: expecting '!', or ':', or '}'", 1, 17, 1, 18, 't"""{(a := 1) = 2}"""\n'),
    'f"""{a:{(a := 1) = 2}}"""': ("f-string: expecting '!', or ':', or '}'", 1, 20, 1, 21, 'f"""{a:{(a := 1) = 2}}"""\n'),
    'f"""{a = 1}"""': ("f-string: expecting '!', or ':', or '}'", 1, 10, 1, 11, 'f"""{a = 1}"""\n'),
    'f"""{a = 1!r:>3}"""': ("f-string: expecting '!', or ':', or '}'", 1, 10, 1, 11, 'f"""{a = 1!r:>3}"""\n'),
    'f"""{a = 1=}"""': ("f-string: expecting '!', or ':', or '}'", 1, 10, 1, 11, 'f"""{a = 1=}"""\n'),
    't"""{a = 1}"""': ("t-string: expecting '!', or ':', or '}'", 1, 10, 1, 11, 't"""{a = 1}"""\n'),
    'f"""{a:{a = 1}}"""': ("f-string: expecting '!', or ':', or '}'", 1, 13, 1, 14, 'f"""{a:{a = 1}}"""\n'),
    'f"""{(a = 1) b}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{(a = 1) b}"""\n'),
    'f"""{(a = 1) b!r:>3}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{(a = 1) b!r:>3}"""\n'),
    'f"""{(a = 1) b=}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{(a = 1) b=}"""\n'),
    't"""{(a = 1) b}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 't"""{(a = 1) b}"""\n'),
    'f"""{a:{(a = 1) b}}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 10, 1, 15, 'f"""{a:{(a = 1) b}}"""\n'),
    'f"""{(a.b = 1)}"""': ("cannot assign to attribute here. Maybe you meant '==' instead of '='?", 1, 7, 1, 10, 'f"""{(a.b = 1)}"""\n'),
    'f"""{(a.b = 1)!r:>3}"""': ("cannot assign to attribute here. Maybe you meant '==' instead of '='?", 1, 7, 1, 10, 'f"""{(a.b = 1)!r:>3}"""\n'),
    'f"""{(a.b = 1)=}"""': ("cannot assign to attribute here. Maybe you meant '==' instead of '='?", 1, 7, 1, 10, 'f"""{(a.b = 1)=}"""\n'),
    't"""{(a.b = 1)}"""': ("cannot assign to attribute here. Maybe you meant '==' instead of '='?", 1, 7, 1, 10, 't"""{(a.b = 1)}"""\n'),
    'f"""{a:{(a.b = 1)}}"""': ("cannot assign to attribute here. Maybe you meant '==' instead of '='?", 1, 10, 1, 13, 'f"""{a:{(a.b = 1)}}"""\n'),
    'f"""{((a = 1))}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 8, 1, 13, 'f"""{((a = 1))}"""\n'),
    'f"""{((a = 1))!r:>3}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 8, 1, 13, 'f"""{((a = 1))!r:>3}"""\n'),
    'f"""{((a = 1))=}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 8, 1, 13, 'f"""{((a = 1))=}"""\n'),
    't"""{((a = 1))}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 8, 1, 13, 't"""{((a = 1))}"""\n'),
    'f"""{a:{((a = 1))}}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 11, 1, 16, 'f"""{a:{((a = 1))}}"""\n'),
    'f"""{(\n a = 1)}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 2, 2, 2, 7, ' a = 1)}"""\n'),
    'f"""{(\n a = 1)!r:>3}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 2, 2, 2, 7, ' a = 1)!r:>3}"""\n'),
    'f"""{(\n a = 1)=}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 2, 2, 2, 7, ' a = 1)=}"""\n'),
    't"""{(\n a = 1)}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 2, 2, 2, 7, ' a = 1)}"""\n'),
    'f"""{a:{(\n a = 1)}}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 2, 2, 2, 7, ' a = 1)}}"""\n'),
    'f"""{(1, a = 2, 3)}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 10, 1, 15, 'f"""{(1, a = 2, 3)}"""\n'),
    'f"""{(1, a = 2, 3)!r:>3}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 10, 1, 15, 'f"""{(1, a = 2, 3)!r:>3}"""\n'),
    'f"""{(1, a = 2, 3)=}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 10, 1, 15, 'f"""{(1, a = 2, 3)=}"""\n'),
    't"""{(1, a = 2, 3)}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 10, 1, 15, 't"""{(1, a = 2, 3)}"""\n'),
    'f"""{a:{(1, a = 2, 3)}}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 13, 1, 18, 'f"""{a:{(1, a = 2, 3)}}"""\n'),
    'f"""{"(" a = 1}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 11, 'f"""{"(" a = 1}"""\n'),
    'f"""{"(" a = 1!r:>3}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 11, 'f"""{"(" a = 1!r:>3}"""\n'),
    'f"""{"(" a = 1=}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 11, 'f"""{"(" a = 1=}"""\n'),
    't"""{"(" a = 1}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 11, 't"""{"(" a = 1}"""\n'),
    'f"""{a:{"(" a = 1}}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 14, 'f"""{a:{"(" a = 1}}"""\n'),
    'f"""{(a = b c)}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{(a = b c)}"""\n'),
    'f"""{(a = b c)!r:>3}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{(a = b c)!r:>3}"""\n'),
    'f"""{(a = b c)=}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{(a = b c)=}"""\n'),
    't"""{(a = b c)}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 't"""{(a = b c)}"""\n'),
    'f"""{a:{(a = b c)}}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 10, 1, 15, 'f"""{a:{(a = b c)}}"""\n'),
    'f"""{(a = 1).b}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{(a = 1).b}"""\n'),
    'f"""{(a = 1).b!r:>3}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{(a = 1).b!r:>3}"""\n'),
    'f"""{(a = 1).b=}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{(a = 1).b=}"""\n'),
    't"""{(a = 1).b}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 't"""{(a = 1).b}"""\n'),
    'f"""{a:{(a = 1).b}}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 10, 1, 15, 'f"""{a:{(a = 1).b}}"""\n'),
    'f"""{(a b = 1)}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10, 'f"""{(a b = 1)}"""\n'),
    'f"""{(a b = 1)!r:>3}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10, 'f"""{(a b = 1)!r:>3}"""\n'),
    'f"""{(a b = 1)=}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10, 'f"""{(a b = 1)=}"""\n'),
    't"""{(a b = 1)}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 7, 1, 10, 't"""{(a b = 1)}"""\n'),
    'f"""{a:{(a b = 1)}}"""': ('invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13, 'f"""{a:{(a b = 1)}}"""\n'),
    'f"""{lambda: (a = 1)}"""': ('f-string: lambda expressions are not allowed without parentheses', 1, 6, 1, 13, 'f"""{lambda: (a = 1)}"""\n'),
    'f"""{lambda: (a = 1)!r:>3}"""': ('f-string: lambda expressions are not allowed without parentheses', 1, 6, 1, 13, 'f"""{lambda: (a = 1)!r:>3}"""\n'),
    'f"""{lambda: (a = 1)=}"""': ('f-string: lambda expressions are not allowed without parentheses', 1, 6, 1, 13, 'f"""{lambda: (a = 1)=}"""\n'),
    't"""{lambda: (a = 1)}"""': ('t-string: lambda expressions are not allowed without parentheses', 1, 6, 1, 13, 't"""{lambda: (a = 1)}"""\n'),
    'f"""{a:{lambda: (a = 1)}}"""': ('f-string: lambda expressions are not allowed without parentheses', 1, 9, 1, 16, 'f"""{a:{lambda: (a = 1)}}"""\n'),
    'f"""{(a = 1 if b)}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{(a = 1 if b)}"""\n'),
    'f"""{(a = 1 if b)!r:>3}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{(a = 1 if b)!r:>3}"""\n'),
    'f"""{(a = 1 if b)=}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 'f"""{(a = 1 if b)=}"""\n'),
    't"""{(a = 1 if b)}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 7, 1, 12, 't"""{(a = 1 if b)}"""\n'),
    'f"""{a:{(a = 1 if b)}}"""': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 10, 1, 15, 'f"""{a:{(a = 1 if b)}}"""\n'),
    'f"""{(a if b = 1 else c)}"""': ("expected 'else' after 'if' expression", 1, 7, 1, 13, 'f"""{(a if b = 1 else c)}"""\n'),
    'f"""{(a if b = 1 else c)!r:>3}"""': ("expected 'else' after 'if' expression", 1, 7, 1, 13, 'f"""{(a if b = 1 else c)!r:>3}"""\n'),
    'f"""{(a if b = 1 else c)=}"""': ("expected 'else' after 'if' expression", 1, 7, 1, 13, 'f"""{(a if b = 1 else c)=}"""\n'),
    't"""{(a if b = 1 else c)}"""': ("expected 'else' after 'if' expression", 1, 7, 1, 13, 't"""{(a if b = 1 else c)}"""\n'),
    'f"""{a:{(a if b = 1 else c)}}"""': ("expected 'else' after 'if' expression", 1, 10, 1, 16, 'f"""{a:{(a if b = 1 else c)}}"""\n'),
}


def mismatches():
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        for k, v in r.items():
            print('    %r: %r,' % (k, v))
        sys.exit(0)
    for k in EXPECTED:
        print('%-4s %r: %r' % ('OK' if r.get(k) == EXPECTED[k] else 'DIFF', k, r.get(k)))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-4s %s is not in EXPECTED' % ('DIFF', extra))

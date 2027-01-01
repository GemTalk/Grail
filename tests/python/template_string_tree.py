"""ast.parse of a t-string (PEP 750).

The tree has a TemplateStr with the literal text and an Interpolation per
field.  Grail answered the call it compiles a t-string to,
``__import__('string.templatelib', ...)._from_literal(...)``.

Run with --emit to print EXPECTED from CPython.
"""
import ast
import sys

r = {}

SOURCES = [
    "t''", "t'a'", "t'{x}'", "t'a{x}b'", "t'{x!r}'", "t'{x!s:>{w}}'", "t'{x:}'",
    "t'{x:.2f}'", "t'{ x }'", "t'{x=}'", "t'{x = }'", "t'{x = !s:>3}'", "t'{x=:3}'",
    "t'{{{x}}}'", "t'{x}{y}'", "t'a' t'b{x}'", "t'{x}' t'{y}'", "t'a{x}b' t'c{y}d'",
    "rt'\\n{x}'", "t'\\n{x}\\t'", "T'{x}'", "tr'{x}\\d'", "t'é{x}é'",
    "t'''a\n{x}\n  b'''", "t'''{\nx}'''", "t'{x, y}'", "t'{*x, y}'", "t'{[a for a in x]}'",
    "t'{(lambda: 1)}'", "t'{f(x, k=1)}'", "t'{t\"{x}\"}'", "t'{f\"{x}\"}'", "f'{t\"{x}\"}'",
    "t'{x:{y}{z}}'", "t'{x:a{y!r}b}'", "t'{\"s\"}'", "t'{d[\"k\"]}'", "t'{x!a}'",
    "f(t'{x}', t'b')", "[t'{x}', 1]", "t'{x}'.strings", "t'{yy.z}' + t'{1}'",
    "lambda: t'{x}'", "(t'a'\n  t'{x}')", "t'{x:%H:%M}'", "t'{await_}'", "t'{x if y else z}'",
]

for s in SOURCES:
    tree = ast.parse(s, mode='eval')
    r[s] = ast.dump(tree.body, include_attributes=True)
    r[s + ' unparsed'] = ast.unparse(tree)

# A tuple without parentheses of its own, in either kind of string.
for s in ["f'{x, y}'", "f'{x,}'", "f'{ x , y }'", "f'{x, y!r}'", "f'{x:{w, z}}'", "f'{(x, y)}'",
          "f'{(x), (y)}'", "f'''{\nx,\ny\n}'''", "f'é{x, y}'"]:
    r[s] = ast.dump(ast.parse(s).body[0].value, include_attributes=True)
r['names'] = [type(n).__name__ for n in ast.walk(ast.parse("t'a{x:{w}}'"))]

# A tree made into code answers the template the source does.
ns = {'x': 3, 'y': 'yy', 'w': 5, 'z': 'z'}


def shown(t):
    return (t.strings, [(i.value, i.expression, i.conversion, i.format_spec) for i in t.interpolations])


for s in ["t'a{x}b'", "t'{x!r:>{w}}'", "t'{x = }'", "t'a' t'{x}{y}'", "t''", "t'{ x }'"]:
    r['value of ' + s] = (shown(eval(s, ns)),
                          shown(eval(compile(ast.parse(s, mode='eval'), '<s>', 'eval'), ns)),
                          shown(eval(ast.unparse(ast.parse(s)), ns)))


class Rename(ast.NodeTransformer):
    def visit_Name(self, node):
        return ast.copy_location(ast.Name('y', node.ctx), node)

    def visit_Interpolation(self, node):
        self.generic_visit(node)
        node.str = 'renamed'
        return node


class Swap(ast.NodeTransformer):
    def visit_Name(self, node):
        return ast.copy_location(ast.Name('y', node.ctx), node)


for s in ["t'{x}'", "t'a{x!r:>{w}}b{z}'", "t'{[x for x in z]}'", "f'{t\"{x}\".strings}{x}'", "t'{t\"{x}\".strings}'",
          "t'{(x := 3)}'", "(t'{x}', x)", "t'{x}' + t'''\n{x}'''"]:
    r['swapped ' + s] = repr(eval(compile(Swap().visit(ast.parse(s, mode='eval')), '<s>', 'eval'), ns))
r['transformed'] = shown(eval(compile(Rename().visit(ast.parse("t'{x}'", mode='eval')), '<s>', 'eval'), ns))


def error(s, **kw):
    try:
        return ast.dump(ast.parse(s, **kw))
    except SyntaxError as e:
        return (e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset)


for s in ["t'{}'", "t'{x'", "t'{a b}'", "t'a' 'b'", "t'a' f'{x}'", "t'{x!z}'", "t'}'", "t'{x}' = 1",
          "del t'{x}'", "t'{x}': int", "for t'{x}' in y: pass", "f(t'{x}'=1)"]:
    r['error ' + s] = error(s)
r['older version'] = error("t'{x}'", feature_version=(3, 13))[0]

EXPECTED = {
    "t''": 'TemplateStr(lineno=1, col_offset=0, end_lineno=1, end_col_offset=3)',
    "t'' unparsed": "t''",
    "t'a'": "TemplateStr(values=[Constant(value='a', lineno=1, col_offset=2, end_lineno=1, end_col_offset=3)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=4)",
    "t'a' unparsed": "t'a'",
    "t'{x}'": "TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), str='x', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=5)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=6)",
    "t'{x}' unparsed": "t'{x}'",
    "t'a{x}b'": "TemplateStr(values=[Constant(value='a', lineno=1, col_offset=2, end_lineno=1, end_col_offset=3), Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=5), str='x', conversion=-1, lineno=1, col_offset=3, end_lineno=1, end_col_offset=6), Constant(value='b', lineno=1, col_offset=6, end_lineno=1, end_col_offset=7)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=8)",
    "t'a{x}b' unparsed": "t'a{x}b'",
    "t'{x!r}'": "TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), str='x', conversion=114, lineno=1, col_offset=2, end_lineno=1, end_col_offset=7)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=8)",
    "t'{x!r}' unparsed": "t'{x!r}'",
    "t'{x!s:>{w}}'": "TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), str='x', conversion=115, format_spec=JoinedStr(values=[Constant(value='>', lineno=1, col_offset=7, end_lineno=1, end_col_offset=8), FormattedValue(value=Name(id='w', ctx=Load(), lineno=1, col_offset=9, end_lineno=1, end_col_offset=10), conversion=-1, lineno=1, col_offset=8, end_lineno=1, end_col_offset=11)], lineno=1, col_offset=6, end_lineno=1, end_col_offset=11), lineno=1, col_offset=2, end_lineno=1, end_col_offset=12)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=13)",
    "t'{x!s:>{w}}' unparsed": "t'{x!s:>{w}}'",
    "t'{x:}'": "TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), str='x', conversion=-1, format_spec=JoinedStr(lineno=1, col_offset=4, end_lineno=1, end_col_offset=5), lineno=1, col_offset=2, end_lineno=1, end_col_offset=6)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=7)",
    "t'{x:}' unparsed": "t'{x:}'",
    "t'{x:.2f}'": "TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), str='x', conversion=-1, format_spec=JoinedStr(values=[Constant(value='.2f', lineno=1, col_offset=5, end_lineno=1, end_col_offset=8)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=8), lineno=1, col_offset=2, end_lineno=1, end_col_offset=9)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=10)",
    "t'{x:.2f}' unparsed": "t'{x:.2f}'",
    "t'{ x }'": "TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=5), str=' x ', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=7)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=8)",
    "t'{ x }' unparsed": "t'{ x }'",
    "t'{x=}'": "TemplateStr(values=[Constant(value='x=', lineno=1, col_offset=3, end_lineno=1, end_col_offset=5), Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), str='x', conversion=114, lineno=1, col_offset=2, end_lineno=1, end_col_offset=6)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=7)",
    "t'{x=}' unparsed": "t'x={x!r}'",
    "t'{x = }'": "TemplateStr(values=[Constant(value='x = ', lineno=1, col_offset=3, end_lineno=1, end_col_offset=7), Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), str='x ', conversion=114, lineno=1, col_offset=2, end_lineno=1, end_col_offset=8)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=9)",
    "t'{x = }' unparsed": "t'x = {x !r}'",
    "t'{x = !s:>3}'": "TemplateStr(values=[Constant(value='x = ', lineno=1, col_offset=3, end_lineno=1, end_col_offset=7), Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), str='x ', conversion=115, format_spec=JoinedStr(values=[Constant(value='>3', lineno=1, col_offset=10, end_lineno=1, end_col_offset=12)], lineno=1, col_offset=9, end_lineno=1, end_col_offset=12), lineno=1, col_offset=2, end_lineno=1, end_col_offset=13)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=14)",
    "t'{x = !s:>3}' unparsed": "t'x = {x !s:>3}'",
    "t'{x=:3}'": "TemplateStr(values=[Constant(value='x=', lineno=1, col_offset=3, end_lineno=1, end_col_offset=5), Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), str='x', conversion=-1, format_spec=JoinedStr(values=[Constant(value='3', lineno=1, col_offset=6, end_lineno=1, end_col_offset=7)], lineno=1, col_offset=5, end_lineno=1, end_col_offset=7), lineno=1, col_offset=2, end_lineno=1, end_col_offset=8)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=9)",
    "t'{x=:3}' unparsed": "t'x={x:3}'",
    "t'{{{x}}}'": "TemplateStr(values=[Constant(value='{', lineno=1, col_offset=2, end_lineno=1, end_col_offset=4), Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), str='x', conversion=-1, lineno=1, col_offset=4, end_lineno=1, end_col_offset=7), Constant(value='}', lineno=1, col_offset=7, end_lineno=1, end_col_offset=9)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=10)",
    "t'{{{x}}}' unparsed": "t'{{{x}}}'",
    "t'{x}{y}'": "TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), str='x', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=5), Interpolation(value=Name(id='y', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7), str='y', conversion=-1, lineno=1, col_offset=5, end_lineno=1, end_col_offset=8)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=9)",
    "t'{x}{y}' unparsed": "t'{x}{y}'",
    "t'a' t'b{x}'": "TemplateStr(values=[Constant(value='ab', lineno=1, col_offset=2, end_lineno=1, end_col_offset=8), Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=9, end_lineno=1, end_col_offset=10), str='x', conversion=-1, lineno=1, col_offset=8, end_lineno=1, end_col_offset=11)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=12)",
    "t'a' t'b{x}' unparsed": "t'ab{x}'",
    "t'{x}' t'{y}'": "TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), str='x', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=5), Interpolation(value=Name(id='y', ctx=Load(), lineno=1, col_offset=10, end_lineno=1, end_col_offset=11), str='y', conversion=-1, lineno=1, col_offset=9, end_lineno=1, end_col_offset=12)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=13)",
    "t'{x}' t'{y}' unparsed": "t'{x}{y}'",
    "t'a{x}b' t'c{y}d'": "TemplateStr(values=[Constant(value='a', lineno=1, col_offset=2, end_lineno=1, end_col_offset=3), Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=5), str='x', conversion=-1, lineno=1, col_offset=3, end_lineno=1, end_col_offset=6), Constant(value='bc', lineno=1, col_offset=6, end_lineno=1, end_col_offset=12), Interpolation(value=Name(id='y', ctx=Load(), lineno=1, col_offset=13, end_lineno=1, end_col_offset=14), str='y', conversion=-1, lineno=1, col_offset=12, end_lineno=1, end_col_offset=15), Constant(value='d', lineno=1, col_offset=15, end_lineno=1, end_col_offset=16)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=17)",
    "t'a{x}b' t'c{y}d' unparsed": "t'a{x}bc{y}d'",
    "rt'\\n{x}'": "TemplateStr(values=[Constant(value='\\\\n', lineno=1, col_offset=3, end_lineno=1, end_col_offset=5), Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7), str='x', conversion=-1, lineno=1, col_offset=5, end_lineno=1, end_col_offset=8)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=9)",
    "rt'\\n{x}' unparsed": "t'\\\\n{x}'",
    "t'\\n{x}\\t'": "TemplateStr(values=[Constant(value='\\n', lineno=1, col_offset=2, end_lineno=1, end_col_offset=4), Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), str='x', conversion=-1, lineno=1, col_offset=4, end_lineno=1, end_col_offset=7), Constant(value='\\t', lineno=1, col_offset=7, end_lineno=1, end_col_offset=9)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=10)",
    "t'\\n{x}\\t' unparsed": "t'\\n{x}\\t'",
    "T'{x}'": "TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), str='x', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=5)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=6)",
    "T'{x}' unparsed": "t'{x}'",
    "tr'{x}\\d'": "TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=5), str='x', conversion=-1, lineno=1, col_offset=3, end_lineno=1, end_col_offset=6), Constant(value='\\\\d', lineno=1, col_offset=6, end_lineno=1, end_col_offset=8)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=9)",
    "tr'{x}\\d' unparsed": "t'{x}\\\\d'",
    "t'é{x}é'": "TemplateStr(values=[Constant(value='é', lineno=1, col_offset=2, end_lineno=1, end_col_offset=4), Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), str='x', conversion=-1, lineno=1, col_offset=4, end_lineno=1, end_col_offset=7), Constant(value='é', lineno=1, col_offset=7, end_lineno=1, end_col_offset=9)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=10)",
    "t'é{x}é' unparsed": "t'é{x}é'",
    "t'''a\n{x}\n  b'''": "TemplateStr(values=[Constant(value='a\\n', lineno=1, col_offset=4, end_lineno=2, end_col_offset=0), Interpolation(value=Name(id='x', ctx=Load(), lineno=2, col_offset=1, end_lineno=2, end_col_offset=2), str='x', conversion=-1, lineno=2, col_offset=0, end_lineno=2, end_col_offset=3), Constant(value='\\n  b', lineno=2, col_offset=3, end_lineno=3, end_col_offset=3)], lineno=1, col_offset=0, end_lineno=3, end_col_offset=6)",
    "t'''a\n{x}\n  b''' unparsed": "t'a\\n{x}\\n  b'",
    "t'''{\nx}'''": "TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=2, col_offset=0, end_lineno=2, end_col_offset=1), str='\\nx', conversion=-1, lineno=1, col_offset=4, end_lineno=2, end_col_offset=2)], lineno=1, col_offset=0, end_lineno=2, end_col_offset=5)",
    "t'''{\nx}''' unparsed": 't"""{\nx}"""',
    "t'{x, y}'": "TemplateStr(values=[Interpolation(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), Name(id='y', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7)], ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=7), str='x, y', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=8)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=9)",
    "t'{x, y}' unparsed": "t'{x, y}'",
    "t'{*x, y}'": "TemplateStr(values=[Interpolation(value=Tuple(elts=[Starred(value=Name(id='x', ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=5), ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=5), Name(id='y', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=8)], ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=8), str='*x, y', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=9)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=10)",
    "t'{*x, y}' unparsed": "t'{*x, y}'",
    "t'{[a for a in x]}'": "TemplateStr(values=[Interpolation(value=ListComp(elt=Name(id='a', ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=5), generators=[comprehension(target=Name(id='a', ctx=Store(), lineno=1, col_offset=10, end_lineno=1, end_col_offset=11), iter=Name(id='x', ctx=Load(), lineno=1, col_offset=15, end_lineno=1, end_col_offset=16), is_async=0)], lineno=1, col_offset=3, end_lineno=1, end_col_offset=17), str='[a for a in x]', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=18)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=19)",
    "t'{[a for a in x]}' unparsed": "t'{[a for a in x]}'",
    "t'{(lambda: 1)}'": "TemplateStr(values=[Interpolation(value=Lambda(args=arguments(), body=Constant(value=1, lineno=1, col_offset=12, end_lineno=1, end_col_offset=13), lineno=1, col_offset=4, end_lineno=1, end_col_offset=13), str='(lambda: 1)', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=15)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=16)",
    "t'{(lambda: 1)}' unparsed": "t'{(lambda: 1)}'",
    "t'{f(x, k=1)}'": "TemplateStr(values=[Interpolation(value=Call(func=Name(id='f', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), args=[Name(id='x', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6)], keywords=[keyword(arg='k', value=Constant(value=1, lineno=1, col_offset=10, end_lineno=1, end_col_offset=11), lineno=1, col_offset=8, end_lineno=1, end_col_offset=11)], lineno=1, col_offset=3, end_lineno=1, end_col_offset=12), str='f(x, k=1)', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=13)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=14)",
    "t'{f(x, k=1)}' unparsed": "t'{f(x, k=1)}'",
    't\'{t"{x}"}\'': 'TemplateStr(values=[Interpolation(value=TemplateStr(values=[Interpolation(value=Name(id=\'x\', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7), str=\'x\', conversion=-1, lineno=1, col_offset=5, end_lineno=1, end_col_offset=8)], lineno=1, col_offset=3, end_lineno=1, end_col_offset=9), str=\'t"{x}"\', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=10)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=11)',
    't\'{t"{x}"}\' unparsed': 't\'{t"{x}"}\'',
    't\'{f"{x}"}\'': 'TemplateStr(values=[Interpolation(value=JoinedStr(values=[FormattedValue(value=Name(id=\'x\', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7), conversion=-1, lineno=1, col_offset=5, end_lineno=1, end_col_offset=8)], lineno=1, col_offset=3, end_lineno=1, end_col_offset=9), str=\'f"{x}"\', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=10)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=11)',
    't\'{f"{x}"}\' unparsed': 't\'{f"{x}"}\'',
    'f\'{t"{x}"}\'': "JoinedStr(values=[FormattedValue(value=TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7), str='x', conversion=-1, lineno=1, col_offset=5, end_lineno=1, end_col_offset=8)], lineno=1, col_offset=3, end_lineno=1, end_col_offset=9), conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=10)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=11)",
    'f\'{t"{x}"}\' unparsed': 'f"{t\'{x}\'}"',
    "t'{x:{y}{z}}'": "TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), str='x', conversion=-1, format_spec=JoinedStr(values=[FormattedValue(value=Name(id='y', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7), conversion=-1, lineno=1, col_offset=5, end_lineno=1, end_col_offset=8), FormattedValue(value=Name(id='z', ctx=Load(), lineno=1, col_offset=9, end_lineno=1, end_col_offset=10), conversion=-1, lineno=1, col_offset=8, end_lineno=1, end_col_offset=11)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=11), lineno=1, col_offset=2, end_lineno=1, end_col_offset=12)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=13)",
    "t'{x:{y}{z}}' unparsed": "t'{x:{y}{z}}'",
    "t'{x:a{y!r}b}'": "TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), str='x', conversion=-1, format_spec=JoinedStr(values=[Constant(value='a', lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), FormattedValue(value=Name(id='y', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=8), conversion=114, lineno=1, col_offset=6, end_lineno=1, end_col_offset=11), Constant(value='b', lineno=1, col_offset=11, end_lineno=1, end_col_offset=12)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=12), lineno=1, col_offset=2, end_lineno=1, end_col_offset=13)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=14)",
    "t'{x:a{y!r}b}' unparsed": "t'{x:a{y!r}b}'",
    't\'{"s"}\'': 'TemplateStr(values=[Interpolation(value=Constant(value=\'s\', lineno=1, col_offset=3, end_lineno=1, end_col_offset=6), str=\'"s"\', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=7)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=8)',
    't\'{"s"}\' unparsed': 't\'{"s"}\'',
    't\'{d["k"]}\'': 'TemplateStr(values=[Interpolation(value=Subscript(value=Name(id=\'d\', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), slice=Constant(value=\'k\', lineno=1, col_offset=5, end_lineno=1, end_col_offset=8), ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=9), str=\'d["k"]\', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=10)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=11)',
    't\'{d["k"]}\' unparsed': 't\'{d["k"]}\'',
    "t'{x!a}'": "TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), str='x', conversion=97, lineno=1, col_offset=2, end_lineno=1, end_col_offset=7)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=8)",
    "t'{x!a}' unparsed": "t'{x!a}'",
    "f(t'{x}', t'b')": "Call(func=Name(id='f', ctx=Load(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=1), args=[TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), str='x', conversion=-1, lineno=1, col_offset=4, end_lineno=1, end_col_offset=7)], lineno=1, col_offset=2, end_lineno=1, end_col_offset=8), TemplateStr(values=[Constant(value='b', lineno=1, col_offset=12, end_lineno=1, end_col_offset=13)], lineno=1, col_offset=10, end_lineno=1, end_col_offset=14)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=15)",
    "f(t'{x}', t'b') unparsed": "f(t'{x}', t'b')",
    "[t'{x}', 1]": "List(elts=[TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=5), str='x', conversion=-1, lineno=1, col_offset=3, end_lineno=1, end_col_offset=6)], lineno=1, col_offset=1, end_lineno=1, end_col_offset=7), Constant(value=1, lineno=1, col_offset=9, end_lineno=1, end_col_offset=10)], ctx=Load(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=11)",
    "[t'{x}', 1] unparsed": "[t'{x}', 1]",
    "t'{x}'.strings": "Attribute(value=TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), str='x', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=5)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=6), attr='strings', ctx=Load(), lineno=1, col_offset=0, end_lineno=1, end_col_offset=14)",
    "t'{x}'.strings unparsed": "t'{x}'.strings",
    "t'{yy.z}' + t'{1}'": "BinOp(left=TemplateStr(values=[Interpolation(value=Attribute(value=Name(id='yy', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=5), attr='z', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=7), str='yy.z', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=8)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=9), op=Add(), right=TemplateStr(values=[Interpolation(value=Constant(value=1, lineno=1, col_offset=15, end_lineno=1, end_col_offset=16), str='1', conversion=-1, lineno=1, col_offset=14, end_lineno=1, end_col_offset=17)], lineno=1, col_offset=12, end_lineno=1, end_col_offset=18), lineno=1, col_offset=0, end_lineno=1, end_col_offset=18)",
    "t'{yy.z}' + t'{1}' unparsed": "t'{yy.z}' + t'{1}'",
    "lambda: t'{x}'": "Lambda(args=arguments(), body=TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=11, end_lineno=1, end_col_offset=12), str='x', conversion=-1, lineno=1, col_offset=10, end_lineno=1, end_col_offset=13)], lineno=1, col_offset=8, end_lineno=1, end_col_offset=14), lineno=1, col_offset=0, end_lineno=1, end_col_offset=14)",
    "lambda: t'{x}' unparsed": "lambda: t'{x}'",
    "(t'a'\n  t'{x}')": "TemplateStr(values=[Constant(value='a', lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), Interpolation(value=Name(id='x', ctx=Load(), lineno=2, col_offset=5, end_lineno=2, end_col_offset=6), str='x', conversion=-1, lineno=2, col_offset=4, end_lineno=2, end_col_offset=7)], lineno=1, col_offset=1, end_lineno=2, end_col_offset=8)",
    "(t'a'\n  t'{x}') unparsed": "t'a{x}'",
    "t'{x:%H:%M}'": "TemplateStr(values=[Interpolation(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), str='x', conversion=-1, format_spec=JoinedStr(values=[Constant(value='%H:%M', lineno=1, col_offset=5, end_lineno=1, end_col_offset=10)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=10), lineno=1, col_offset=2, end_lineno=1, end_col_offset=11)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=12)",
    "t'{x:%H:%M}' unparsed": "t'{x:%H:%M}'",
    "t'{await_}'": "TemplateStr(values=[Interpolation(value=Name(id='await_', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=9), str='await_', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=10)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=11)",
    "t'{await_}' unparsed": "t'{await_}'",
    "t'{x if y else z}'": "TemplateStr(values=[Interpolation(value=IfExp(test=Name(id='y', ctx=Load(), lineno=1, col_offset=8, end_lineno=1, end_col_offset=9), body=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), orelse=Name(id='z', ctx=Load(), lineno=1, col_offset=15, end_lineno=1, end_col_offset=16), lineno=1, col_offset=3, end_lineno=1, end_col_offset=16), str='x if y else z', conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=17)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=18)",
    "t'{x if y else z}' unparsed": "t'{x if y else z}'",
    "f'{x, y}'": "JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), Name(id='y', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7)], ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=7), conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=8)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=9)",
    "f'{x,}'": "JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4)], ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=5), conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=6)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=7)",
    "f'{ x , y }'": "JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=5), Name(id='y', ctx=Load(), lineno=1, col_offset=8, end_lineno=1, end_col_offset=9)], ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=9), conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=11)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=12)",
    "f'{x, y!r}'": "JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), Name(id='y', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7)], ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=7), conversion=114, lineno=1, col_offset=2, end_lineno=1, end_col_offset=10)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=11)",
    "f'{x:{w, z}}'": "JoinedStr(values=[FormattedValue(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), conversion=-1, format_spec=JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id='w', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7), Name(id='z', ctx=Load(), lineno=1, col_offset=9, end_lineno=1, end_col_offset=10)], ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=10), conversion=-1, lineno=1, col_offset=5, end_lineno=1, end_col_offset=11)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=11), lineno=1, col_offset=2, end_lineno=1, end_col_offset=12)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=13)",
    "f'{(x, y)}'": "JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=5), Name(id='y', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=8)], ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=9), conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=10)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=11)",
    "f'{(x), (y)}'": "JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=5), Name(id='y', ctx=Load(), lineno=1, col_offset=9, end_lineno=1, end_col_offset=10)], ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=11), conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=12)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=13)",
    "f'''{\nx,\ny\n}'''": "JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=2, col_offset=0, end_lineno=2, end_col_offset=1), Name(id='y', ctx=Load(), lineno=3, col_offset=0, end_lineno=3, end_col_offset=1)], ctx=Load(), lineno=2, col_offset=0, end_lineno=3, end_col_offset=1), conversion=-1, lineno=1, col_offset=4, end_lineno=4, end_col_offset=1)], lineno=1, col_offset=0, end_lineno=4, end_col_offset=4)",
    "f'é{x, y}'": "JoinedStr(values=[Constant(value='é', lineno=1, col_offset=2, end_lineno=1, end_col_offset=4), FormattedValue(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), Name(id='y', ctx=Load(), lineno=1, col_offset=8, end_lineno=1, end_col_offset=9)], ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=9), conversion=-1, lineno=1, col_offset=4, end_lineno=1, end_col_offset=10)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=11)",
    'names': ['Module', 'Expr', 'TemplateStr', 'Constant', 'Interpolation', 'Name', 'JoinedStr', 'Load', 'FormattedValue', 'Name', 'Load'],
    "value of t'a{x}b'": ((('a', 'b'), [(3, 'x', None, '')]), (('a', 'b'), [(3, 'x', None, '')]), (('a', 'b'), [(3, 'x', None, '')])),
    "value of t'{x!r:>{w}}'": ((('', ''), [(3, 'x', 'r', '>5')]), (('', ''), [(3, 'x', 'r', '>5')]), (('', ''), [(3, 'x', 'r', '>5')])),
    "value of t'{x = }'": ((('x = ', ''), [(3, 'x ', 'r', '')]), (('x = ', ''), [(3, 'x ', 'r', '')]), (('x = ', ''), [(3, 'x ', 'r', '')])),
    "value of t'a' t'{x}{y}'": ((('a', '', ''), [(3, 'x', None, ''), ('yy', 'y', None, '')]), (('a', '', ''), [(3, 'x', None, ''), ('yy', 'y', None, '')]), (('a', '', ''), [(3, 'x', None, ''), ('yy', 'y', None, '')])),
    "value of t''": ((('',), []), (('',), []), (('',), [])),
    "value of t'{ x }'": ((('', ''), [(3, ' x ', None, '')]), (('', ''), [(3, ' x ', None, '')]), (('', ''), [(3, ' x ', None, '')])),
    "swapped t'{x}'": "Template(strings=('', ''), interpolations=(Interpolation('yy', 'x', None, ''),))",
    "swapped t'a{x!r:>{w}}b{z}'": "Template(strings=('a', 'b', ''), interpolations=(Interpolation('yy', 'x', 'r', '>yy'), Interpolation('yy', 'z', None, '')))",
    "swapped t'{[x for x in z]}'": "Template(strings=('', ''), interpolations=(Interpolation(['y', 'y'], '[x for x in z]', None, ''),))",
    'swapped f\'{t"{x}".strings}{x}\'': '"(\'\', \'\')yy"',
    'swapped t\'{t"{x}".strings}\'': 'Template(strings=(\'\', \'\'), interpolations=(Interpolation((\'\', \'\'), \'t"{x}".strings\', None, \'\'),))',
    "swapped t'{(x := 3)}'": "Template(strings=('', ''), interpolations=(Interpolation(3, '(x := 3)', None, ''),))",
    "swapped (t'{x}', x)": "(Template(strings=('', ''), interpolations=(Interpolation(3, 'x', None, ''),)), 3)",
    "swapped t'{x}' + t'''\n{x}'''": "Template(strings=('', '\\n', ''), interpolations=(Interpolation(3, 'x', None, ''), Interpolation(3, 'x', None, '')))",
    'transformed': (('', ''), [(3, 'renamed', None, '')]),
    "error t'{}'": ("t-string: valid expression required before '}'", 1, 4, 1, 5),
    "error t'{x'": ("t-string: expecting '}'", 1, 5, 1, 5),
    "error t'{a b}'": ('invalid syntax. Perhaps you forgot a comma?', 1, 4, 1, 7),
    "error t'a' 'b'": ('cannot mix t-string literals with string or bytes literals', 1, 1, 1, 9),
    "error t'a' f'{x}'": ('cannot mix t-string literals with string or bytes literals', 1, 1, 1, 12),
    "error t'{x!z}'": ("t-string: invalid conversion character 'z': expected 's', 'r', or 'a'", 1, 6, 1, 7),
    "error t'}'": ("t-string: single '}' is not allowed", 1, 3, 1, 3),
    "error t'{x}' = 1": ("cannot assign to t-string expression here. Maybe you meant '==' instead of '='?", 1, 1, 1, 7),
    "error del t'{x}'": ('cannot delete t-string expression', 1, 5, 1, 11),
    "error t'{x}': int": ('illegal target for annotation', 1, 1, 1, 7),
    "error for t'{x}' in y: pass": ('cannot assign to t-string expression', 1, 5, 1, 11),
    "error f(t'{x}'=1)": ('expression cannot contain assignment, perhaps you meant "=="?', 1, 3, 1, 10),
    'older version': 't-strings are only supported in Python 3.14 and greater',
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

"""Fixture: ast.parse places each part of an f-string where CPython does.

Grail's JoinedStr gave every Constant and FormattedValue in it the position of
the f-string's first token, so a tool that maps a part back to its source --
ast.get_source_segment, a linter's column, test_fstring's
test_ast_line_numbers_multiline_fstring -- landed on the opening quote.
CPython places a field at its braces, conversion and spec included; literal
text between its neighbours, merged across implicit concatenation (a plain
string's piece is its whole token, quotes included); the debug text of
``{x=}'' over the field's own source; and a format spec from its ``:'' to the
closing brace.

Two of CPython's f-string errors depend on order, which Grail's tokenizer
reached differently: an error inside an f-string nested in a field comes
before a bracket mismatch after it, and the 150th nested f-string is refused
with ``too many nested f-strings or t-strings''.  The last needs the stack
run_tests.sh gives a session: under ./grail's default stack the recursion
through 149 child parses runs out first (RecursionError).

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import ast

r = {}


def pos(node):
    return (type(node).__name__,
            node.value if isinstance(node, ast.Constant) else '',
            node.lineno, node.col_offset, node.end_lineno, node.end_col_offset)


def parts(node):
    out = [pos(node)]
    if isinstance(node, ast.JoinedStr):
        out.append([parts(v) for v in node.values])
    if isinstance(node, ast.FormattedValue):
        out.append(pos(node.value))
        if node.format_spec is not None:
            out.append(parts(node.format_spec))
    return out


SOURCES = [
    "f'a{x}b' 'c'", "'c' f'a{x}'", "f'{x}{y}'", "f'a{{b}}c{x}'", "f'{x:>{w}}'",
    "f'a\\n{x}'", "f'{x!r}'", "f'{x=}'", "f'{ x = }'", "f'{x:10}'",
    "f'''a\nb{x}\nc'''", "rf'a\\{x}'", "f'{x}' f'{y}'", "f''", "f'abc'",
    "f'a{x=}'", "f'a{x=}b'", "f'{x=!r:10}'", "f'{x=:{w}}'", "'q' f'{x=}'",
    "f'{x:}'", "f'{x!r:>10}'", "Rf'{x}a'", "f'{x}' 'a' 'b'", "'a' 'b' f'{x}'",
    "f'{x:{y}.{z}}'", "f'é{x}é'", "f'{\"a\"}'", "f'{x:%H:%M}'",
    "f'{x:{{}}>10}'", "f'''{\nx\n}'''", "(f'a'\n f'{x}')",
]
r['parts'] = [parts(ast.parse(s, mode='eval').body) for s in SOURCES]

# test_fstring test_ast_line_numbers_multiline_fstring (bpo-30465).
MULTILINE = """
a = 10
f'''
  {a
     *
       x()}
non-important content
'''
"""
r['multiline'] = parts(ast.parse(MULTILINE).body[1].value)


def error_of(source):
    try:
        eval(source)
    except SyntaxError as e:
        return ('SyntaxError', e.msg, e.offset)
    except BaseException as e:
        return (type(e).__name__, str(e))
    return 'no error'


r['errors'] = [error_of(s) for s in (
    "F'{[F'{:'}[F'{:'}]]]",
    "f'{F'{:'}{[}'",
    "f'{[F'{:'",
    "f'{(F\"{=}\")]}'",
    "f'{[f'{1}']]}'",
    "f'{[}'",
)]


def nested(n):
    source = '1+1'
    for _ in range(n):
        source = 'f"{' + source + '}"'
    return source


r['nesting'] = [error_of(nested(149)), error_of(nested(150))]

EXPECTED = {
    'parts': [   [   ('JoinedStr', '', 1, 0, 1, 12),
            [   [('Constant', 'a', 1, 2, 1, 3)],
                [('FormattedValue', '', 1, 3, 1, 6), ('Name', '', 1, 4, 1, 5)],
                [('Constant', 'bc', 1, 6, 1, 12)]]],
        [   ('JoinedStr', '', 1, 0, 1, 11),
            [   [('Constant', 'ca', 1, 0, 1, 7)],
                [('FormattedValue', '', 1, 7, 1, 10), ('Name', '', 1, 8, 1, 9)]]],
        [   ('JoinedStr', '', 1, 0, 1, 9),
            [   [('FormattedValue', '', 1, 2, 1, 5), ('Name', '', 1, 3, 1, 4)],
                [('FormattedValue', '', 1, 5, 1, 8), ('Name', '', 1, 6, 1, 7)]]],
        [   ('JoinedStr', '', 1, 0, 1, 13),
            [   [('Constant', 'a{b}c', 1, 2, 1, 9)],
                [('FormattedValue', '', 1, 9, 1, 12), ('Name', '', 1, 10, 1, 11)]]],
        [   ('JoinedStr', '', 1, 0, 1, 11),
            [   [   ('FormattedValue', '', 1, 2, 1, 10),
                    ('Name', '', 1, 3, 1, 4),
                    [   ('JoinedStr', '', 1, 4, 1, 9),
                        [   [('Constant', '>', 1, 5, 1, 6)],
                            [('FormattedValue', '', 1, 6, 1, 9), ('Name', '', 1, 7, 1, 8)]]]]]],
        [   ('JoinedStr', '', 1, 0, 1, 9),
            [   [('Constant', 'a\n', 1, 2, 1, 5)],
                [('FormattedValue', '', 1, 5, 1, 8), ('Name', '', 1, 6, 1, 7)]]],
        [   ('JoinedStr', '', 1, 0, 1, 8),
            [[('FormattedValue', '', 1, 2, 1, 7), ('Name', '', 1, 3, 1, 4)]]],
        [   ('JoinedStr', '', 1, 0, 1, 7),
            [   [('Constant', 'x=', 1, 3, 1, 5)],
                [('FormattedValue', '', 1, 2, 1, 6), ('Name', '', 1, 3, 1, 4)]]],
        [   ('JoinedStr', '', 1, 0, 1, 10),
            [   [('Constant', ' x = ', 1, 3, 1, 8)],
                [('FormattedValue', '', 1, 2, 1, 9), ('Name', '', 1, 4, 1, 5)]]],
        [   ('JoinedStr', '', 1, 0, 1, 9),
            [   [   ('FormattedValue', '', 1, 2, 1, 8),
                    ('Name', '', 1, 3, 1, 4),
                    [('JoinedStr', '', 1, 4, 1, 7), [[('Constant', '10', 1, 5, 1, 7)]]]]]],
        [   ('JoinedStr', '', 1, 0, 3, 4),
            [   [('Constant', 'a\nb', 1, 4, 2, 1)],
                [('FormattedValue', '', 2, 1, 2, 4), ('Name', '', 2, 2, 2, 3)],
                [('Constant', '\nc', 2, 4, 3, 1)]]],
        [   ('JoinedStr', '', 1, 0, 1, 9),
            [   [('Constant', 'a\\', 1, 3, 1, 5)],
                [('FormattedValue', '', 1, 5, 1, 8), ('Name', '', 1, 6, 1, 7)]]],
        [   ('JoinedStr', '', 1, 0, 1, 13),
            [   [('FormattedValue', '', 1, 2, 1, 5), ('Name', '', 1, 3, 1, 4)],
                [('FormattedValue', '', 1, 9, 1, 12), ('Name', '', 1, 10, 1, 11)]]],
        [('JoinedStr', '', 1, 0, 1, 3), []],
        [('JoinedStr', '', 1, 0, 1, 6), [[('Constant', 'abc', 1, 2, 1, 5)]]],
        [   ('JoinedStr', '', 1, 0, 1, 8),
            [   [('Constant', 'ax=', 1, 2, 1, 6)],
                [('FormattedValue', '', 1, 3, 1, 7), ('Name', '', 1, 4, 1, 5)]]],
        [   ('JoinedStr', '', 1, 0, 1, 9),
            [   [('Constant', 'ax=', 1, 2, 1, 6)],
                [('FormattedValue', '', 1, 3, 1, 7), ('Name', '', 1, 4, 1, 5)],
                [('Constant', 'b', 1, 7, 1, 8)]]],
        [   ('JoinedStr', '', 1, 0, 1, 12),
            [   [('Constant', 'x=', 1, 3, 1, 5)],
                [   ('FormattedValue', '', 1, 2, 1, 11),
                    ('Name', '', 1, 3, 1, 4),
                    [('JoinedStr', '', 1, 7, 1, 10), [[('Constant', '10', 1, 8, 1, 10)]]]]]],
        [   ('JoinedStr', '', 1, 0, 1, 11),
            [   [('Constant', 'x=', 1, 3, 1, 5)],
                [   ('FormattedValue', '', 1, 2, 1, 10),
                    ('Name', '', 1, 3, 1, 4),
                    [   ('JoinedStr', '', 1, 5, 1, 9),
                        [[('FormattedValue', '', 1, 6, 1, 9), ('Name', '', 1, 7, 1, 8)]]]]]],
        [   ('JoinedStr', '', 1, 0, 1, 11),
            [   [('Constant', 'qx=', 1, 0, 1, 9)],
                [('FormattedValue', '', 1, 6, 1, 10), ('Name', '', 1, 7, 1, 8)]]],
        [   ('JoinedStr', '', 1, 0, 1, 7),
            [   [   ('FormattedValue', '', 1, 2, 1, 6),
                    ('Name', '', 1, 3, 1, 4),
                    [('JoinedStr', '', 1, 4, 1, 5), []]]]],
        [   ('JoinedStr', '', 1, 0, 1, 12),
            [   [   ('FormattedValue', '', 1, 2, 1, 11),
                    ('Name', '', 1, 3, 1, 4),
                    [('JoinedStr', '', 1, 6, 1, 10), [[('Constant', '>10', 1, 7, 1, 10)]]]]]],
        [   ('JoinedStr', '', 1, 0, 1, 8),
            [   [('FormattedValue', '', 1, 3, 1, 6), ('Name', '', 1, 4, 1, 5)],
                [('Constant', 'a', 1, 6, 1, 7)]]],
        [   ('JoinedStr', '', 1, 0, 1, 14),
            [   [('FormattedValue', '', 1, 2, 1, 5), ('Name', '', 1, 3, 1, 4)],
                [('Constant', 'ab', 1, 7, 1, 14)]]],
        [   ('JoinedStr', '', 1, 0, 1, 14),
            [   [('Constant', 'ab', 1, 0, 1, 7)],
                [('FormattedValue', '', 1, 10, 1, 13), ('Name', '', 1, 11, 1, 12)]]],
        [   ('JoinedStr', '', 1, 0, 1, 14),
            [   [   ('FormattedValue', '', 1, 2, 1, 13),
                    ('Name', '', 1, 3, 1, 4),
                    [   ('JoinedStr', '', 1, 4, 1, 12),
                        [   [('FormattedValue', '', 1, 5, 1, 8), ('Name', '', 1, 6, 1, 7)],
                            [('Constant', '.', 1, 8, 1, 9)],
                            [('FormattedValue', '', 1, 9, 1, 12), ('Name', '', 1, 10, 1, 11)]]]]]],
        [   ('JoinedStr', '', 1, 0, 1, 10),
            [   [('Constant', 'é', 1, 2, 1, 4)],
                [('FormattedValue', '', 1, 4, 1, 7), ('Name', '', 1, 5, 1, 6)],
                [('Constant', 'é', 1, 7, 1, 9)]]],
        [   ('JoinedStr', '', 1, 0, 1, 8),
            [[('FormattedValue', '', 1, 2, 1, 7), ('Constant', 'a', 1, 3, 1, 6)]]],
        [   ('JoinedStr', '', 1, 0, 1, 12),
            [   [   ('FormattedValue', '', 1, 2, 1, 11),
                    ('Name', '', 1, 3, 1, 4),
                    [('JoinedStr', '', 1, 4, 1, 10), [[('Constant', '%H:%M', 1, 5, 1, 10)]]]]]],
        [   ('JoinedStr', '', 1, 0, 1, 14),
            [   [   ('FormattedValue', '', 1, 2, 1, 13),
                    ('Name', '', 1, 3, 1, 4),
                    [   ('JoinedStr', '', 1, 4, 1, 12),
                        [   [('FormattedValue', '', 1, 5, 1, 9), ('Dict', '', 1, 6, 1, 8)],
                            [('Constant', '>10', 1, 9, 1, 12)]]]]]],
        [   ('JoinedStr', '', 1, 0, 3, 4),
            [[('FormattedValue', '', 1, 4, 3, 1), ('Name', '', 2, 0, 2, 1)]]],
        [   ('JoinedStr', '', 1, 1, 2, 7),
            [   [('Constant', 'a', 1, 3, 1, 4)],
                [('FormattedValue', '', 2, 3, 2, 6), ('Name', '', 2, 4, 2, 5)]]]],
    'multiline': [   ('JoinedStr', '', 3, 0, 8, 3),
        [   [('Constant', '\n  ', 3, 4, 4, 2)],
            [('FormattedValue', '', 4, 2, 6, 11), ('BinOp', '', 4, 3, 6, 10)],
            [('Constant', '\nnon-important content\n', 6, 11, 8, 0)]]],
    'errors': [   ('SyntaxError', "f-string: valid expression required before ':'", 8),
        ('SyntaxError', "f-string: valid expression required before ':'", 7),
        ('SyntaxError', "f-string: valid expression required before ':'", 8),
        ('SyntaxError', "f-string: valid expression required before '='", 8),
        ('SyntaxError', "f-string: unmatched ']'", 12),
        ('SyntaxError', "closing parenthesis '}' does not match opening parenthesis '['", 5)],
    'nesting': ['no error', ('SyntaxError', 'too many nested f-strings or t-strings', 449)],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r[key]
        ok = actual == EXPECTED[key]
        print('%-5s %s' % ('OK' if ok else 'FAIL', key))
        if not ok:
            print('      actual   %r' % (actual,))
            print('      expected %r' % (EXPECTED[key],))
    print(SUMMARY)

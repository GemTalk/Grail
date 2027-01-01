"""Where a tuple stands that is the whole of an f-string or t-string field.

Without parentheses of its own it runs from its first item to its last token:
``f'{x, y}'`` has it at columns 3 to 7.  Grail placed it over the braces, 2 to
8, because it parses a field in parentheses (issue #4064).

Run with --emit to print EXPECTED from CPython.
"""
import ast
import sys

r = {}

for s in ["f'{x, y}'", "f'{x,}'", "f'{ x , y }'", "f'{x, y!r}'", "f'{x:{w, z}}'", "f'{(x, y)}'",
          "f'{(x), (y)}'", "f'''{\nx,\ny\n}'''", "f'é{x, y}'", "f'{*x, y}'", "f'{x, y=}'",
          "f'{(x,), y}{y, z}'"]:
    r[s] = ast.dump(ast.parse(s).body[0].value, include_attributes=True)

EXPECTED = {
    "f'{x, y}'": "JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), Name(id='y', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7)], ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=7), conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=8)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=9)",
    "f'{x,}'": "JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4)], ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=5), conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=6)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=7)",
    "f'{ x , y }'": "JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=5), Name(id='y', ctx=Load(), lineno=1, col_offset=8, end_lineno=1, end_col_offset=9)], ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=9), conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=11)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=12)",
    "f'{x, y!r}'": "JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), Name(id='y', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7)], ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=7), conversion=114, lineno=1, col_offset=2, end_lineno=1, end_col_offset=10)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=11)",
    "f'{x:{w, z}}'": "JoinedStr(values=[FormattedValue(value=Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), conversion=-1, format_spec=JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id='w', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7), Name(id='z', ctx=Load(), lineno=1, col_offset=9, end_lineno=1, end_col_offset=10)], ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=10), conversion=-1, lineno=1, col_offset=5, end_lineno=1, end_col_offset=11)], lineno=1, col_offset=4, end_lineno=1, end_col_offset=11), lineno=1, col_offset=2, end_lineno=1, end_col_offset=12)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=13)",
    "f'{(x, y)}'": "JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=5), Name(id='y', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=8)], ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=9), conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=10)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=11)",
    "f'{(x), (y)}'": "JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=5), Name(id='y', ctx=Load(), lineno=1, col_offset=9, end_lineno=1, end_col_offset=10)], ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=11), conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=12)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=13)",
    "f'''{\nx,\ny\n}'''": "JoinedStr(values=[FormattedValue(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=2, col_offset=0, end_lineno=2, end_col_offset=1), Name(id='y', ctx=Load(), lineno=3, col_offset=0, end_lineno=3, end_col_offset=1)], ctx=Load(), lineno=2, col_offset=0, end_lineno=3, end_col_offset=1), conversion=-1, lineno=1, col_offset=4, end_lineno=4, end_col_offset=1)], lineno=1, col_offset=0, end_lineno=4, end_col_offset=4)",
    "f'é{x, y}'": "JoinedStr(values=[Constant(value='é', lineno=1, col_offset=2, end_lineno=1, end_col_offset=4), FormattedValue(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=6), Name(id='y', ctx=Load(), lineno=1, col_offset=8, end_lineno=1, end_col_offset=9)], ctx=Load(), lineno=1, col_offset=5, end_lineno=1, end_col_offset=9), conversion=-1, lineno=1, col_offset=4, end_lineno=1, end_col_offset=10)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=11)",
    "f'{*x, y}'": "JoinedStr(values=[FormattedValue(value=Tuple(elts=[Starred(value=Name(id='x', ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=5), ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=5), Name(id='y', ctx=Load(), lineno=1, col_offset=7, end_lineno=1, end_col_offset=8)], ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=8), conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=9)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=10)",
    "f'{x, y=}'": "JoinedStr(values=[Constant(value='x, y=', lineno=1, col_offset=3, end_lineno=1, end_col_offset=8), FormattedValue(value=Tuple(elts=[Name(id='x', ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=4), Name(id='y', ctx=Load(), lineno=1, col_offset=6, end_lineno=1, end_col_offset=7)], ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=7), conversion=114, lineno=1, col_offset=2, end_lineno=1, end_col_offset=9)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=10)",
    "f'{(x,), y}{y, z}'": "JoinedStr(values=[FormattedValue(value=Tuple(elts=[Tuple(elts=[Name(id='x', ctx=Load(), lineno=1, col_offset=4, end_lineno=1, end_col_offset=5)], ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=7), Name(id='y', ctx=Load(), lineno=1, col_offset=9, end_lineno=1, end_col_offset=10)], ctx=Load(), lineno=1, col_offset=3, end_lineno=1, end_col_offset=10), conversion=-1, lineno=1, col_offset=2, end_lineno=1, end_col_offset=11), FormattedValue(value=Tuple(elts=[Name(id='y', ctx=Load(), lineno=1, col_offset=12, end_lineno=1, end_col_offset=13), Name(id='z', ctx=Load(), lineno=1, col_offset=15, end_lineno=1, end_col_offset=16)], ctx=Load(), lineno=1, col_offset=12, end_lineno=1, end_col_offset=16), conversion=-1, lineno=1, col_offset=11, end_lineno=1, end_col_offset=17)], lineno=1, col_offset=0, end_lineno=1, end_col_offset=18)",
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

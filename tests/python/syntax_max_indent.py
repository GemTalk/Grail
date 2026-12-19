"""Indentation deeper than 99 levels is an IndentationError, as in CPython.

CPython's lexer keeps at most 100 indentation levels, the base one included
(MAXINDENT in Parser/lexer/state.h).  The line that would make a hundredth is
"too many levels of indentation", located at the start of that line with
end_offset 0.  Grail kept indenting, so compile() accepted source CPython
refuses (test_tokenize's CTokenizeTest.test_max_indent).

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import ast
import sys


def nested(levels, unit='  ', header='if True:'):
    source = ''.join(unit * x + header + '\n' for x in range(levels))
    return source + unit * levels + 'pass\n'


def outcome(fn):
    try:
        fn()
        return 'ok'
    except SyntaxError as e:
        # The line's text as (indentation width, the rest).
        text = e.text
        if text is not None:
            text = (len(text) - len(text.lstrip()), text.lstrip())
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.end_lineno,
                e.end_offset, text)


def compiles(source):
    return outcome(lambda: compile(source, '<string>', 'exec'))


def _results():
    r = {}
    r['99 levels compile'] = compiles(nested(99))
    r['100 levels'] = compiles(nested(100))
    r['100 levels of tabs'] = compiles(nested(100, unit='\t'))
    r['150 levels: the first line too deep'] = compiles(nested(150))
    r['100 levels of def'] = compiles(nested(100, header='def f():'))
    r['ast.parse'] = outcome(lambda: ast.parse(nested(100)))
    # The limit is on depth: dedenting gives levels back.
    r['99 levels, back to 0, 99 again'] = compiles(nested(99) + nested(99))
    # The lexer reads in order, so an earlier indentation error wins.
    r['an earlier unindent mismatch wins'] = compiles(
        'if x:\n    a\n  b\n' + nested(100))
    return r


EXPECTED = {
    '99 levels compile': 'ok',
    '100 levels': ('IndentationError', 'too many levels of indentation', 101, 1, 101, 0, (200, 'pass\n')),
    '100 levels of tabs': ('IndentationError', 'too many levels of indentation', 101, 1, 101, 0, (100, 'pass\n')),
    '150 levels: the first line too deep': ('IndentationError', 'too many levels of indentation', 101, 1, 101, 0, (200, 'if True:\n')),
    '100 levels of def': ('IndentationError', 'too many levels of indentation', 101, 1, 101, 0, (200, 'pass\n')),
    'ast.parse': ('IndentationError', 'too many levels of indentation', 101, 1, 101, 0, (200, 'pass\n')),
    '99 levels, back to 0, 99 again': 'ok',
    'an earlier unindent mismatch wins': ('IndentationError', 'unindent does not match any outer indentation level', 3, 4, 3, -1, (2, 'b\n')),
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

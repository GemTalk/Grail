"""tokenize produces CPython's tokens: CPython's tokenize.py over _tokenize.py.

CPython 3.14's tokenize.py gets its tokens from the C module _tokenize
(``TokenizerIter``).  Grail had a 120-line tokenize stand-in with only open(),
detect_encoding() and TokenError, and no token module at all.  tokenize.py and
token.py are now CPython's, and _tokenize.py is that C module rewritten in
Python, following the C lexer: comments and NL tokens, INDENT/DEDENT, PEP 701
f-string and t-string tokens, columns counted in characters, and the C
lexer's errors.

Each check tokenizes one short source and compares (type name, string, start,
end) for every token, or the error raised.  Every EXPECTED value was produced
by running this file under CPython 3.14.10 (``--emit``), whose _tokenize is
the C module, not written by hand.
"""

import io
import sys
import tokenize


def call(fn):
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def toks(source):
    return [(tokenize.tok_name[t.type], t.string, t.start, t.end)
            for t in tokenize.generate_tokens(io.StringIO(source).readline)]


def btoks(data):
    return [(tokenize.tok_name[t.type], t.string, t.start, t.end)
            for t in tokenize.tokenize(io.BytesIO(data).readline)]


def exact(source):
    return [tokenize.tok_name[t.exact_type]
            for t in tokenize.generate_tokens(io.StringIO(source).readline)]


def c_toks(source):
    # Without extra_tokens: no COMMENT or NL, and operators keep their
    # exact types.
    return [(tokenize.tok_name[t.type], t.string, t.start, t.end)
            for t in tokenize._generate_tokens_from_c_tokenizer(
                io.StringIO(source).readline)]


def nanny(source):
    import tabnanny
    try:
        tabnanny.process_tokens(
            tokenize.generate_tokens(io.StringIO(source).readline))
    except tabnanny.NannyNag as e:
        return ('NannyNag', e.get_lineno(), e.get_msg())
    return 'clean'


ROUND_TRIP = (
    'def f(a, *, b=1):\n'
    '    """doc"""\n'
    '    # comment\n'
    "    return f'{a!r:>{b}}' + \\\n"
    '        [x for x in range(3)]\n'
)


def _results():
    r = {}
    r['simple'] = call(lambda: toks('x = 1\n'))
    r['comment, NL, tab indent'] = call(lambda: toks('if x:\n\t# c\n\ty = 2\n'))
    r['f-string: conversion, nested spec, {{ }}, ='] = call(
        lambda: toks("f'{a!r:>{w}} {{b}} {c=}'\n"))
    r['t-string'] = call(lambda: toks("t'{x}y'\n"))
    r['triple-quoted over two lines'] = call(lambda: toks('s = """a\nb"""\n'))
    r['backslash continuation'] = call(lambda: toks('x = 1 + \\\n    2\n'))
    r['non-ASCII: columns in characters'] = call(lambda: toks("caf\u00e9 = 'na\u00efve'\n"))
    r['non-ASCII: the line'] = call(lambda: [
        t.line for t in tokenize.generate_tokens(
            io.StringIO("caf\u00e9 = 1\n").readline)][:1])
    r['CRLF'] = call(lambda: toks('x = 1\r\ny = 2\r\n'))
    r['no final newline'] = call(lambda: toks('x = 1'))
    r['numbers'] = call(lambda: toks('0x_ff 1_000.5e-3j 0o17 0b1 1.\n'))
    r['operators, exact types'] = call(
        lambda: exact('a <<= b ** c // d -> e := f ... @= != g\n'))
    r['<> is two tokens'] = call(lambda: exact('a <> b\n'))
    r['async and await are names'] = call(
        lambda: toks('async def f():\n    await x\n'))
    r['dedent to column 0 at EOF'] = call(lambda: toks('if a:\n  if b:\n    c\n'))
    r['without extra tokens'] = call(lambda: c_toks('x = (1 + 2)  # c\n\ny\n'))
    r['error: unterminated string'] = call(lambda: toks("'abc\n"))
    r['error: unindent does not match'] = call(lambda: toks('if x:\n    a\n  b\n'))
    r['error: mismatched bracket'] = call(lambda: c_toks('x = (1, 2]\n'))
    r['error: EOF in multi-line statement'] = call(lambda: toks('x = (1,\n'))
    r['error: invalid character'] = call(lambda: c_toks('a = \u20ac\n'))
    r['error: invalid decimal literal'] = call(lambda: c_toks('1_a\n'))
    r['bytes: coding cookie'] = call(
        lambda: btoks(b"# -*- coding: latin-1 -*-\nx = '\xe9'\n"))
    r['bytes: BOM'] = call(lambda: btoks(b'\xef\xbb\xbfx = 1\n'))
    r['untokenize round trip'] = call(lambda: tokenize.untokenize(
        tokenize.generate_tokens(io.StringIO(ROUND_TRIP).readline)) == ROUND_TRIP)
    r['tabnanny: consistent'] = call(lambda: nanny('if x:\n\ty = 1\n'))
    r['tabnanny: ambiguous tabs'] = call(
        lambda: nanny('if x:\n        a = 1\n\tb = 2\n'))
    return r


EXPECTED = {
    'simple': [('NAME', 'x', (1, 0), (1, 1)), ('OP', '=', (1, 2), (1, 3)), ('NUMBER', '1', (1, 4), (1, 5)), ('NEWLINE', '\n', (1, 5), (1, 6)), ('ENDMARKER', '', (2, 0), (2, 0))],
    'comment, NL, tab indent': [('NAME', 'if', (1, 0), (1, 2)), ('NAME', 'x', (1, 3), (1, 4)), ('OP', ':', (1, 4), (1, 5)), ('NEWLINE', '\n', (1, 5), (1, 6)), ('COMMENT', '# c', (2, 1), (2, 4)), ('NL', '\n', (2, 4), (2, 5)), ('INDENT', '\t', (3, 0), (3, 1)), ('NAME', 'y', (3, 1), (3, 2)), ('OP', '=', (3, 3), (3, 4)), ('NUMBER', '2', (3, 5), (3, 6)), ('NEWLINE', '\n', (3, 6), (3, 7)), ('DEDENT', '', (4, 0), (4, 0)), ('ENDMARKER', '', (4, 0), (4, 0))],
    'f-string: conversion, nested spec, {{ }}, =': [('FSTRING_START', "f'", (1, 0), (1, 2)), ('OP', '{', (1, 2), (1, 3)), ('NAME', 'a', (1, 3), (1, 4)), ('OP', '!', (1, 4), (1, 5)), ('NAME', 'r', (1, 5), (1, 6)), ('OP', ':', (1, 6), (1, 7)), ('FSTRING_MIDDLE', '>', (1, 7), (1, 8)), ('OP', '{', (1, 8), (1, 9)), ('NAME', 'w', (1, 9), (1, 10)), ('OP', '}', (1, 10), (1, 11)), ('FSTRING_MIDDLE', '', (1, 11), (1, 11)), ('OP', '}', (1, 11), (1, 12)), ('FSTRING_MIDDLE', ' {', (1, 12), (1, 14)), ('FSTRING_MIDDLE', 'b}', (1, 15), (1, 17)), ('FSTRING_MIDDLE', ' ', (1, 18), (1, 19)), ('OP', '{', (1, 19), (1, 20)), ('NAME', 'c', (1, 20), (1, 21)), ('OP', '=', (1, 21), (1, 22)), ('OP', '}', (1, 22), (1, 23)), ('FSTRING_END', "'", (1, 23), (1, 24)), ('NEWLINE', '\n', (1, 24), (1, 25)), ('ENDMARKER', '', (2, 0), (2, 0))],
    't-string': [('TSTRING_START', "t'", (1, 0), (1, 2)), ('OP', '{', (1, 2), (1, 3)), ('NAME', 'x', (1, 3), (1, 4)), ('OP', '}', (1, 4), (1, 5)), ('TSTRING_MIDDLE', 'y', (1, 5), (1, 6)), ('TSTRING_END', "'", (1, 6), (1, 7)), ('NEWLINE', '\n', (1, 7), (1, 8)), ('ENDMARKER', '', (2, 0), (2, 0))],
    'triple-quoted over two lines': [('NAME', 's', (1, 0), (1, 1)), ('OP', '=', (1, 2), (1, 3)), ('STRING', '"""a\nb"""', (1, 4), (2, 4)), ('NEWLINE', '\n', (2, 4), (2, 5)), ('ENDMARKER', '', (3, 0), (3, 0))],
    'backslash continuation': [('NAME', 'x', (1, 0), (1, 1)), ('OP', '=', (1, 2), (1, 3)), ('NUMBER', '1', (1, 4), (1, 5)), ('OP', '+', (1, 6), (1, 7)), ('NUMBER', '2', (2, 4), (2, 5)), ('NEWLINE', '\n', (2, 5), (2, 6)), ('ENDMARKER', '', (3, 0), (3, 0))],
    'non-ASCII: columns in characters': [('NAME', 'café', (1, 0), (1, 4)), ('OP', '=', (1, 5), (1, 6)), ('STRING', "'naïve'", (1, 7), (1, 14)), ('NEWLINE', '\n', (1, 14), (1, 15)), ('ENDMARKER', '', (2, 0), (2, 0))],
    'non-ASCII: the line': ['café = 1\n'],
    'CRLF': [('NAME', 'x', (1, 0), (1, 1)), ('OP', '=', (1, 2), (1, 3)), ('NUMBER', '1', (1, 4), (1, 5)), ('NEWLINE', '\r\n', (1, 5), (1, 7)), ('NAME', 'y', (2, 0), (2, 1)), ('OP', '=', (2, 2), (2, 3)), ('NUMBER', '2', (2, 4), (2, 5)), ('NEWLINE', '\r\n', (2, 5), (2, 7)), ('ENDMARKER', '', (3, 0), (3, 0))],
    'no final newline': [('NAME', 'x', (1, 0), (1, 1)), ('OP', '=', (1, 2), (1, 3)), ('NUMBER', '1', (1, 4), (1, 5)), ('NEWLINE', '', (1, 5), (1, 6)), ('ENDMARKER', '', (2, 0), (2, 0))],
    'numbers': [('NUMBER', '0x_ff', (1, 0), (1, 5)), ('NUMBER', '1_000.5e-3j', (1, 6), (1, 17)), ('NUMBER', '0o17', (1, 18), (1, 22)), ('NUMBER', '0b1', (1, 23), (1, 26)), ('NUMBER', '1.', (1, 27), (1, 29)), ('NEWLINE', '\n', (1, 29), (1, 30)), ('ENDMARKER', '', (2, 0), (2, 0))],
    'operators, exact types': ['NAME', 'LEFTSHIFTEQUAL', 'NAME', 'DOUBLESTAR', 'NAME', 'DOUBLESLASH', 'NAME', 'RARROW', 'NAME', 'COLONEQUAL', 'NAME', 'ELLIPSIS', 'ATEQUAL', 'NOTEQUAL', 'NAME', 'NEWLINE', 'ENDMARKER'],
    '<> is two tokens': ['NAME', 'LESS', 'GREATER', 'NAME', 'NEWLINE', 'ENDMARKER'],
    'async and await are names': [('NAME', 'async', (1, 0), (1, 5)), ('NAME', 'def', (1, 6), (1, 9)), ('NAME', 'f', (1, 10), (1, 11)), ('OP', '(', (1, 11), (1, 12)), ('OP', ')', (1, 12), (1, 13)), ('OP', ':', (1, 13), (1, 14)), ('NEWLINE', '\n', (1, 14), (1, 15)), ('INDENT', '    ', (2, 0), (2, 4)), ('NAME', 'await', (2, 4), (2, 9)), ('NAME', 'x', (2, 10), (2, 11)), ('NEWLINE', '\n', (2, 11), (2, 12)), ('DEDENT', '', (3, 0), (3, 0)), ('ENDMARKER', '', (3, 0), (3, 0))],
    'dedent to column 0 at EOF': [('NAME', 'if', (1, 0), (1, 2)), ('NAME', 'a', (1, 3), (1, 4)), ('OP', ':', (1, 4), (1, 5)), ('NEWLINE', '\n', (1, 5), (1, 6)), ('INDENT', '  ', (2, 0), (2, 2)), ('NAME', 'if', (2, 2), (2, 4)), ('NAME', 'b', (2, 5), (2, 6)), ('OP', ':', (2, 6), (2, 7)), ('NEWLINE', '\n', (2, 7), (2, 8)), ('INDENT', '    ', (3, 0), (3, 4)), ('NAME', 'c', (3, 4), (3, 5)), ('NEWLINE', '\n', (3, 5), (3, 6)), ('DEDENT', '', (4, 0), (4, 0)), ('DEDENT', '', (4, 0), (4, 0)), ('ENDMARKER', '', (4, 0), (4, 0))],
    'without extra tokens': [('NAME', 'x', (1, 0), (1, 1)), ('EQUAL', '=', (1, 2), (1, 3)), ('LPAR', '(', (1, 4), (1, 5)), ('NUMBER', '1', (1, 5), (1, 6)), ('PLUS', '+', (1, 7), (1, 8)), ('NUMBER', '2', (1, 9), (1, 10)), ('RPAR', ')', (1, 10), (1, 11)), ('NEWLINE', '# c', (1, 13), (1, 16)), ('NAME', 'y', (3, 0), (3, 1)), ('NEWLINE', '', (3, 1), (3, 1)), ('ENDMARKER', '', (3, -1), (3, -1))],
    'error: unterminated string': "TokenError: ('unterminated string literal (detected at line 1)', (1, 1))",
    'error: unindent does not match': 'IndentationError: unindent does not match any outer indentation level (<string>, line 3)',
    'error: mismatched bracket': 'TokenError: ("closing parenthesis \']\' does not match opening parenthesis \'(\'", (1, 10))',
    'error: EOF in multi-line statement': "TokenError: ('unexpected EOF in multi-line statement', (1, 0))",
    'error: invalid character': 'TokenError: ("invalid character \'€\' (U+20AC)", (1, 5))',
    'error: invalid decimal literal': "TokenError: ('invalid decimal literal', (1, 2))",
    'bytes: coding cookie': [('ENCODING', 'iso-8859-1', (0, 0), (0, 0)), ('COMMENT', '# -*- coding: latin-1 -*-', (1, 0), (1, 25)), ('NL', '\n', (1, 25), (1, 26)), ('NAME', 'x', (2, 0), (2, 1)), ('OP', '=', (2, 2), (2, 3)), ('STRING', "'é'", (2, 4), (2, 7)), ('NEWLINE', '\n', (2, 7), (2, 8)), ('ENDMARKER', '', (3, 0), (3, 0))],
    'bytes: BOM': [('ENCODING', 'utf-8', (0, 0), (0, 0)), ('NAME', 'x', (1, 0), (1, 1)), ('OP', '=', (1, 2), (1, 3)), ('NUMBER', '1', (1, 4), (1, 5)), ('NEWLINE', '\n', (1, 5), (1, 6)), ('ENDMARKER', '', (2, 0), (2, 0))],
    'untokenize round trip': True,
    'tabnanny: consistent': 'clean',
    'tabnanny: ambiguous tabs': ('NannyNag', 3, 'inconsistent use of tabs and spaces in indentation'),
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

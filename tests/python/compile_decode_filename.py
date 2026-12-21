"""compile() names the file it was given in a source-decoding SyntaxError.

A bytes source is decoded before it is parsed, by the encoding its PEP 263
declaration names.  When that fails -- an encoding that does not exist or is
not a text encoding, bytes the encoding cannot read, a UTF-8 BOM beside
another declaration, bytes that are not UTF-8 where UTF-8 applies -- CPython's
SyntaxError names the file passed to compile(), as its parse errors do.
Grail's said '<string>' (#2787).  exec() and eval() still say '<string>', and
the null-byte refusal names no file at all, in both.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

SOURCES = {
    'unknown encoding': b'# -*- coding: nonexistent -*-\nx = 1\n',
    'not a text encoding': b'# coding: hex\nx = 1\n',
    'undecodable': b'# coding: ascii\nx = "\xe9"\n',
    'bom beside latin-1': b'\xef\xbb\xbf# coding: latin-1\nx = 1\n',
    'bom, declaration on line 2': b'\xef\xbb\xbf#first\n# coding: cp1252\nx = 1\n',
    'non-utf-8': b'x = 1\ny = "\xff"\n',
    'null byte': b'x = 1\0\n',
}


def located(fn):
    try:
        fn()
    except SyntaxError as e:
        return (type(e).__name__, e.filename, e.lineno, str(e))
    return 'no error'


def _results():
    out = {}
    for label, src in SOURCES.items():
        for name in ('<s>', 'mod.py', 'pkg/sub/mod.py'):
            out['compile %s %s' % (label, name)] = located(
                lambda: compile(src, name, 'exec'))
        out['exec %s' % label] = located(lambda: exec(src, {}))
        out['eval %s' % label] = located(lambda: eval(src, {}))
    out['keyword filename'] = located(
        lambda: compile(source=SOURCES['unknown encoding'],
                        filename='kw.py', mode='exec'))
    out['memoryview source'] = located(
        lambda: compile(memoryview(SOURCES['non-utf-8']), 'mv.py', 'exec'))
    out['declared latin-1 compiles'] = compile(
        b'# coding: latin-1\nx = "\xe9"\n', 'ok.py', 'exec').co_filename
    out['parse error still named'] = located(
        lambda: compile(b'# coding: latin-1\nx = (\n', 'p.py', 'exec'))[1:3]
    return out


EXPECTED = {
    'compile unknown encoding <s>': ('SyntaxError', '<s>', 0, 'unknown encoding: nonexistent (<s>, line 0)'),
    'compile unknown encoding mod.py': ('SyntaxError', 'mod.py', 0, 'unknown encoding: nonexistent (mod.py, line 0)'),
    'compile unknown encoding pkg/sub/mod.py': ('SyntaxError', 'pkg/sub/mod.py', 0, 'unknown encoding: nonexistent (mod.py, line 0)'),
    'exec unknown encoding': ('SyntaxError', '<string>', 0, 'unknown encoding: nonexistent (<string>, line 0)'),
    'eval unknown encoding': ('SyntaxError', '<string>', 0, 'unknown encoding: nonexistent (<string>, line 0)'),
    'compile not a text encoding <s>': ('SyntaxError', '<s>', 0, "'hex' is not a text encoding; use codecs.decode() to handle arbitrary codecs (<s>, line 0)"),
    'compile not a text encoding mod.py': ('SyntaxError', 'mod.py', 0, "'hex' is not a text encoding; use codecs.decode() to handle arbitrary codecs (mod.py, line 0)"),
    'compile not a text encoding pkg/sub/mod.py': ('SyntaxError', 'pkg/sub/mod.py', 0, "'hex' is not a text encoding; use codecs.decode() to handle arbitrary codecs (mod.py, line 0)"),
    'exec not a text encoding': ('SyntaxError', '<string>', 0, "'hex' is not a text encoding; use codecs.decode() to handle arbitrary codecs (<string>, line 0)"),
    'eval not a text encoding': ('SyntaxError', '<string>', 0, "'hex' is not a text encoding; use codecs.decode() to handle arbitrary codecs (<string>, line 0)"),
    'compile undecodable <s>': ('SyntaxError', '<s>', 0, "'ascii' codec can't decode byte 0xe9 in position 21: ordinal not in range(128) (<s>, line 0)"),
    'compile undecodable mod.py': ('SyntaxError', 'mod.py', 0, "'ascii' codec can't decode byte 0xe9 in position 21: ordinal not in range(128) (mod.py, line 0)"),
    'compile undecodable pkg/sub/mod.py': ('SyntaxError', 'pkg/sub/mod.py', 0, "'ascii' codec can't decode byte 0xe9 in position 21: ordinal not in range(128) (mod.py, line 0)"),
    'exec undecodable': ('SyntaxError', '<string>', 0, "'ascii' codec can't decode byte 0xe9 in position 21: ordinal not in range(128) (<string>, line 0)"),
    'eval undecodable': ('SyntaxError', '<string>', 0, "'ascii' codec can't decode byte 0xe9 in position 21: ordinal not in range(128) (<string>, line 0)"),
    'compile bom beside latin-1 <s>': ('SyntaxError', '<s>', 1, 'encoding problem: iso-8859-1 with BOM (<s>, line 1)'),
    'compile bom beside latin-1 mod.py': ('SyntaxError', 'mod.py', 1, 'encoding problem: iso-8859-1 with BOM (mod.py, line 1)'),
    'compile bom beside latin-1 pkg/sub/mod.py': ('SyntaxError', 'pkg/sub/mod.py', 1, 'encoding problem: iso-8859-1 with BOM (mod.py, line 1)'),
    'exec bom beside latin-1': ('SyntaxError', '<string>', 1, 'encoding problem: iso-8859-1 with BOM (<string>, line 1)'),
    'eval bom beside latin-1': ('SyntaxError', '<string>', 1, 'encoding problem: iso-8859-1 with BOM (<string>, line 1)'),
    'compile bom, declaration on line 2 <s>': ('SyntaxError', '<s>', 2, 'encoding problem: cp1252 with BOM (<s>, line 2)'),
    'compile bom, declaration on line 2 mod.py': ('SyntaxError', 'mod.py', 2, 'encoding problem: cp1252 with BOM (mod.py, line 2)'),
    'compile bom, declaration on line 2 pkg/sub/mod.py': ('SyntaxError', 'pkg/sub/mod.py', 2, 'encoding problem: cp1252 with BOM (mod.py, line 2)'),
    'exec bom, declaration on line 2': ('SyntaxError', '<string>', 2, 'encoding problem: cp1252 with BOM (<string>, line 2)'),
    'eval bom, declaration on line 2': ('SyntaxError', '<string>', 2, 'encoding problem: cp1252 with BOM (<string>, line 2)'),
    'compile non-utf-8 <s>': ('SyntaxError', '<s>', 2, "Non-UTF-8 code starting with '\\xff' on line 2, but no encoding declared; see https://peps.python.org/pep-0263/ for details (<s>, line 2)"),
    'compile non-utf-8 mod.py': ('SyntaxError', 'mod.py', 2, "Non-UTF-8 code starting with '\\xff' on line 2, but no encoding declared; see https://peps.python.org/pep-0263/ for details (mod.py, line 2)"),
    'compile non-utf-8 pkg/sub/mod.py': ('SyntaxError', 'pkg/sub/mod.py', 2, "Non-UTF-8 code starting with '\\xff' on line 2, but no encoding declared; see https://peps.python.org/pep-0263/ for details (mod.py, line 2)"),
    'exec non-utf-8': ('SyntaxError', '<string>', 2, "Non-UTF-8 code starting with '\\xff' on line 2, but no encoding declared; see https://peps.python.org/pep-0263/ for details (<string>, line 2)"),
    'eval non-utf-8': ('SyntaxError', '<string>', 2, "Non-UTF-8 code starting with '\\xff' on line 2, but no encoding declared; see https://peps.python.org/pep-0263/ for details (<string>, line 2)"),
    'compile null byte <s>': ('SyntaxError', None, None, 'source code string cannot contain null bytes'),
    'compile null byte mod.py': ('SyntaxError', None, None, 'source code string cannot contain null bytes'),
    'compile null byte pkg/sub/mod.py': ('SyntaxError', None, None, 'source code string cannot contain null bytes'),
    'exec null byte': ('SyntaxError', None, None, 'source code string cannot contain null bytes'),
    'eval null byte': ('SyntaxError', None, None, 'source code string cannot contain null bytes'),
    'keyword filename': ('SyntaxError', 'kw.py', 0, 'unknown encoding: nonexistent (kw.py, line 0)'),
    'memoryview source': ('SyntaxError', 'mv.py', 2, "Non-UTF-8 code starting with '\\xff' on line 2, but no encoding declared; see https://peps.python.org/pep-0263/ for details (mv.py, line 2)"),
    'declared latin-1 compiles': 'ok.py',
    'parse error still named': ('p.py', 2),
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

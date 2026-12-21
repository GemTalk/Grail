"""A text file reads and writes line endings as its newline argument says (#2902).

open()'s newline argument chooses how a text file treats line endings.
Under None, the default, every \\r\\n and lone \\r reads as \\n (universal
newlines); under '' a line still ends at any of them but nothing is
translated; under '\\n', '\\r' or '\\r\\n' a line ends only there.  On
output, '\\r' and '\\r\\n' replace each \\n written.  The newlines attribute
names the kinds of ending read so far.

Grail's own text file ignored the argument: it never translated, ended a
line only at \\n, wrote \\n unchanged under '\\r' and '\\r\\n', had no
newlines attribute, and accepted an illegal value, a non-str, and a newline
for a binary file.  Its read(n) also read n bytes, so it answered fewer than
n characters for text with multi-byte characters or \\r\\n endings.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit''), not written by hand.
"""

import io
import os
import pathlib
import shutil
import sys
import tempfile

EXPECTED = {
    'reads_none': "{'before': None, 'read': 'a\\nb\\nc\\nd', 'newlines': ('\\r', '\\n', '\\r\\n'), 'readlines': ['a\\n', 'b\\n', 'c\\n', 'd'], 'iter': ['a\\n', 'b\\n', 'c\\n', 'd'], 'read1': ['a', '\\n', 'b', '\\n', 'c', '\\n', 'd'], 'read2': ['a\\n', 'b\\n', 'c\\n', 'd'], 'read3': ['a\\nb', '\\nc\\n', 'd'], 'read4': ['a\\nb\\n', 'c\\nd']}",
    'writes_none': "[b'a\\nb\\r\\nc\\rd\\n', None]",
    'readline_limits_none': "[['ab', 'c\\n', 'def\\n'], ['abc', '\\n', 'def\\n'], ['abc\\n', 'def\\n', 'gh'], ['abc\\n', 'def\\n', 'gh']]",
    'lone_cr_at_end_none': "[['a\\n'], '\\r']",
    'reads_empty': "{'before': None, 'read': 'a\\r\\nb\\rc\\nd', 'newlines': ('\\r', '\\n', '\\r\\n'), 'readlines': ['a\\r\\n', 'b\\r', 'c\\n', 'd'], 'iter': ['a\\r\\n', 'b\\r', 'c\\n', 'd'], 'read1': ['a', '\\r', '\\n', 'b', '\\r', 'c', '\\n', 'd'], 'read2': ['a\\r', '\\nb', '\\rc', '\\nd'], 'read3': ['a\\r\\n', 'b\\rc', '\\nd'], 'read4': ['a\\r\\nb', '\\rc\\nd']}",
    'writes_empty': "[b'a\\nb\\r\\nc\\rd\\n', None]",
    'readline_limits_empty': "[['ab', 'c\\r\\n', 'def\\r'], ['abc', '\\r\\n', 'def\\r'], ['abc\\r', '\\n', 'def\\r'], ['abc\\r\\n', 'def\\r', 'gh']]",
    'lone_cr_at_end_empty': "[['a\\r'], '\\r']",
    'reads_lf': "{'before': None, 'read': 'a\\r\\nb\\rc\\nd', 'newlines': None, 'readlines': ['a\\r\\n', 'b\\rc\\n', 'd'], 'iter': ['a\\r\\n', 'b\\rc\\n', 'd'], 'read1': ['a', '\\r', '\\n', 'b', '\\r', 'c', '\\n', 'd'], 'read2': ['a\\r', '\\nb', '\\rc', '\\nd'], 'read3': ['a\\r\\n', 'b\\rc', '\\nd'], 'read4': ['a\\r\\nb', '\\rc\\nd']}",
    'writes_lf': "[b'a\\nb\\r\\nc\\rd\\n', None]",
    'readline_limits_lf': "[['ab', 'c\\r\\n', 'def\\rgh'], ['abc', '\\r\\n', 'def\\rgh'], ['abc\\r', '\\n', 'def\\rgh'], ['abc\\r\\n', 'def\\rgh', '']]",
    'lone_cr_at_end_lf': "[['a\\r'], None]",
    'reads_cr': "{'before': None, 'read': 'a\\r\\nb\\rc\\nd', 'newlines': None, 'readlines': ['a\\r', '\\nb\\r', 'c\\nd'], 'iter': ['a\\r', '\\nb\\r', 'c\\nd'], 'read1': ['a', '\\r', '\\n', 'b', '\\r', 'c', '\\n', 'd'], 'read2': ['a\\r', '\\nb', '\\rc', '\\nd'], 'read3': ['a\\r\\n', 'b\\rc', '\\nd'], 'read4': ['a\\r\\nb', '\\rc\\nd']}",
    'writes_cr': "[b'a\\rb\\r\\rc\\rd\\r', None]",
    'readline_limits_cr': "[['ab', 'c\\r', '\\ndef\\r'], ['abc', '\\r', '\\ndef\\r'], ['abc\\r', '\\ndef\\r', 'gh'], ['abc\\r', '\\ndef\\r', 'gh']]",
    'lone_cr_at_end_cr': "[['a\\r'], None]",
    'reads_crlf': "{'before': None, 'read': 'a\\r\\nb\\rc\\nd', 'newlines': None, 'readlines': ['a\\r\\n', 'b\\rc\\nd'], 'iter': ['a\\r\\n', 'b\\rc\\nd'], 'read1': ['a', '\\r', '\\n', 'b', '\\r', 'c', '\\n', 'd'], 'read2': ['a\\r', '\\nb', '\\rc', '\\nd'], 'read3': ['a\\r\\n', 'b\\rc', '\\nd'], 'read4': ['a\\r\\nb', '\\rc\\nd']}",
    'writes_crlf': "[b'a\\r\\nb\\r\\r\\nc\\rd\\r\\n', None]",
    'readline_limits_crlf': "[['ab', 'c\\r\\n', 'def\\rgh'], ['abc', '\\r\\n', 'def\\rgh'], ['abc\\r', '\\ndef\\rgh', ''], ['abc\\r\\n', 'def\\rgh', '']]",
    'lone_cr_at_end_crlf': "[['a\\r'], None]",
    'reads_none_latin1': "{'before': None, 'read': 'é\\nè\\nà', 'newlines': ('\\r', '\\r\\n'), 'readlines': ['é\\n', 'è\\n', 'à'], 'iter': ['é\\n', 'è\\n', 'à'], 'read1': ['é', '\\n', 'è', '\\n', 'à'], 'read2': ['é\\n', 'è\\n', 'à'], 'read3': ['é\\nè', '\\nà'], 'read4': ['é\\nè\\n', 'à']}",
    'reads_empty_crlf_split': "{'before': None, 'read': 'ab\\r\\ncd\\r\\n\\r\\n', 'newlines': '\\r\\n', 'readlines': ['ab\\r\\n', 'cd\\r\\n', '\\r\\n'], 'iter': ['ab\\r\\n', 'cd\\r\\n', '\\r\\n'], 'read1': ['a', 'b', '\\r', '\\n', 'c', 'd', '\\r', '\\n', '\\r', '\\n'], 'read2': ['ab', '\\r\\n', 'cd', '\\r\\n', '\\r\\n'], 'read3': ['ab\\r', '\\ncd', '\\r\\n\\r', '\\n'], 'read4': ['ab\\r\\n', 'cd\\r\\n', '\\r\\n']}",
    'tell_seek': "['one\\n', 5, 'two\\nthree\\nfour', True]",
    'wide_reads': "['hél', 'lo ', 'wör', 'ld ', '☺\\n中', '文']",
    'refuses_value': "['ValueError: illegal newline value: x', True]",
    'refuses_value_reading': "['FileNotFoundError', False]",
    'refuses_type': '["TypeError: open() argument \'newline\' must be str or None, not int", False]',
    'refuses_binary_newline': '["ValueError: binary mode doesn\'t take a newline argument", False]',
    'refuses_binary_errors': '["ValueError: binary mode doesn\'t take an errors argument", False]',
    'text_and_binary_first': '["ValueError: can\'t have text and binary mode at once", False]',
    'binary_newline_none': 'None',
    'io_open_writes_crlf': "b'1\\r\\n2\\r\\n'",
    'pathlib_round_trip': "[b'x\\r\\ny\\r\\n', 'x\\ny\\n', 'x\\r\\ny\\r\\n']",
}

_SRC = b'a\r\nb\rc\nd'
_NEWLINES = (None, '', '\n', '\r', '\r\n')


def _in_dir(func):
    root = tempfile.mkdtemp()
    try:
        return func(os.path.join(root, 'f'))
    finally:
        shutil.rmtree(root)


def _put(path, data):
    with open(path, 'wb') as f:
        f.write(data)


def _get(path):
    with open(path, 'rb') as f:
        return f.read()


def _reads(newline, data=_SRC, **kw):
    def run(path):
        _put(path, data)
        out = {}
        with open(path, newline=newline, **kw) as f:
            out['before'] = f.newlines
            out['read'] = f.read()
            out['newlines'] = f.newlines
        with open(path, newline=newline, **kw) as f:
            out['readlines'] = f.readlines()
        with open(path, newline=newline, **kw) as f:
            out['iter'] = [line for line in f]
        for size in (1, 2, 3, 4):
            with open(path, newline=newline, **kw) as f:
                chunks = []
                while True:
                    chunk = f.read(size)
                    if not chunk:
                        break
                    chunks.append(chunk)
                out['read%d' % size] = chunks
        return out
    return _in_dir(run)


def _writes(newline):
    def run(path):
        with open(path, 'w', newline=newline) as f:
            f.write('a\nb\r\nc\rd\n')
            after = f.newlines
        return [_get(path), after]
    return _in_dir(run)


def _readline_limits(newline):
    def run(path):
        _put(path, b'abc\r\ndef\rgh')
        out = []
        for limit in (2, 3, 4, 5):
            with open(path, newline=newline) as f:
                out.append([f.readline(limit), f.readline(), f.readline()])
        return out
    return _in_dir(run)


def _tell_seek():
    def run(path):
        _put(path, b'one\r\ntwo\rthree\nfour')
        with open(path) as f:
            first = f.readline()
            pos = f.tell()
            rest = f.read()
            f.seek(pos)
            again = f.read()
            return [first, pos, rest, again == rest]
    return _in_dir(run)


def _wide_reads():
    def run(path):
        _put(path, 'h\u00e9llo w\u00f6rld \u263a\r\n\u4e2d\u6587'.encode('utf-8'))
        with open(path, encoding='utf-8') as f:
            chunks = []
            while True:
                chunk = f.read(3)
                if not chunk:
                    break
                chunks.append(chunk)
            return chunks
    return _in_dir(run)


def _lone_cr_at_end(newline):
    def run(path):
        _put(path, b'a\r')
        with open(path, newline=newline) as f:
            lines = f.readlines()
            return [lines, f.newlines]
    return _in_dir(run)


def _refusal(func):
    def run(path):
        try:
            func(path)
            outcome = 'no error'
        except (TypeError, ValueError, OSError) as exc:
            outcome = type(exc).__name__ + (
                '' if isinstance(exc, OSError) else ': %s' % exc)
        return [outcome, os.path.exists(path)]
    return lambda: _in_dir(run)


def _pathlib_round_trip():
    def run(path):
        p = pathlib.Path(path)
        p.write_text('x\ny\n', newline='\r\n')
        return [p.read_bytes(), p.read_text(), p.read_text(newline='')]
    return _in_dir(run)


CHECKS = []
for _nl in _NEWLINES:
    _name = {None: 'none', '': 'empty', '\n': 'lf', '\r': 'cr', '\r\n': 'crlf'}[_nl]
    CHECKS.append(('reads_%s' % _name, lambda nl=_nl: _reads(nl)))
    CHECKS.append(('writes_%s' % _name, lambda nl=_nl: _writes(nl)))
    CHECKS.append(('readline_limits_%s' % _name, lambda nl=_nl: _readline_limits(nl)))
    CHECKS.append(('lone_cr_at_end_%s' % _name, lambda nl=_nl: _lone_cr_at_end(nl)))
CHECKS += [
    ('reads_none_latin1', lambda: _reads(None, b'\xe9\r\n\xe8\r\xe0', encoding='latin-1')),
    ('reads_empty_crlf_split', lambda: _reads('', b'ab\r\ncd\r\n\r\n')),
    ('tell_seek', _tell_seek),
    ('wide_reads', _wide_reads),
    ('refuses_value', _refusal(lambda p: open(p, 'w', newline='x'))),
    ('refuses_value_reading', _refusal(lambda p: open(p, 'r', newline='\n\r'))),
    ('refuses_type', _refusal(lambda p: open(p, 'w', newline=5))),
    ('refuses_binary_newline', _refusal(lambda p: open(p, 'wb', newline=''))),
    ('refuses_binary_errors', _refusal(lambda p: open(p, 'wb', errors='strict'))),
    ('text_and_binary_first', _refusal(lambda p: open(p, 'rwbt'))),
    ('binary_newline_none', lambda: _in_dir(lambda p: open(p, 'wb', newline=None).close())),
    ('io_open_writes_crlf', lambda: _in_dir(lambda p: (
        io.open(p, 'w', newline='\r\n').write('1\n2\n'), _get(p))[1])),
    ('pathlib_round_trip', _pathlib_round_trip),
]


def _results():
    out = {}
    for key, check in CHECKS:
        try:
            out[key] = repr(check())
        except BaseException as exc:
            out[key] = 'raised %s: %s' % (type(exc).__name__, exc)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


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

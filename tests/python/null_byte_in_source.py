"""Fixture: a module whose file holds a null byte is refused, wherever the null is.

CPython refuses it before decoding or parsing anything, with no line: "source
code string cannot contain null bytes".  Grail looked only at the characters it
read as code, so a null in a comment or a string was accepted and the module
ran.  (A script is refused with its line: tests/scripts/test_grail_launcher.sh.)
"""

import importlib
import importlib.util
import os
import sys
import tempfile

r = {}

SOURCES = {
    'comment': b'x = 1\n# note\0 here\n',
    'string': b'x = 1\ny = "a\0b"\n',
    'docstring': b'"""\nabc\n\0\n"""\n',
    'code': b'x = 1\ny = \0 2\n',
    'first': b'\0x = 1\n',
    'last': b'x = 1\n\0',
    'only': b'\0',
    'crlf': b'x = 1\r\n# \0\r\n',
    'bom': b'\xef\xbb\xbfx = 1\n# \0\n',
    'coding_line': b'# coding: iso8859-15\0\nx = 1\n',
    'latin': b'# coding: latin-1\nx = "\xe4\0"\n',
    'after_syntax_error': b'x = = 1\n# \0\n',
    'after_bad_utf8': b'x = "\xa4"\n# \0\n',
    'before_bad_utf8': b'# \0\nx = "\xa4"\n',
    'unknown_coding': b'# coding: nonesuch\n# \0\n',
}


def describe(e):
    return (type(e).__name__, str(e), e.lineno, e.offset, e.text, e.filename)


def attempt(call):
    try:
        call()
    except SyntaxError as e:
        return describe(e)
    return 'no error'


def load(name, filename):
    spec = importlib.util.spec_from_file_location(name, filename)
    spec.loader.exec_module(importlib.util.module_from_spec(spec))


def run():
    with tempfile.TemporaryDirectory() as d:
        sys.path.insert(0, d)
        try:
            for key, source in SOURCES.items():
                name = 'nullbyte_' + key
                filename = os.path.join(d, name + '.py')
                with open(filename, 'wb') as f:
                    f.write(source)
                importlib.invalidate_caches()
                r[key] = (
                    attempt(lambda: importlib.import_module(name)),
                    name in sys.modules,
                    attempt(lambda: load(name, filename)),
                    attempt(lambda: compile(source, filename, 'exec')))

            os.mkdir(os.path.join(d, 'nullbyte_package'))
            with open(os.path.join(d, 'nullbyte_package', '__init__.py'), 'wb') as f:
                f.write(b'# \0\n')
            importlib.invalidate_caches()
            r['package'] = attempt(
                lambda: importlib.import_module('nullbyte_package'))

            # A file with nothing in it holds no null either.
            open(os.path.join(d, 'nullbyte_empty.py'), 'wb').close()
            importlib.invalidate_caches()
            r['empty'] = importlib.import_module('nullbyte_empty').__name__

            # The same file with the null taken out is imported.
            with open(os.path.join(d, 'nullbyte_comment.py'), 'wb') as f:
                f.write(b'x = 1\n# note here\n')
            importlib.invalidate_caches()
            r['repaired'] = importlib.import_module('nullbyte_comment').x
        finally:
            sys.path.remove(d)
            sys.modules.pop('nullbyte_comment', None)
            sys.modules.pop('nullbyte_empty', None)


run()

REFUSED = ('SyntaxError', 'source code string cannot contain null bytes',
           None, None, None, None)
EXPECTED = {key: (REFUSED, False, REFUSED, REFUSED) for key in SOURCES}
EXPECTED['package'] = REFUSED
EXPECTED['empty'] = 'nullbyte_empty'
EXPECTED['repaired'] = 1

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        ok = r[key] == EXPECTED[key]
        print('%-18s %s' % (key, 'OK' if ok else 'FAIL'))
        if not ok:
            print('    got  %r' % (r[key],))
            print('    want %r' % (EXPECTED[key],))
    print(SUMMARY)

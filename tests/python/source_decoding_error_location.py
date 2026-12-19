"""A source-decoding SyntaxError carries the line it is about.

Two errors come from decoding a bytes source rather than from parsing it:
``Non-UTF-8 code starting with ...`` for a byte that is not UTF-8 when no
encoding is declared, and ``encoding problem: X with BOM`` for a UTF-8 BOM
beside a declaration of another encoding.  CPython gives each the line it is
about as its text, decoded as UTF-8 with errors='replace' and without its line
end.  Grail gave the first with no text at all, and the second on the first
line even when the declaration was on the second (test_source_encoding's
check_script_error, test_utf8_bom_and_non_utf8_second_coding_line).

Lines end as CPython's do, with universal newlines: CPython translates them
before it decodes, so a lone CR ends a line, which Grail did not count.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import sys

SOURCES = [
    # Non-UTF-8 code: the line holding the byte is the text
    b'X\x80',
    b'\xc3\xa9X\x80',
    b'a\n\xc3\xa9X\x80',
    b"x = '\xc3\xa4' + '\xff'\n",
    b'#first\n#second\xa4\nraise RuntimeError\n',
    b'#!/home/\xa4/bin/python\nraise RuntimeError\n',
    b'\xef\xbb\xbf#first\n#second\n#third\xa4\nraise RuntimeError\n',
    b'x = 1 \xff\xfe\xc3\n',
    b'\xff',
    b'a\xff\nb\n',
    b'# coding: utf-8\nx = 1 \xff\n',
    # ... counted with universal newlines
    b'x\r\ny\xff\r\n',
    b'x\ry\xff',
    b'x\ry\xff\rz',
    b'x\r\r\ny\xff',
    # a BOM beside another encoding: the declaring line is the text
    b'\xef\xbb\xbf#coding:iso-8859-15\nraise RuntimeError\n',
    b'\xef\xbb\xbf#first\n#coding:iso-8859-15\nraise RuntimeError\n',
    b'\xef\xbb\xbf# -*- coding: latin-1 -*-\nx\n',
    b'\xef\xbb\xbf\n# -*- coding: cp1252 -*-\nx\n',
    b'\xef\xbb\xbf#!x\n  # vim: set fileencoding=koi8-r :\nx\n',
    b'\xef\xbb\xbf#coding:iso-8859-15',
    b'\xef\xbb\xbf#a\n#coding:iso-8859-15',
    b'\xef\xbb\xbf#a\r\n#coding:iso-8859-15\r\nx\r\n',
    b'\xef\xbb\xbf\r# coding: latin-1\rx\r',
    b'\xef\xbb\xbf# coding: latin-1 \xc3\xa9\nx\n',
    b'\xef\xbb\xbf# coding: latin-1 \xe9\nx\n',
    b'\xef\xbb\xbf# \xc3\xa9\n# coding: latin-1\nx\n',
]


def locate(src):
    try:
        compile(src, '<fixture>', 'exec')
    except SyntaxError as e:
        return (type(e).__name__, e.msg, e.lineno, e.offset, e.text,
                e.end_lineno, e.end_offset)
    return 'compiled'


def _results():
    return {'%02d %r' % (i, src): locate(src) for i, src in enumerate(SOURCES)}


EXPECTED = {
    "00 b'X\\x80'": ('SyntaxError', "Non-UTF-8 code starting with '\\x80' on line 1, but no encoding declared; see https://peps.python.org/pep-0263/ for details", 1, 2, 'X�', 1, 2),
    "01 b'\\xc3\\xa9X\\x80'": ('SyntaxError', "Non-UTF-8 code starting with '\\x80' on line 1, but no encoding declared; see https://peps.python.org/pep-0263/ for details", 1, 3, 'éX�', 1, 3),
    "02 b'a\\n\\xc3\\xa9X\\x80'": ('SyntaxError', "Non-UTF-8 code starting with '\\x80' on line 2, but no encoding declared; see https://peps.python.org/pep-0263/ for details", 2, 3, 'éX�', 2, 3),
    '03 b"x = \'\\xc3\\xa4\' + \'\\xff\'\\n"': ('SyntaxError', "Non-UTF-8 code starting with '\\xff' on line 1, but no encoding declared; see https://peps.python.org/pep-0263/ for details", 1, 12, "x = 'ä' + '�'", 1, 12),
    "04 b'#first\\n#second\\xa4\\nraise RuntimeError\\n'": ('SyntaxError', "Non-UTF-8 code starting with '\\xa4' on line 2, but no encoding declared; see https://peps.python.org/pep-0263/ for details", 2, 8, '#second�', 2, 8),
    "05 b'#!/home/\\xa4/bin/python\\nraise RuntimeError\\n'": ('SyntaxError', "Non-UTF-8 code starting with '\\xa4' on line 1, but no encoding declared; see https://peps.python.org/pep-0263/ for details", 1, 9, '#!/home/�/bin/python', 1, 9),
    "06 b'\\xef\\xbb\\xbf#first\\n#second\\n#third\\xa4\\nraise RuntimeError\\n'": ('SyntaxError', "Non-UTF-8 code starting with '\\xa4' on line 3, but no encoding declared; see https://peps.python.org/pep-0263/ for details", 3, 7, '#third�', 3, 7),
    "07 b'x = 1 \\xff\\xfe\\xc3\\n'": ('SyntaxError', "Non-UTF-8 code starting with '\\xff' on line 1, but no encoding declared; see https://peps.python.org/pep-0263/ for details", 1, 7, 'x = 1 ���', 1, 7),
    "08 b'\\xff'": ('SyntaxError', "Non-UTF-8 code starting with '\\xff' on line 1, but no encoding declared; see https://peps.python.org/pep-0263/ for details", 1, 1, '�', 1, 1),
    "09 b'a\\xff\\nb\\n'": ('SyntaxError', "Non-UTF-8 code starting with '\\xff' on line 1, but no encoding declared; see https://peps.python.org/pep-0263/ for details", 1, 2, 'a�', 1, 2),
    "10 b'# coding: utf-8\\nx = 1 \\xff\\n'": ('SyntaxError', "Non-UTF-8 code starting with '\\xff' on line 2, but no encoding declared; see https://peps.python.org/pep-0263/ for details", 2, 7, 'x = 1 �', 2, 7),
    "11 b'x\\r\\ny\\xff\\r\\n'": ('SyntaxError', "Non-UTF-8 code starting with '\\xff' on line 2, but no encoding declared; see https://peps.python.org/pep-0263/ for details", 2, 2, 'y�', 2, 2),
    "12 b'x\\ry\\xff'": ('SyntaxError', "Non-UTF-8 code starting with '\\xff' on line 2, but no encoding declared; see https://peps.python.org/pep-0263/ for details", 2, 2, 'y�', 2, 2),
    "13 b'x\\ry\\xff\\rz'": ('SyntaxError', "Non-UTF-8 code starting with '\\xff' on line 2, but no encoding declared; see https://peps.python.org/pep-0263/ for details", 2, 2, 'y�', 2, 2),
    "14 b'x\\r\\r\\ny\\xff'": ('SyntaxError', "Non-UTF-8 code starting with '\\xff' on line 3, but no encoding declared; see https://peps.python.org/pep-0263/ for details", 3, 2, 'y�', 3, 2),
    "15 b'\\xef\\xbb\\xbf#coding:iso-8859-15\\nraise RuntimeError\\n'": ('SyntaxError', 'encoding problem: iso-8859-15 with BOM', 1, 0, '#coding:iso-8859-15', 1, 19),
    "16 b'\\xef\\xbb\\xbf#first\\n#coding:iso-8859-15\\nraise RuntimeError\\n'": ('SyntaxError', 'encoding problem: iso-8859-15 with BOM', 2, 0, '#coding:iso-8859-15', 2, 20),
    "17 b'\\xef\\xbb\\xbf# -*- coding: latin-1 -*-\\nx\\n'": ('SyntaxError', 'encoding problem: iso-8859-1 with BOM', 1, 0, '# -*- coding: latin-1 -*-', 1, 25),
    "18 b'\\xef\\xbb\\xbf\\n# -*- coding: cp1252 -*-\\nx\\n'": ('SyntaxError', 'encoding problem: cp1252 with BOM', 2, 0, '# -*- coding: cp1252 -*-', 2, 25),
    "19 b'\\xef\\xbb\\xbf#!x\\n  # vim: set fileencoding=koi8-r :\\nx\\n'": ('SyntaxError', 'encoding problem: koi8-r with BOM', 2, 0, '  # vim: set fileencoding=koi8-r :', 2, 35),
    "20 b'\\xef\\xbb\\xbf#coding:iso-8859-15'": ('SyntaxError', 'encoding problem: iso-8859-15 with BOM', 1, 0, '#coding:iso-8859-15', 1, 19),
    "21 b'\\xef\\xbb\\xbf#a\\n#coding:iso-8859-15'": ('SyntaxError', 'encoding problem: iso-8859-15 with BOM', 2, 0, '#coding:iso-8859-15', 2, 20),
    "22 b'\\xef\\xbb\\xbf#a\\r\\n#coding:iso-8859-15\\r\\nx\\r\\n'": ('SyntaxError', 'encoding problem: iso-8859-15 with BOM', 2, 0, '#coding:iso-8859-15', 2, 20),
    "23 b'\\xef\\xbb\\xbf\\r# coding: latin-1\\rx\\r'": ('SyntaxError', 'encoding problem: iso-8859-1 with BOM', 2, 0, '# coding: latin-1', 2, 18),
    "24 b'\\xef\\xbb\\xbf# coding: latin-1 \\xc3\\xa9\\nx\\n'": ('SyntaxError', 'encoding problem: iso-8859-1 with BOM', 1, 0, '# coding: latin-1 é', 1, 20),
    "25 b'\\xef\\xbb\\xbf# coding: latin-1 \\xe9\\nx\\n'": ('SyntaxError', 'encoding problem: iso-8859-1 with BOM', 1, 0, '# coding: latin-1 �', 1, 19),
    "26 b'\\xef\\xbb\\xbf# \\xc3\\xa9\\n# coding: latin-1\\nx\\n'": ('SyntaxError', 'encoding problem: iso-8859-1 with BOM', 2, 0, '# coding: latin-1', 2, 18),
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

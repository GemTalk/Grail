"""A traceback's columns count UTF-8 bytes, as CPython's do.

CPython's co_positions -- and so a frame's colno and end_colno -- are byte
offsets into the line, and traceback's caret renderer converts them to
characters (_byte_offset_to_character_offset).  Grail counted characters, so
on a line holding a non-ASCII character before the failing operation the
renderer took them for bytes and drew the carets one column early per extra
byte, and ``raise Exception('clé')`` drew a caret line under the whole
statement where CPython draws none, because its end in characters fell short
of the line's end in bytes (test_doctest test_unicode).

The functions below are compiled with this file; the ``*_exec`` cases run
their source under a made-up file name that linecache knows.  Each answers the
frames' (name, lineno, end_lineno, colno, end_colno) and the rendered lines
without the ``File`` lines, so nothing depends on where this file is.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import linecache
import sys
import traceback


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


def report(fn, skip):
    # The traceback below the first ``skip`` frames, which are this file's
    # plumbing: each frame's span, and the rendered lines without the
    # ``File`` lines.
    try:
        fn()
    except BaseException as e:
        tb = e.__traceback__
        for _ in range(skip):
            tb = tb.tb_next
        spans = [(f.name, f.lineno, f.end_lineno, f.colno, f.end_colno)
                 for f in traceback.extract_tb(tb)]
        lines = [line for line in
                 ''.join(traceback.format_exception(type(e), e, tb)).splitlines()
                 if not line.startswith('  File ')
                 and line != 'Traceback (most recent call last):']
        return spans, lines
    return 'no exception'


def report_exec(src):
    fname = '<bytes>'
    linecache.cache[fname] = (len(src), None, src.splitlines(True), fname)
    try:
        return report(lambda: exec(compile(src, fname, 'exec'), {}), 2)
    finally:
        linecache.cache.pop(fname, None)


def accent_then_division():
    s = 'clé' + 1/0


def accent_then_unknown_name():
    s = 'clé' + undefined_name  # noqa: F821


def returned_from_a_function():
    return 'é' + 1/0


def three_byte_characters():
    # Narrow ones: a wide character (日) also takes two display columns,
    # which the renderer has to count on its own (#3069).
    y = '€…' + 1/0


def subscript_after_cyrillic():
    x = {'ключ': 1}['ключ2']


def method_on_an_accented_string():
    'é'.nope()


def comprehension_over_an_int():
    return ['é' for x in 1]


def lambda_body():
    f = lambda: 'ü' + 1/0  # noqa: E731
    return f()


def over_two_lines():
    return ('naïve',
            1/0)


def false_assert():
    assert 'ö' == 'o', 'x'


def ascii_line_is_unchanged():
    s = 'cle' + 1/0


def a_whole_line_raise():
    raise ValueError('clé')


def raise_whole_line_exec():
    return report_exec("raise Exception('clé')\n")


def division_exec():
    return report_exec("s = 'clé' + 1/0\n")


def function_exec():
    return report_exec("def g():\n    return 'é' + 1/0\ng()\n")


CASES = [
    accent_then_division,
    accent_then_unknown_name,
    returned_from_a_function,
    three_byte_characters,
    subscript_after_cyrillic,
    method_on_an_accented_string,
    comprehension_over_an_int,
    lambda_body,
    over_two_lines,
    false_assert,
    ascii_line_is_unchanged,
    a_whole_line_raise,
]

RESULTS = {f.__name__: observe(lambda f=f: report(f, 1)) for f in CASES}
for f in (raise_whole_line_exec, division_exec, function_exec):
    RESULTS[f.__name__] = observe(f)


EXPECTED = {
    'accent_then_division': ([('accent_then_division', 63, 63, 17, 20)], ["    s = 'clé' + 1/0", '                ~^~', 'ZeroDivisionError: division by zero']),
    'accent_then_unknown_name': ([('accent_then_unknown_name', 67, 67, 17, 31)], ["    s = 'clé' + undefined_name  # noqa: F821", '                ^^^^^^^^^^^^^^', "NameError: name 'undefined_name' is not defined"]),
    'returned_from_a_function': ([('returned_from_a_function', 71, 71, 18, 21)], ["    return 'é' + 1/0", '                 ~^~', 'ZeroDivisionError: division by zero']),
    'three_byte_characters': ([('three_byte_characters', 77, 77, 19, 22)], ["    y = '€…' + 1/0", '               ~^~', 'ZeroDivisionError: division by zero']),
    'subscript_after_cyrillic': ([('subscript_after_cyrillic', 81, 81, 8, 36)], ["    x = {'ключ': 1}['ключ2']", '        ~~~~~~~~~~~^^^^^^^^^', "KeyError: 'ключ2'"]),
    'method_on_an_accented_string': ([('method_on_an_accented_string', 85, 85, 4, 13)], ["    'é'.nope()", '    ^^^^^^^^', "AttributeError: 'str' object has no attribute 'nope'"]),
    'comprehension_over_an_int': ([('comprehension_over_an_int', 89, 89, 26, 27)], ["    return ['é' for x in 1]", '                         ^', "TypeError: 'int' object is not iterable"]),
    'lambda_body': ([('lambda_body', 94, 94, 11, 14), ('<lambda>', 93, 93, 23, 26)], ['    return f()', "    f = lambda: 'ü' + 1/0  # noqa: E731", '                      ~^~', 'ZeroDivisionError: division by zero']),
    'over_two_lines': ([('over_two_lines', 99, 99, 12, 15)], ['    1/0)', '    ~^~', 'ZeroDivisionError: division by zero']),
    'false_assert': ([('false_assert', 103, 103, 11, 22)], ["    assert 'ö' == 'o', 'x'", '           ^^^^^^^^^^', 'AssertionError: x']),
    'ascii_line_is_unchanged': ([('ascii_line_is_unchanged', 107, 107, 16, 19)], ["    s = 'cle' + 1/0", '                ~^~', 'ZeroDivisionError: division by zero']),
    'a_whole_line_raise': ([('a_whole_line_raise', 111, 111, 4, 28)], ["    raise ValueError('clé')", 'ValueError: clé']),
    'raise_whole_line_exec': ([('<module>', 1, 1, 0, 23)], ["    raise Exception('clé')", 'Exception: clé']),
    'division_exec': ([('<module>', 1, 1, 13, 16)], ["    s = 'clé' + 1/0", '                ~^~', 'ZeroDivisionError: division by zero']),
    'function_exec': ([('<module>', 3, 3, 0, 3), ('g', 2, 2, 18, 21)], ['    g()', '    ~^^', "    return 'é' + 1/0", '                 ~^~', 'ZeroDivisionError: division by zero']),
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

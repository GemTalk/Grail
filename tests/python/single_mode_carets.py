"""Code compiled in 'single' mode draws the caret lines exec mode draws.

compile(src, f, 'single') is how the REPL and doctest run a statement: each
expression statement shows its value through sys.displayhook.  Grail does
that by wrapping the statement's value in a call to the displayhook, parsed
from a template.  The traceback span of the statement was then taken from
that call, whose positions describe the template rather than the source, so
it had none: the frame reported a line and no columns, and the caret line
under ``1/0`` or ``f()`` in a doctest report was missing (test_doctest's
test_testfile_errors and test_testmod_errors).

Each case runs its source under a made-up file name that linecache knows, and
keeps the traceback from that file's first frame on, so nothing depends on
where this file is.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import doctest
import io
import linecache
import sys
import traceback


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


def remember(fname, src):
    linecache.cache[fname] = (len(src), None, src.splitlines(True), fname)


def frames_from(src, mode='single', fname='<single>', g=None):
    remember(fname, src)
    try:
        exec(compile(src, fname, mode, 0, True), {} if g is None else g)
    except BaseException as e:
        lines = ''.join(traceback.format_exception(e)).splitlines()
        first = next(i for i, line in enumerate(lines) if '"<' in line)
        return lines[first:]
    finally:
        linecache.cache.pop(fname, None)
    return 'no exception'


def helpers():
    # A function the statements can call, defined under a made-up file name
    # too, so its frame does not name this file.
    src = 'def boom():\n    raise ValueError(1)\n'
    remember('<helpers>', src)
    g = {}
    exec(compile(src, '<helpers>', 'exec'), g)
    return g


def division():
    return frames_from('1/0\n')


def call_statement():
    return frames_from('boom()\n', g=helpers())


def assignment():
    return frames_from('x = 1/0\n')


def short_circuit():
    return frames_from('0 and 1 or 1/0\n')


def nested_in_an_if():
    return frames_from('if True:\n    [1/0]\n')


def value_over_two_lines():
    return frames_from('(1,\n 1/0)\n')


def call_argument():
    return frames_from('print(1/0)\n')


def exec_mode_agrees():
    return frames_from('1/0\n', 'exec') == frames_from('1/0\n', 'single')


def the_value_is_still_displayed():
    out = io.StringIO()
    saved = sys.stdout
    sys.stdout = out
    try:
        exec(compile('6 * 7\n', '<single>', 'single'), {})
    finally:
        sys.stdout = saved
    return out.getvalue()


def doctest_report():
    # What doctest prints for an example that raised when it should not have.
    text = '>>> 1/0\n'
    test = doctest.DocTestParser().get_doctest(text, {}, 'demo', 'demo.txt', 0)
    out = io.StringIO()
    doctest.DocTestRunner(verbose=False).run(test, out=out.write)
    return out.getvalue().splitlines()


CASES = [
    division,
    call_statement,
    assignment,
    short_circuit,
    nested_in_an_if,
    value_over_two_lines,
    call_argument,
    exec_mode_agrees,
    the_value_is_still_displayed,
    doctest_report,
]

RESULTS = {f.__name__: observe(f) for f in CASES}


EXPECTED = {
    'division': ['  File "<single>", line 1, in <module>', '    1/0', '    ~^~', 'ZeroDivisionError: division by zero'],
    'call_statement': ['  File "<single>", line 1, in <module>', '    boom()', '    ~~~~^^', '  File "<helpers>", line 2, in boom', '    raise ValueError(1)', 'ValueError: 1'],
    'assignment': ['  File "<single>", line 1, in <module>', '    x = 1/0', '        ~^~', 'ZeroDivisionError: division by zero'],
    'short_circuit': ['  File "<single>", line 1, in <module>', '    0 and 1 or 1/0', '               ~^~', 'ZeroDivisionError: division by zero'],
    'nested_in_an_if': ['  File "<single>", line 2, in <module>', '    [1/0]', '     ~^~', 'ZeroDivisionError: division by zero'],
    'value_over_two_lines': ['  File "<single>", line 2, in <module>', '    1/0)', '    ~^~', 'ZeroDivisionError: division by zero'],
    'call_argument': ['  File "<single>", line 1, in <module>', '    print(1/0)', '          ~^~', 'ZeroDivisionError: division by zero'],
    'exec_mode_agrees': True,
    'the_value_is_still_displayed': '42\n',
    'doctest_report': ['**********************************************************************', 'File "demo.txt", line 1, in demo', 'Failed example:', '    1/0', 'Exception raised:', '    Traceback (most recent call last):', '      File "<doctest demo[0]>", line 1, in <module>', '        1/0', '        ~^~', '    ZeroDivisionError: division by zero'],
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

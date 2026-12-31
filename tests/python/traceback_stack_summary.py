"""StackSummary reads changed files again, counts repeated frames and takes a
negative limit, and TracebackException prints itself.

Found by running test_traceback's caret tests, which Grail skipped for want of
_testcapi.  Grail showed the lines it first read from a file, however often the
file changed; printed every frame of a deep recursion, where CPython shows
three and counts the rest; answered no frames for ``extract(..., limit=-1)``;
and had no TracebackException.print.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import io
import os
import sys
import tempfile
import traceback

RESULTS = {}


def raised(call, *args):
    try:
        call(*args)
    except Exception as error:
        return error


def run_file(path, text):
    with open(path, 'w') as file:
        file.write(text)
    return raised(exec, compile(text, path, 'exec'), {})


def last_line(error):
    return traceback.extract_tb(error.__traceback__)[-1].line


def deep(count):
    if count:
        return deep(count - 1) + 1
    raise ValueError('deep')


def two_deep(count):
    if count:
        return two_deep(count - 1)
    deep(5)


def names(summary):
    return [frame.name for frame in summary]


def shape(error):
    """Each printed frame as its function's name, and the lines that count."""
    out = []
    for line in ''.join(traceback.format_tb(error.__traceback__)).splitlines():
        if line.startswith('  File '):
            out.append(line.rsplit(' in ', 1)[1])
        elif line.startswith('  ['):
            out.append(line)
    return out


def rows(numbers):
    return traceback.format_list([('f', n, 'g', 'x') for n in numbers])


def printed(error, **kwargs):
    out = io.StringIO()
    traceback.TracebackException.from_exception(error).print(file=out, **kwargs)
    return out.getvalue().replace(__file__, 'FILE')


def chained():
    try:
        raise KeyError('first')
    except KeyError:
        raise ValueError('second')


def changed_files():
    folder = tempfile.mkdtemp()
    path = os.path.join(folder, 'changing.py')
    try:
        RESULTS['the file as first written'] = last_line(run_file(path, '1/0  # one\n'))
        RESULTS['the file written again'] = last_line(run_file(path, 'x = 1/0  # two, longer\n'))
        error = run_file(path, 'y = 1/0  # three, which is longer still\n')
        RESULTS['StackSummary.extract'] = traceback.StackSummary.extract(
            traceback.walk_tb(error.__traceback__))[-1].line
        summary = traceback.StackSummary.extract(
            traceback.walk_tb(error.__traceback__), lookup_lines=False)
        RESULTS['lines looked up later'] = summary[-1].line
    finally:
        if os.path.exists(path):
            os.remove(path)
        os.rmdir(folder)


def limits():
    error = raised(two_deep, 2)
    def walk():
        return traceback.walk_tb(error.__traceback__)
    for limit in (None, 0, 2, 50, -1, -3, -50):
        RESULTS['extract, limit=%s' % limit] = names(
            traceback.StackSummary.extract(walk(), limit=limit))
    had = getattr(sys, 'tracebacklimit', None)
    try:
        for value in (2, 0, -3):
            sys.tracebacklimit = value
            RESULTS['extract, tracebacklimit=%s' % value] = names(
                traceback.StackSummary.extract(walk()))
            RESULTS['extract, limit=3, tracebacklimit=%s' % value] = names(
                traceback.StackSummary.extract(walk(), limit=3))
            RESULTS['extract_stack, limit=1, tracebacklimit=%s' % value] = len(
                traceback.extract_stack(limit=1))
    finally:
        if had is None:
            del sys.tracebacklimit
        else:
            sys.tracebacklimit = had


def repeats():
    for count in (1, 2, 3, 4, 9):
        RESULTS['recursion, %d deep' % count] = shape(raised(deep, count))
    RESULTS['two recursions'] = shape(raised(two_deep, 6))
    RESULTS['repeats at the end'] = rows([1, 2, 2, 2, 2, 2])
    RESULTS['repeats in the middle'] = rows([2, 2, 2, 2, 1])
    RESULTS['no repeats'] = rows([1, 2, 1, 2, 1, 2, 1, 2])


def printing():
    error = raised(chained)
    RESULTS['print'] = printed(error).count('Traceback')
    RESULTS['print, chain=False'] = printed(error, chain=False).count('Traceback')
    RESULTS['print ends with the message'] = printed(error).splitlines()[-1]
    saved, sys.stderr = sys.stderr, io.StringIO()
    try:
        traceback.TracebackException.from_exception(error).print()
        RESULTS['print to stderr'] = sys.stderr.getvalue().splitlines()[-1]
    finally:
        sys.stderr = saved


changed_files()
limits()
repeats()
printing()

EXPECTED = {
    'the file as first written': '1/0  # one',
    'the file written again': 'x = 1/0  # two, longer',
    'StackSummary.extract': 'y = 1/0  # three, which is longer still',
    'lines looked up later': 'y = 1/0  # three, which is longer still',
    'extract, limit=None': ['raised', 'two_deep', 'two_deep', 'two_deep', 'deep', 'deep', 'deep', 'deep', 'deep', 'deep'],
    'extract, limit=0': [],
    'extract, limit=2': ['raised', 'two_deep'],
    'extract, limit=50': ['raised', 'two_deep', 'two_deep', 'two_deep', 'deep', 'deep', 'deep', 'deep', 'deep', 'deep'],
    'extract, limit=-1': ['deep'],
    'extract, limit=-3': ['deep', 'deep', 'deep'],
    'extract, limit=-50': ['raised', 'two_deep', 'two_deep', 'two_deep', 'deep', 'deep', 'deep', 'deep', 'deep', 'deep'],
    'extract, tracebacklimit=2': ['raised', 'two_deep'],
    'extract, limit=3, tracebacklimit=2': ['raised', 'two_deep', 'two_deep'],
    'extract_stack, limit=1, tracebacklimit=2': 1,
    'extract, tracebacklimit=0': [],
    'extract, limit=3, tracebacklimit=0': ['raised', 'two_deep', 'two_deep'],
    'extract_stack, limit=1, tracebacklimit=0': 1,
    'extract, tracebacklimit=-3': [],
    'extract, limit=3, tracebacklimit=-3': ['raised', 'two_deep', 'two_deep'],
    'extract_stack, limit=1, tracebacklimit=-3': 1,
    'recursion, 1 deep': ['raised', 'deep', 'deep'],
    'recursion, 2 deep': ['raised', 'deep', 'deep', 'deep'],
    'recursion, 3 deep': ['raised', 'deep', 'deep', 'deep', 'deep'],
    'recursion, 4 deep': ['raised', 'deep', 'deep', 'deep', '  [Previous line repeated 1 more time]', 'deep'],
    'recursion, 9 deep': ['raised', 'deep', 'deep', 'deep', '  [Previous line repeated 6 more times]', 'deep'],
    'two recursions': ['raised', 'two_deep', 'two_deep', 'two_deep', '  [Previous line repeated 3 more times]', 'two_deep', 'deep', 'deep', 'deep', '  [Previous line repeated 2 more times]', 'deep'],
    'repeats at the end': ['  File "f", line 1, in g\n    x\n', '  File "f", line 2, in g\n    x\n', '  File "f", line 2, in g\n    x\n', '  File "f", line 2, in g\n    x\n', '  [Previous line repeated 2 more times]\n'],
    'repeats in the middle': ['  File "f", line 2, in g\n    x\n', '  File "f", line 2, in g\n    x\n', '  File "f", line 2, in g\n    x\n', '  [Previous line repeated 1 more time]\n', '  File "f", line 1, in g\n    x\n'],
    'no repeats': ['  File "f", line 1, in g\n    x\n', '  File "f", line 2, in g\n    x\n', '  File "f", line 1, in g\n    x\n', '  File "f", line 2, in g\n    x\n', '  File "f", line 1, in g\n    x\n', '  File "f", line 2, in g\n    x\n', '  File "f", line 1, in g\n    x\n', '  File "f", line 2, in g\n    x\n'],
    'print': 2,
    'print, chain=False': 1,
    'print ends with the message': 'ValueError: second',
    'print to stderr': 'ValueError: second',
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

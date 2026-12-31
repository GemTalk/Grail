"""What sys.unraisablehook's default writes, and where (#3852).

An exception raised where nothing can catch it -- in a weakref callback, a
__del__, a generator's close, a thread -- goes to sys.unraisablehook.  The
default writes what was going on, the traceback and the exception to
sys.stderr.  Grail's wrote one line in GemStone's wording to the gem log, which
is stdout under ./grail.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import _thread
import gc
import io
import re
import sys
import time
import types
import weakref

r = {}


def clean(text):
    """text without addresses, and with this file's name alone."""
    text = re.sub(r"0x[0-9a-fA-F]+", "0x", text)
    return re.sub(r'File "[^"]*unraisable_default_hook\.py"', 'File "F"', text)


def reported(f):
    """What f, run under the default hook, leaves on sys.stderr and stdout."""
    saved = sys.stderr, sys.stdout, sys.unraisablehook
    sys.stderr, sys.stdout = io.StringIO(), io.StringIO()
    sys.unraisablehook = sys.__unraisablehook__
    try:
        f()
        gc.collect()
        return [clean(sys.stderr.getvalue()), sys.stdout.getvalue()]
    finally:
        sys.stderr, sys.stdout, sys.unraisablehook = saved


def caught(f):
    """The args f's exception reaches a hook of ours with."""
    out = []
    saved = sys.unraisablehook
    sys.unraisablehook = out.append
    try:
        f()
        gc.collect()
        return out[0]
    finally:
        sys.unraisablehook = saved


class Referent:
    pass


class Mine(Exception):
    pass


class Unprintable(Exception):
    def __str__(self):
        raise RuntimeError("no str")


def inner(exc):
    raise exc


def callback_raising(exc):
    def callback(ref):
        inner(exc)

    def run():
        x = Referent()
        ref = weakref.ref(x, callback)
        del x
        gc.collect()
    return run


def weakref_report(exc):
    text, out = reported(callback_raising(exc))
    return [text.splitlines(), out]


r["a weakref callback"] = weakref_report(ValueError("boom"))
r["a class of this module"] = [
    line.replace(__name__ + ".", "")
    for line in weakref_report(Mine("a", 1))[0][-1:]]
r["its module is written"] = (
    weakref_report(Mine("x"))[0][-1]
    == ("" if __name__ == "__main__" else __name__ + ".") + "Mine: x")
r["no message"] = weakref_report(KeyError())[0][-1]
r["two lines"] = weakref_report(ValueError("one\ntwo"))[0][-2:]
r["str fails"] = weakref_report(Unprintable())[0][-1].split(".")[-1]


def chained():
    try:
        raise KeyError("first")
    except KeyError as e:
        err = ValueError("second")
        err.__cause__ = e
        err.add_note("a note")
        return err


r["neither a cause nor a note is written"] = weakref_report(chained())[0]


def generator():
    try:
        yield 1
    finally:
        inner(OSError(2, "gone"))


def recursing(n):
    if n:
        recursing(n - 1)
    else:
        inner(ValueError("deep"))


def recursing_callback(n):
    def run():
        x = Referent()
        ref = weakref.ref(x, lambda ref: recursing(n))
        del x
        gc.collect()
    return run


def with_limit(limit, f):
    sys.tracebacklimit = limit
    try:
        return reported(f)[0].splitlines()[1:]
    finally:
        del sys.tracebacklimit


r["frames that repeat"] = {
    n: reported(recursing_callback(n))[0].splitlines()[-9:]
    for n in (3, 4, 5, 9)}


def raised_before():
    err = ValueError("again")
    try:
        inner(err)
    except ValueError:
        return err


def long_traceback():
    err = raised_before()
    tb = err.__traceback__
    for k in range(1100):
        tb = types.TracebackType(tb, tb.tb_frame, 0, 1 + k % 2)
    return err.with_traceback(tb)


r["an exception raised before"] = weakref_report(raised_before())[0]
text = weakref_report(long_traceback())[0]
r["at most 1000 frames"] = [len(text), text[:4]]
r["sys.tracebacklimit"] = {
    repr(limit): with_limit(limit, recursing_callback(1))
    for limit in (2, 1, 0, -1, True, False, None, "2", 2.5, 10 ** 30, -10 ** 30)}


def drop_generator():
    g = generator()
    next(g)
    del g


r["a generator"] = [
    line for line in reported(drop_generator)[0].splitlines()
    if not line.startswith(" ")]


def in_a_thread():
    done = []

    def work():
        done.append(1)
        inner(ZeroDivisionError("in a thread"))
    _thread.start_new_thread(work, ())
    while not done:
        time.sleep(0.01)
    time.sleep(0.05)


r["a thread"] = reported(in_a_thread)[0].splitlines()

args = caught(callback_raising(ValueError("again")))


def with_stderr(stream):
    saved = sys.stderr
    sys.stderr = stream
    try:
        return repr(sys.__unraisablehook__(args))
    except Exception as e:
        return [type(e).__name__, str(e)]
    finally:
        sys.stderr = saved


def without_stderr():
    saved = sys.stderr
    del sys.stderr
    try:
        return repr(sys.__unraisablehook__(args))
    finally:
        sys.stderr = saved


class Broken:
    def write(self, text):
        raise OSError("cannot write")


class NoFlush:
    def __init__(self):
        self.text = ""

    def write(self, text):
        self.text += text


class Counts(NoFlush):
    flushed = 0

    def flush(self):
        self.flushed += 1


r["stderr is None"] = with_stderr(None)
r["there is no stderr"] = without_stderr()
r["stderr cannot be written"] = with_stderr(Broken())
half = NoFlush()
r["stderr has no flush"] = [with_stderr(half), half.text.splitlines()[-1]]
counts = Counts()
r["stderr is flushed once"] = [with_stderr(counts), counts.flushed]


EXPECTED = {
    'a weakref callback':
        [['Exception ignored while calling weakref callback <function '
          'callback_raising.<locals>.callback at 0x>:',
          'Traceback (most recent call last):',
          '  File "F", line 76, in callback',
          '    inner(exc)',
          '  File "F", line 71, in inner',
          '    raise exc',
          'ValueError: boom'],
         ''],
    'a class of this module':
        ["Mine: ('a', 1)"],
    'its module is written':
        True,
    'no message':
        'KeyError: ',
    'two lines':
        ['ValueError: one', 'two'],
    'str fails':
        'Unprintable: <exception str() failed>',
    'neither a cause nor a note is written':
        ['Exception ignored while calling weakref callback <function '
         'callback_raising.<locals>.callback at 0x>:',
         'Traceback (most recent call last):',
         '  File "F", line 76, in callback',
         '    inner(exc)',
         '  File "F", line 71, in inner',
         '    raise exc',
         'ValueError: second'],
    'frames that repeat':
        {3: ['  File "F", line 125, in recursing',
             '    recursing(n - 1)',
             '  File "F", line 125, in recursing',
             '    recursing(n - 1)',
             '  File "F", line 127, in recursing',
             '    inner(ValueError("deep"))',
             '  File "F", line 71, in inner',
             '    raise exc',
             'ValueError: deep'],
         4: ['    recursing(n - 1)',
             '  File "F", line 125, in recursing',
             '    recursing(n - 1)',
             '  [Previous line repeated 1 more time]',
             '  File "F", line 127, in recursing',
             '    inner(ValueError("deep"))',
             '  File "F", line 71, in inner',
             '    raise exc',
             'ValueError: deep'],
         5: ['    recursing(n - 1)',
             '  File "F", line 125, in recursing',
             '    recursing(n - 1)',
             '  [Previous line repeated 2 more times]',
             '  File "F", line 127, in recursing',
             '    inner(ValueError("deep"))',
             '  File "F", line 71, in inner',
             '    raise exc',
             'ValueError: deep'],
         9: ['    recursing(n - 1)',
             '  File "F", line 125, in recursing',
             '    recursing(n - 1)',
             '  [Previous line repeated 6 more times]',
             '  File "F", line 127, in recursing',
             '    inner(ValueError("deep"))',
             '  File "F", line 71, in inner',
             '    raise exc',
             'ValueError: deep']},
    'an exception raised before':
        ['Exception ignored while calling weakref callback <function '
         'callback_raising.<locals>.callback at 0x>:',
         'Traceback (most recent call last):',
         '  File "F", line 76, in callback',
         '    inner(exc)',
         '  File "F", line 71, in inner',
         '    raise exc',
         '  File "F", line 155, in raised_before',
         '    inner(err)',
         '  File "F", line 71, in inner',
         '    raise exc',
         'ValueError: again'],
    'at most 1000 frames':
        [2003,
         ['Exception ignored while calling weakref callback <function '
          'callback_raising.<locals>.callback at 0x>:',
          'Traceback (most recent call last):',
          '  File "F", line 2, in raised_before',
          '    ']],
    'sys.tracebacklimit':
        {"'2'": ['Traceback (most recent call last):',
                 '  File "F", line 133, in <lambda>',
                 '    ref = weakref.ref(x, lambda ref: recursing(n))',
                 '  File "F", line 125, in recursing',
                 '    recursing(n - 1)',
                 '  File "F", line 127, in recursing',
                 '    inner(ValueError("deep"))',
                 '  File "F", line 71, in inner',
                 '    raise exc',
                 'ValueError: deep'],
         '-1': ['ValueError: deep'],
         '-1000000000000000000000000000000': ['ValueError: deep'],
         '0': ['ValueError: deep'],
         '1': ['Traceback (most recent call last):',
               '  File "F", line 71, in inner',
               '    raise exc',
               'ValueError: deep'],
         '1000000000000000000000000000000': ['Traceback (most recent call '
                                             'last):',
                                             '  File "F", line 133, in '
                                             '<lambda>',
                                             '    ref = weakref.ref(x, '
                                             'lambda ref: recursing(n))',
                                             '  File "F", line 125, in '
                                             'recursing',
                                             '    recursing(n - 1)',
                                             '  File "F", line 127, in '
                                             'recursing',
                                             '    inner(ValueError("deep"))',
                                             '  File "F", line 71, in inner',
                                             '    raise exc',
                                             'ValueError: deep'],
         '2': ['Traceback (most recent call last):',
               '  File "F", line 127, in recursing',
               '    inner(ValueError("deep"))',
               '  File "F", line 71, in inner',
               '    raise exc',
               'ValueError: deep'],
         '2.5': ['Traceback (most recent call last):',
                 '  File "F", line 133, in <lambda>',
                 '    ref = weakref.ref(x, lambda ref: recursing(n))',
                 '  File "F", line 125, in recursing',
                 '    recursing(n - 1)',
                 '  File "F", line 127, in recursing',
                 '    inner(ValueError("deep"))',
                 '  File "F", line 71, in inner',
                 '    raise exc',
                 'ValueError: deep'],
         'False': ['ValueError: deep'],
         'None': ['Traceback (most recent call last):',
                  '  File "F", line 133, in <lambda>',
                  '    ref = weakref.ref(x, lambda ref: recursing(n))',
                  '  File "F", line 125, in recursing',
                  '    recursing(n - 1)',
                  '  File "F", line 127, in recursing',
                  '    inner(ValueError("deep"))',
                  '  File "F", line 71, in inner',
                  '    raise exc',
                  'ValueError: deep'],
         'True': ['Traceback (most recent call last):',
                  '  File "F", line 71, in inner',
                  '    raise exc',
                  'ValueError: deep']},
    'a generator':
        ['Exception ignored while closing generator <generator object '
         'generator at 0x>:',
         'Traceback (most recent call last):',
         'FileNotFoundError: [Errno 2] gone'],
    'a thread':
        ['Exception ignored in thread started by <function '
         'in_a_thread.<locals>.work at 0x>:',
         'Traceback (most recent call last):',
         '  File "F", line 192, in work',
         '    inner(ZeroDivisionError("in a thread"))',
         '  File "F", line 71, in inner',
         '    raise exc',
         'ZeroDivisionError: in a thread'],
    'stderr is None':
        'None',
    'there is no stderr':
        'None',
    'stderr cannot be written':
        ['OSError', 'cannot write'],
    'stderr has no flush':
        [['AttributeError', "'NoFlush' object has no attribute 'flush'"],
         'ValueError: again'],
    'stderr is flushed once':
        ['None', 1],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        import pprint
        for k in r:
            print('    %r:' % k)
            text = pprint.pformat(r[k], width=70)
            print('        ' + text.replace('\n', '\n        ') + ',')
        sys.exit(0)
    for k in sorted(EXPECTED):
        actual = r[k]
        print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'DIFF', k, actual))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-4s %s is not in EXPECTED' % ('DIFF', extra))

"""A str holding a lone surrogate reaches stderr, and an exception whose
message holds one has a str() (#2976).

CPython's sys.stderr uses errors='backslashreplace', so it writes such a str
with ``\\udc80'' escapes, and its traceback printing depends on that.  Grail's
answered 'strict', its write() refused the str as ``write() argument must be
str, not str'', print() and str(exc) raised NotImplementedError, and a
traceback read ``ValueError: <exception str() failed>''.

stdout keeps 'strict', CPython's handler under a UTF-8 locale: there a write
of such a str raises UnicodeEncodeError before writing anything.  A CPython
whose stdout is not strict (the C locale's surrogateescape) cannot show that,
so those rows answer what strict gives.

Lines written to stderr here start with ``(stderr)'', which the fixture
checker does not read as a result.

EXPECTED is CPython 3.14's output, printed by ``--emit''; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import io
import sys
import traceback

r = {}


def err(thunk):
    try:
        v = thunk()
        return (type(v).__name__, ascii(v))
    except Exception as e:
        return '%s: %s' % (type(e).__name__, ascii(str(e)))


def raised(exc):
    try:
        raise exc
    except BaseException as e:
        return e


class Recorder:
    def __init__(self):
        self.calls = []

    def write(self, s):
        self.calls.append(s)
        return len(s)


def recorded(*args, **kwargs):
    rec = Recorder()
    print(*args, file=rec, **kwargs)
    return rec.calls


def into_stringio(*args, **kwargs):
    f = io.StringIO()
    print(*args, file=f, **kwargs)
    return f.getvalue()


# What a strict UTF-8 stdout raises for ``x\udc80'' and for the first piece
# of ``print('x\udc80', 'b')''.
STRICT_WRITE = ('UnicodeEncodeError', 'utf-8', 'x\udc80', 1, 2,
                'surrogates not allowed',
                "'utf-8' codec can't encode character '\\udc80' in position 1: surrogates not allowed")
STRICT_PRINT = ('UnicodeEncodeError', 'utf-8', '\udc80b', 0, 1,
                'surrogates not allowed',
                "'utf-8' codec can't encode character '\\udc80' in position 0: surrogates not allowed")


def strict_stdout(thunk, strict_answer):
    if sys.stdout.errors != 'strict':
        return ascii(strict_answer)
    try:
        thunk()
    except UnicodeEncodeError as e:
        return ascii((type(e).__name__, e.encoding, e.object, e.start, e.end,
                      e.reason, str(e)))
    except Exception as e:
        return '%s: %s' % (type(e).__name__, ascii(str(e)))
    return 'wrote'


# --- the streams' error handlers
r['sys.stderr.errors'] = sys.stderr.errors
r['sys.__stderr__.errors'] = sys.__stderr__.errors
r['stdout is strict or C-locale'] = sys.stdout.errors in ('strict', 'surrogateescape')

# --- writing to stderr
r['stderr.write answers the length'] = err(
    lambda: sys.stderr.write('(stderr) write x\udc80\n'))
r['stderr.write, two surrogates'] = err(
    lambda: sys.stderr.write('(stderr) write \udc80\ud800\n'))
r['stderr.writelines'] = err(
    lambda: sys.stderr.writelines(['(stderr) writelines \udc80', '\n']))
r['print to stderr'] = err(lambda: print('(stderr) print x\udc80', file=sys.stderr))
r['print to stderr, surrogate sep'] = err(
    lambda: print('(stderr) sep', 'b', sep='\udc80', file=sys.stderr))
r['print to stderr, surrogate end'] = err(
    lambda: print('(stderr) end', end='\udc80\n', file=sys.stderr))
r['print to __stderr__'] = err(
    lambda: print('(stderr) dunder x\udc80', file=sys.__stderr__))
r['stderr.write of an int'] = err(lambda: sys.stderr.write(5))
r['stderr.write of bytes'] = err(lambda: sys.stderr.write(b'x'))

# --- print through a file object's own write
r['print to StringIO'] = err(lambda: into_stringio('a', 'x\udc80'))
r['print to StringIO, surrogate sep and end'] = err(
    lambda: into_stringio('a', 'b', sep='\udc80', end='\udc81'))
r['print writes each piece'] = err(lambda: recorded('a', 'x\udc80'))
r['print writes each piece, surrogate end'] = err(
    lambda: recorded('a', end='\udc80'))
r['print, sep not a str'] = err(lambda: print('a', sep=5, file=io.StringIO()))

# --- strict stdout refuses
r['stdout.write raises UnicodeEncodeError'] = strict_stdout(
    lambda: sys.stdout.write('x\udc80'), STRICT_WRITE)
r['print to stdout raises UnicodeEncodeError'] = strict_stdout(
    lambda: print('\udc80b', 'c'), STRICT_PRINT)

# --- str() of an exception
r['str(ValueError(s))'] = err(lambda: str(ValueError('C x\udc80')))
r['str(Exception(lone))'] = err(lambda: str(Exception('\udc80')))
r['args[0]'] = err(lambda: ValueError('x\udc80').args[0])
r['repr(ValueError(s))'] = err(lambda: repr(ValueError('x\udc80')))
r['f-string of the exception'] = err(lambda: f"{ValueError('x\udc80')}")
r['%s of the exception'] = err(lambda: '%s' % ValueError('x\udc80'))
r['str(KeyError(s))'] = err(lambda: str(KeyError('x\udc80')))
r['str of two args'] = err(lambda: str(ValueError('x\udc80', 1)))
r['str of a raised one'] = err(lambda: str(raised(ValueError('y\udc80'))))
r['str of a user subclass'] = err(
    lambda: str(type('MyError', (Exception,), {})('z\udc80')))

# --- tracebacks
r['format_exception_only'] = err(
    lambda: traceback.format_exception_only(ValueError('F x\udc80')))
r['format_exception, last line'] = err(
    lambda: traceback.format_exception(raised(ValueError('D x\udc80')))[-1])
r['TracebackException, last line'] = err(
    lambda: list(traceback.TracebackException.from_exception(
        raised(ValueError('T x\udc80'))).format())[-1])


def print_exc_into_stringio():
    f = io.StringIO()
    try:
        raise ValueError('P x\udc80')
    except ValueError:
        traceback.print_exc(file=f)
    return f.getvalue().splitlines()[-1]


def print_exc_to_stderr():
    try:
        raise ValueError('(stderr) print_exc x\udc80')
    except ValueError:
        return traceback.print_exc()


def excepthook_to_stderr():
    e = raised(ValueError('(stderr) excepthook x\udc80'))
    return sys.excepthook(type(e), e, e.__traceback__)


r['print_exc into StringIO'] = err(print_exc_into_stringio)
r['print_exc to stderr'] = err(print_exc_to_stderr)
r['sys.excepthook to stderr'] = err(excepthook_to_stderr)


EXPECTED = {
    'sys.stderr.errors': 'backslashreplace',
    'sys.__stderr__.errors': 'backslashreplace',
    'stdout is strict or C-locale': True,
    'stderr.write answers the length': ('int', '18'),
    'stderr.write, two surrogates': ('int', '18'),
    'stderr.writelines': ('NoneType', 'None'),
    'print to stderr': ('NoneType', 'None'),
    'print to stderr, surrogate sep': ('NoneType', 'None'),
    'print to stderr, surrogate end': ('NoneType', 'None'),
    'print to __stderr__': ('NoneType', 'None'),
    'stderr.write of an int': "TypeError: 'write() argument must be str, not int'",
    'stderr.write of bytes': "TypeError: 'write() argument must be str, not bytes'",
    'print to StringIO': ('str', "'a x\\udc80\\n'"),
    'print to StringIO, surrogate sep and end': ('str', "'a\\udc80b\\udc81'"),
    'print writes each piece': ('list', "['a', ' ', 'x\\udc80', '\\n']"),
    'print writes each piece, surrogate end': ('list', "['a', '\\udc80']"),
    'print, sep not a str': "TypeError: 'sep must be None or a string, not int'",
    'stdout.write raises UnicodeEncodeError': '(\'UnicodeEncodeError\', \'utf-8\', \'x\\udc80\', 1, 2, \'surrogates not allowed\', "\'utf-8\' codec can\'t encode character \'\\\\udc80\' in position 1: surrogates not allowed")',
    'print to stdout raises UnicodeEncodeError': '(\'UnicodeEncodeError\', \'utf-8\', \'\\udc80b\', 0, 1, \'surrogates not allowed\', "\'utf-8\' codec can\'t encode character \'\\\\udc80\' in position 0: surrogates not allowed")',
    'str(ValueError(s))': ('str', "'C x\\udc80'"),
    'str(Exception(lone))': ('str', "'\\udc80'"),
    'args[0]': ('str', "'x\\udc80'"),
    'repr(ValueError(s))': ('str', '"ValueError(\'x\\\\udc80\')"'),
    'f-string of the exception': ('str', "'x\\udc80'"),
    '%s of the exception': ('str', "'x\\udc80'"),
    'str(KeyError(s))': ('str', '"\'x\\\\udc80\'"'),
    'str of two args': ('str', '"(\'x\\\\udc80\', 1)"'),
    'str of a raised one': ('str', "'y\\udc80'"),
    'str of a user subclass': ('str', "'z\\udc80'"),
    'format_exception_only': ('list', "['ValueError: F x\\udc80\\n']"),
    'format_exception, last line': ('str', "'ValueError: D x\\udc80\\n'"),
    'TracebackException, last line': ('str', "'ValueError: T x\\udc80\\n'"),
    'print_exc into StringIO': ('str', "'ValueError: P x\\udc80'"),
    'print_exc to stderr': ('NoneType', 'None'),
    'sys.excepthook to stderr': ('NoneType', 'None'),
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in r.items()}


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k, v in RESULTS.items():
            print('%-4s %s' % ('OK' if v is True else 'FAIL', k), '' if v is True else v)

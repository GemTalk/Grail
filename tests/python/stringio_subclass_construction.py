"""Constructing a subclass of io.StringIO or io.BytesIO, as CPython builds it.

CPython's stringio_new and bytesio_new ignore their arguments; only __init__
reads them.  Grail took a subclass's first positional argument for the
initial value whatever the subclass's own __init__ did with it, so
test_urllib2's ``MockResponse(io.StringIO)``, which takes (code, msg, headers,
data) and calls ``io.StringIO.__init__(self, data)``, was refused with
``initial_value must be str or None, not int``.  A subclass without an
__init__ of its own could pass only the one positional argument: StringIO's
newline was refused and either keyword was dropped.

An explicit ``cls.__new__(cls, x)`` allocates cls and ignores x, as CPython
does.

Not checked here:
- A subclass whose __init__ never calls the base __init__ answers an empty
  stream; CPython raises ``I/O operation on uninitialized object``.
- ``StringIO.__new__(cls, a, b, c)`` and ``BytesIO.__new__(cls, a, b)``, with
  more extra arguments than that, are refused with an arity error where
  CPython ignores them (#2793).

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import copy
import io
import pickle
import sys

r = {}


def outcome(f):
    try:
        return repr(f())
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class Response(io.StringIO):
    def __init__(self, code, msg, data):
        io.StringIO.__init__(self, data)
        self.code = code


class BytesResponse(io.BytesIO):
    def __init__(self, code, data):
        io.BytesIO.__init__(self, data)
        self.code = code


class KeywordOnly(io.StringIO):
    def __init__(self, *, value):
        super().__init__(value)


class Plain(io.StringIO):
    pass


class PlainBytes(io.BytesIO):
    pass


def newlines_of(stream):
    return (stream.getvalue(), stream.newlines)


r['own __init__ takes other arguments'] = outcome(
    lambda: (lambda s: (s.code, s.read()))(Response(200, 'OK', 'body')))
r['BytesIO: own __init__ takes other arguments'] = outcome(
    lambda: (lambda s: (s.code, s.read()))(BytesResponse(200, b'body')))
r['own keyword-only __init__'] = outcome(lambda: KeywordOnly(value='x').read())
r['plain subclass, no argument'] = outcome(lambda: Plain().getvalue())
r['plain subclass, initial value'] = outcome(lambda: Plain('x').getvalue())
r['plain subclass, initial_value='] = outcome(lambda: Plain(initial_value='y').getvalue())
r['plain subclass, newline None'] = outcome(lambda: newlines_of(Plain('a\r\nb', None)))
r['plain subclass, newline='] = outcome(lambda: newlines_of(Plain('a\nb', newline='\r\n')))
r['plain subclass, three arguments'] = outcome(lambda: Plain('a', None, 3))
r['plain subclass, an int'] = outcome(lambda: Plain(5))
r['plain subclass, unknown keyword'] = outcome(lambda: Plain(bad=1))
r['plain subclass, its type'] = outcome(lambda: type(Plain('x')).__name__)
r['BytesIO: plain subclass, no argument'] = outcome(lambda: PlainBytes().getvalue())
r['BytesIO: plain subclass, initial bytes'] = outcome(lambda: PlainBytes(b'x').getvalue())
r['BytesIO: plain subclass, initial_bytes='] = outcome(
    lambda: PlainBytes(initial_bytes=b'y').getvalue())
r['BytesIO: plain subclass, two arguments'] = outcome(lambda: PlainBytes(b'a', 2))
r['BytesIO: plain subclass, a str'] = outcome(lambda: PlainBytes('s'))
r['copy of a plain subclass'] = outcome(lambda: copy.copy(Plain('z')).getvalue())
r['pickle of a BytesIO'] = outcome(
    lambda: pickle.loads(pickle.dumps(io.BytesIO(b'q'))).getvalue())
for cls in (io.StringIO, Plain, io.BytesIO, PlainBytes):
    r['%s.__new__(cls)' % cls.__name__] = outcome(lambda: type(cls.__new__(cls)).__name__)
    r['%s.__new__(cls, 5)' % cls.__name__] = outcome(lambda: type(cls.__new__(cls, 5)).__name__)
for cls in (io.StringIO, Plain):
    r['%s.__new__(cls, 5, 6)' % cls.__name__] = outcome(
        lambda: type(cls.__new__(cls, 5, 6)).__name__)

EXPECTED = {
    'BytesIO.__new__(cls)': "'BytesIO'",
    'BytesIO.__new__(cls, 5)': "'BytesIO'",
    'BytesIO: own __init__ takes other arguments': "(200, b'body')",
    'BytesIO: plain subclass, a str': "TypeError: a bytes-like object is required, not 'str'",
    'BytesIO: plain subclass, initial bytes': "b'x'",
    'BytesIO: plain subclass, initial_bytes=': "b'y'",
    'BytesIO: plain subclass, no argument': "b''",
    'BytesIO: plain subclass, two arguments': 'TypeError: BytesIO() takes at most 1 argument (2 given)',
    'Plain.__new__(cls)': "'Plain'",
    'Plain.__new__(cls, 5)': "'Plain'",
    'Plain.__new__(cls, 5, 6)': "'Plain'",
    'PlainBytes.__new__(cls)': "'PlainBytes'",
    'PlainBytes.__new__(cls, 5)': "'PlainBytes'",
    'StringIO.__new__(cls)': "'StringIO'",
    'StringIO.__new__(cls, 5)': "'StringIO'",
    'StringIO.__new__(cls, 5, 6)': "'StringIO'",
    'copy of a plain subclass': "'z'",
    'own __init__ takes other arguments': "(200, 'body')",
    'own keyword-only __init__': "'x'",
    'pickle of a BytesIO': "b'q'",
    'plain subclass, an int': 'TypeError: initial_value must be str or None, not int',
    'plain subclass, initial value': "'x'",
    'plain subclass, initial_value=': "'y'",
    'plain subclass, its type': "'Plain'",
    'plain subclass, newline None': "('a\\nb', '\\r\\n')",
    'plain subclass, newline=': "('a\\r\\nb', None)",
    'plain subclass, no argument': "''",
    'plain subclass, three arguments': 'TypeError: StringIO() takes at most 2 arguments (3 given)',
    'plain subclass, unknown keyword': "TypeError: StringIO() got an unexpected keyword argument 'bad'",
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)

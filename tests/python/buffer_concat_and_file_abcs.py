"""Two runtime gaps CPython's http.client found: bytes + a buffer, and files as io ABCs.

``bytes.__add__`` took only bytes, where CPython's ``bytes_concat`` reads its
operand through the buffer protocol: ``b'' + memoryview(x)`` and
``b'' + array.array(...)`` concatenate.  http.client's ``send()`` falls back
to sending an iterable item by item when ``sendall`` raises TypeError, so a
socket whose ``sendall`` does ``data += chunk`` was sent an array's items as
ints (test_httplib test_send).

The files ``open()`` answers were not instances of any io ABC, not even
``io.IOBase``.  http.client encodes a text-file body only ``if
isinstance(f, io.TextIOBase)``, so a text file's str went out unencoded
(test_httplib test_text_file_body).

Not checked: a binary file is not yet an ``io.BufferedIOBase``, which
CPython's BufferedReader is.  Grail's text-file class is a subclass of its
binary one, so registering that would make every text file claim to be
buffered binary too.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import array
import http.client
import io
import os
import sys
import tempfile

r = {}


def outcome(f):
    try:
        return repr(f())
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class OnlyBytesDunder:
    def __bytes__(self):
        return b'no buffer'


def iadd_array():
    data = b'a'
    data += array.array('B', b'xy')
    return data


r['bytes + array'] = outcome(lambda: b'a' + array.array('b', b'xy'))
r['bytes + memoryview'] = outcome(lambda: b'a' + memoryview(b'xy'))
r['bytes + bytearray'] = outcome(lambda: b'a' + bytearray(b'xy'))
r['bytearray + array'] = outcome(lambda: bytearray(b'a') + array.array('b', b'xy'))
r['bytearray + memoryview'] = outcome(lambda: bytearray(b'a') + memoryview(b'xy'))
r['bytes += array'] = outcome(iadd_array)
r['bytes + str refuses'] = outcome(lambda: b'a' + 'x')
r['bytes + int refuses'] = outcome(lambda: b'a' + 1)
r['bytes + a __bytes__ without a buffer refuses'] = outcome(lambda: b'a' + OnlyBytesDunder())


def abcs(f):
    return [n for n in ('IOBase', 'RawIOBase', 'TextIOBase') if isinstance(f, getattr(io, n))]


path = os.path.join(tempfile.mkdtemp(), 'abcs.txt')
with open(path, 'w', encoding='utf-8') as f:
    f.write('body')
    r['text file written'] = abcs(f)
with open(path, encoding='utf-8') as f:
    r['text file read'] = abcs(f)
    r['text file is not buffered binary'] = not isinstance(f, io.BufferedIOBase)
    r['http.client takes it for text'] = http.client.HTTPConnection._is_textIO(f)
with open(path, 'rb') as f:
    r['binary file read'] = abcs(f)
with open(path, 'wb') as f:
    r['binary file written'] = abcs(f)
os.remove(path)
os.rmdir(os.path.dirname(path))

EXPECTED = {
    'binary file read': ['IOBase'],
    'binary file written': ['IOBase'],
    'bytearray + array': "bytearray(b'axy')",
    'bytearray + memoryview': "bytearray(b'axy')",
    'bytes + a __bytes__ without a buffer refuses': "TypeError: can't concat OnlyBytesDunder to bytes",
    'bytes + array': "b'axy'",
    'bytes + bytearray': "b'axy'",
    'bytes + int refuses': "TypeError: can't concat int to bytes",
    'bytes + memoryview': "b'axy'",
    'bytes + str refuses': "TypeError: can't concat str to bytes",
    'bytes += array': "b'axy'",
    'http.client takes it for text': True,
    'text file is not buffered binary': True,
    'text file read': ['IOBase', 'TextIOBase'],
    'text file written': ['IOBase', 'TextIOBase'],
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

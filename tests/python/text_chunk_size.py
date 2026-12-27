"""A text file open() returns has ``_CHUNK_SIZE``, readable and settable.

CPython's TextIOWrapper reads its buffer in chunks of ``_CHUNK_SIZE`` bytes,
8192 by default, and lets a program change it: a strictly positive integer,
refused otherwise, and never deleted.  CPython's test_io reads it to size its
seeking tests and sets it to exercise them (CTextIOWrapperTest.test_seeking,
test_seeking_too, PyTextIOWrapperTest.test_seeking).

Grail's text file had no such attribute, so every one of those tests stopped
at AttributeError before it began (#3247).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import io
import os
import shutil
import sys
import tempfile

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def message(f):
    """f's exception, as its type name and text."""
    try:
        f()
    except Exception as e:
        return (type(e).__name__, str(e))
    return 'no error'


d = tempfile.mkdtemp()
fn = os.path.join(d, 'f')
with open(fn, 'wb') as f:
    f.write(b'\xe0\xbf\xbf\n' + b'a' * 20 + b'\n')


def reading():
    with open(fn, encoding='utf-8') as f:
        return f._CHUNK_SIZE


r['a text file reads 8192'] = outcome(reading)


def writing():
    with open(os.path.join(d, 'w'), 'w', encoding='utf-8') as f:
        return f._CHUNK_SIZE


r['a text file open for writing reads 8192'] = outcome(writing)


def set_then_read():
    with open(fn, encoding='utf-8') as f:
        f._CHUNK_SIZE = 2
        size = f._CHUNK_SIZE
        line = f.readline()
        return (size, line, f.tell(), f.readline(), f.read())


r['a set size reads back and reading goes on'] = outcome(set_then_read)


def refusal(value):
    def f():
        with open(fn, encoding='utf-8') as t:
            got = message(lambda: setattr(t, '_CHUNK_SIZE', value))
            return (got, t._CHUNK_SIZE)
    return outcome(f)


r['refused sizes'] = [refusal(v) for v in (0, -1, 2.5, '4', None, 2 ** 100)]


class Idx:
    def __index__(self):
        return 16


def accepted(value):
    def f():
        with open(fn, encoding='utf-8') as t:
            t._CHUNK_SIZE = value
            got = t._CHUNK_SIZE
            return (got, type(got).__name__)
    return outcome(f)


r['accepted sizes'] = [accepted(v) for v in (1, True, Idx(), 2 ** 40)]


def delete():
    with open(fn, encoding='utf-8') as f:
        return (message(lambda: delattr(f, '_CHUNK_SIZE')), f._CHUNK_SIZE)


r['delete is refused'] = outcome(delete)


def closed():
    f = open(fn, encoding='utf-8')
    f._CHUNK_SIZE = 64
    f.close()
    return (outcome(lambda: f._CHUNK_SIZE),
            message(lambda: setattr(f, '_CHUNK_SIZE', 32)))


r['a closed text file'] = outcome(closed)


def detached():
    f = open(fn, encoding='utf-8')
    b = f.detach()
    try:
        return (message(lambda: f._CHUNK_SIZE),
                message(lambda: setattr(f, '_CHUNK_SIZE', 32)))
    finally:
        b.close()


r['a detached text file'] = outcome(detached)


def binary():
    with open(fn, 'rb') as f:
        return hasattr(f, '_CHUNK_SIZE')


r['a binary file has none'] = outcome(binary)


def seeking():
    # CPython's test_io test_seeking, at a size that fits this file.
    prefix = 'a' * 6
    data = (prefix + '\u8888\n').encode('utf-8') * 2
    p = os.path.join(d, 's')
    with open(p, 'wb') as f:
        f.write(data)
    with open(p, encoding='utf-8') as f:
        f._CHUNK_SIZE = 8
        s = f.read(len(prefix))
        return (s, f.tell(), f.readline(), f.readline())


r['seeking with a small chunk size'] = outcome(seeking)

shutil.rmtree(d)


EXPECTED = {
    'a binary file has none': False,
    'a closed text file': (64, 'no error'),
    'a detached text file': (('ValueError', 'underlying buffer has been detached'), ('ValueError', 'underlying buffer has been detached')),
    'a set size reads back and reading goes on': (2, '\u0fff\n', 4, 'aaaaaaaaaaaaaaaaaaaa\n', ''),
    'a text file open for writing reads 8192': 8192,
    'a text file reads 8192': 8192,
    'accepted sizes': [(1, 'int'), (1, 'int'), (16, 'int'), (1099511627776, 'int')],
    'delete is refused': (('AttributeError', "attribute '_CHUNK_SIZE' of '_io.TextIOWrapper' objects cannot be deleted"), 8192),
    'refused sizes': [(('ValueError', 'a strictly positive integer is required'), 8192), (('ValueError', 'a strictly positive integer is required'), 8192), (('TypeError', "'float' object cannot be interpreted as an integer"), 8192), (('TypeError', "'str' object cannot be interpreted as an integer"), 8192), (('TypeError', "'NoneType' object cannot be interpreted as an integer"), 8192), (('ValueError', "cannot fit 'int' into an index-sized integer"), 8192)],
    'seeking with a small chunk size': ('aaaaaa', 6, '袈\n', 'aaaaaa袈\n'),
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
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

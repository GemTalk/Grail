"""bytes * n and bytearray *= n copy the source by doubling (#2968).

Both copied the result a byte at a time, about 32 ns a byte, so
``b'x' * (1 << 20)'' took 33 ms where CPython takes tens of microseconds,
and ``bytearray *= n'' first copied the bytearray byte by byte and then
extended it n - 1 times.  Now the source goes in with one primitive copy and
the result doubles what it holds, copying from itself, until it is full.

What must not change is every answer: each count from negative to large,
with empty, one-byte and longer sources, counts that are not a power of
two, so the last copy is partial; the reflected ``n * b''; an __index__
count; the result types for subclasses, and ``b * 1'' handing back an exact
bytes itself; the refusals of a float, a str and a count past sys.maxsize;
and, for ``*='', the same object answered, and a resize refused while a
buffer is exported, but ``*= 1'' and a repeat of an empty bytearray
allowed.  The last rows time a 1 MB repeat against slicing 1 MB, which
is one primitive copy: about the same in CPython, and no longer several
hundred times as long here.

EXPECTED is CPython 3.14's output, printed by ``--emit''; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import sys
import time

r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


SMALL = (b'', b'a', b'ab', b'abc')
COUNTS = (-2, 0, 1, 2, 3, 7)


def times(make):
    return [make(src, n) for src in SMALL for n in COUNTS]


def bytearray_times(src, n):
    return bytearray(src) * n


def bytearray_in_place(src, n):
    b = bytearray(src)
    before = b
    b *= n
    return (b, b is before)


t('bytes * n', lambda: times(lambda src, n: src * n))
t('n * bytes', lambda: times(lambda src, n: n * src))
t('bytearray * n', lambda: times(bytearray_times))
t('bytearray *= n answers the same object', lambda: times(bytearray_in_place))

# Counts that are not a power of two leave a partial last copy.
LARGE = ((bytes(range(256)), 1000), (b'abc', 4097), (b'z', 1 << 14), (b'0123456', 1001), (b'xy', 65))


def every_copy(got, src, n):
    size = len(src)
    return (len(got), len(got) == size * n and all(got[k * size:(k + 1) * size] == src for k in range(n)))


def large(make):
    return [every_copy(make(src, n), src, n) for src, n in LARGE]


def in_place(src, n):
    b = bytearray(src)
    b *= n
    return b


t('a large bytes * n is every copy of the source', lambda: large(lambda src, n: src * n))
t('a large bytearray * n is every copy of the source', lambda: large(bytearray_times))
t('a large bytearray *= n is every copy of the source', lambda: large(in_place))


class B(bytes):
    pass


class BA(bytearray):
    pass


def result_types():
    exact = b'ab'
    sub = B(b'ab')
    ba = BA(b'ab')
    grown = BA(b'ab')
    grown *= 2
    return [type(exact * 1).__name__, exact * 1 is exact, type(sub * 3).__name__, type(sub * 1).__name__,
            sub * 1 is sub, type(ba * 2).__name__, type(ba * 1).__name__, ba * 1 is ba,
            type(grown).__name__, bytes(grown)]


t('result types and identity', result_types)


class Three:
    def __index__(self):
        return 3


t('an __index__ count', lambda: (b'ab' * Three(), bytearray(b'ab') * Three()))
t('a float count is refused', lambda: b'ab' * 2.0)
t('a str count is refused', lambda: b'ab' * 'x')
t('a count past sys.maxsize is refused', lambda: b'ab' * (sys.maxsize + 1))
t('a result past sys.maxsize is refused', lambda: b'ab' * sys.maxsize)


def in_place_float():
    b = bytearray(b'ab')
    try:
        b *= 2.0
    except TypeError as e:
        return 'TypeError: %s; still %r' % (e, bytes(b))


t('bytearray *= a float is refused', in_place_float)


def under_export(count, start=b'ab'):
    b = bytearray(start)
    with memoryview(b):
        try:
            b *= count
            outcome = 'allowed'
        except BufferError as e:
            outcome = 'BufferError: %s' % e
    return '%s; now %r' % (outcome, bytes(b))


t('under a live export only a resize is refused',
  lambda: [under_export(2), under_export(0), under_export(-1), under_export(1), under_export(3, b'')])

MB = 1 << 20


def best_of(thunk):
    best = None
    for _ in range(5):
        start = time.perf_counter()
        for _ in range(4):
            thunk()
        took = time.perf_counter() - start
        best = took if best is None else min(best, took)
    return best


ONE = b'x'
KB = bytes(range(256)) * 4
BIG = bytes(range(256)) * 4097


def about_a_slice(thunk):
    # Several hundred times a 1 MB slice, which is one primitive copy, while
    # every byte was copied one at a time; about the same once the copies
    # double.  (Allocating 1 MB is no yardstick: GemStone does it lazily.)
    # The machine's speed cancels out.
    return best_of(thunk) < 20 * best_of(lambda: BIG[1024:])


t('a 1 MB repeat of one byte costs about a 1 MB slice', lambda: about_a_slice(lambda: ONE * MB))
t('a 1 MB repeat of 1 KB costs about a 1 MB slice', lambda: about_a_slice(lambda: KB * 1024))
t('a 1 MB bytearray *= costs about a 1 MB slice',
  lambda: about_a_slice(lambda: bytearray(KB).__imul__(1024)))


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'a 1 MB bytearray *= costs about a 1 MB slice': 'True',
    'a 1 MB repeat of 1 KB costs about a 1 MB slice': 'True',
    'a 1 MB repeat of one byte costs about a 1 MB slice': 'True',
    'a count past sys.maxsize is refused': "OverflowError: cannot fit 'int' into an index-sized integer",
    'a float count is refused': "TypeError: can't multiply sequence by non-int of type 'float'",
    'a large bytearray * n is every copy of the source': '[(256000, True), (12291, True), (16384, True), (7007, True), (130, True)]',
    'a large bytearray *= n is every copy of the source': '[(256000, True), (12291, True), (16384, True), (7007, True), (130, True)]',
    'a large bytes * n is every copy of the source': '[(256000, True), (12291, True), (16384, True), (7007, True), (130, True)]',
    'a result past sys.maxsize is refused': 'OverflowError: repeated bytes are too long',
    'a str count is refused': "TypeError: can't multiply sequence by non-int of type 'str'",
    'an __index__ count': "(b'ababab', bytearray(b'ababab'))",
    'bytearray * n': "[bytearray(b''), bytearray(b''), bytearray(b''), bytearray(b''), bytearray(b''), bytearray(b''), bytearray(b''), bytearray(b''), bytearray(b'a'), bytearray(b'aa'), bytearray(b'aaa'), bytearray(b'aaaaaaa'), bytearray(b''), bytearray(b''), bytearray(b'ab'), bytearray(b'abab'), bytearray(b'ababab'), bytearray(b'ababababababab'), bytearray(b''), bytearray(b''), bytearray(b'abc'), bytearray(b'abcabc'), bytearray(b'abcabcabc'), bytearray(b'abcabcabcabcabcabcabc')]",
    'bytearray *= a float is refused': '"TypeError: can\'t multiply sequence by non-int of type \'float\'; still b\'ab\'"',
    'bytearray *= n answers the same object': "[(bytearray(b''), True), (bytearray(b''), True), (bytearray(b''), True), (bytearray(b''), True), (bytearray(b''), True), (bytearray(b''), True), (bytearray(b''), True), (bytearray(b''), True), (bytearray(b'a'), True), (bytearray(b'aa'), True), (bytearray(b'aaa'), True), (bytearray(b'aaaaaaa'), True), (bytearray(b''), True), (bytearray(b''), True), (bytearray(b'ab'), True), (bytearray(b'abab'), True), (bytearray(b'ababab'), True), (bytearray(b'ababababababab'), True), (bytearray(b''), True), (bytearray(b''), True), (bytearray(b'abc'), True), (bytearray(b'abcabc'), True), (bytearray(b'abcabcabc'), True), (bytearray(b'abcabcabcabcabcabcabc'), True)]",
    'bytes * n': "[b'', b'', b'', b'', b'', b'', b'', b'', b'a', b'aa', b'aaa', b'aaaaaaa', b'', b'', b'ab', b'abab', b'ababab', b'ababababababab', b'', b'', b'abc', b'abcabc', b'abcabcabc', b'abcabcabcabcabcabcabc']",
    'n * bytes': "[b'', b'', b'', b'', b'', b'', b'', b'', b'a', b'aa', b'aaa', b'aaaaaaa', b'', b'', b'ab', b'abab', b'ababab', b'ababababababab', b'', b'', b'abc', b'abcabc', b'abcabcabc', b'abcabcabcabcabcabcabc']",
    'result types and identity': "['bytes', True, 'bytes', 'bytes', False, 'bytearray', 'bytearray', False, 'BA', b'abab']",
    'under a live export only a resize is refused': '["BufferError: Existing exports of data: object cannot be re-sized; now b\'ab\'", "BufferError: Existing exports of data: object cannot be re-sized; now b\'ab\'", "BufferError: Existing exports of data: object cannot be re-sized; now b\'ab\'", "allowed; now b\'ab\'", "allowed; now b\'\'"]',
}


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

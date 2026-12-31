"""bytes and bytearray find, rfind, index, rindex, count, in, split, rsplit,
partition, rpartition and replace share one search (#3734).

Most checks compare a method with a slow reference written here, on many
patterns: common first bytes, near misses, overlaps, every byte value, windows.
The rest compare with CPython 3.14's answer.
"""

import random


def _window(n, start, end):
    s = 0 if start is None else max(n + start, 0) if start < 0 else start
    e = n if end is None else max(n + end, 0) if end < 0 else min(end, n)
    return s, e


def ref_find(h, p, start=None, end=None):
    s, e = _window(len(h), start, end)
    for i in range(s, e - len(p) + 1):
        if h[i:i + len(p)] == p:
            return i
    return -1


def ref_rfind(h, p, start=None, end=None):
    s, e = _window(len(h), start, end)
    for i in range(e - len(p), s - 1, -1):
        if h[i:i + len(p)] == p:
            return i
    return -1


def ref_count(h, p, start=None, end=None):
    s, e = _window(len(h), start, end)
    if s > e:
        return 0
    if not p:
        return e - s + 1
    n = 0
    while (i := ref_find(h, p, s, e)) >= 0:
        n += 1
        s = i + len(p)
    return n


def ref_split(h, p, limit):
    parts = []
    s = 0
    while limit != 0 and (i := ref_find(h, p, s)) >= 0:
        parts.append(h[s:i])
        s = i + len(p)
        limit -= 1
    return parts + [h[s:]]


def ref_rsplit(h, p, limit):
    parts = []
    e = len(h)
    while limit != 0 and (i := ref_rfind(h, p, 0, e)) >= 0:
        parts.insert(0, h[i + len(p):e])
        e = i
        limit -= 1
    return [h[:e]] + parts


def _cases(seed, count, alphabet, longest, longest_sub):
    r = random.Random(seed)
    for _ in range(count):
        h = bytes(r.choice(alphabet) for _ in range(r.randrange(longest)))
        if h and r.random() < 0.5:
            i = r.randrange(len(h))
            p = h[i:i + 1 + r.randrange(longest_sub)]
        else:
            p = bytes(r.choice(alphabet)
                      for _ in range(1 + r.randrange(longest_sub)))
        lo = r.choice([None, r.randrange(-longest - 2, longest + 2)])
        hi = r.choice([None, r.randrange(-longest - 2, longest + 2)])
        yield h, p, lo, hi, r.choice([-1, 0, 1, 2, 5])


def _wrong(cases, kind):
    """The first call whose answer is not the reference's, or None."""
    for h, p, lo, hi, limit in cases:
        b = kind(h)
        for name, got, want in (
                ('find', b.find(p, lo, hi), ref_find(h, p, lo, hi)),
                ('rfind', b.rfind(p, lo, hi), ref_rfind(h, p, lo, hi)),
                ('count', b.count(p, lo, hi), ref_count(h, p, lo, hi)),
                ('find 1', b.find(p), ref_find(h, p)),
                ('rfind 1', b.rfind(p), ref_rfind(h, p)),
                ('in', p in b, ref_find(h, p) >= 0),
                ('split', b.split(p, limit), ref_split(h, p, limit)),
                ('rsplit', b.rsplit(p, limit), ref_rsplit(h, p, limit)),
                ('replace', b.replace(p, b'<>', limit),
                 b'<>'.join(ref_split(h, p, limit)))):
            if got != want:
                return name, h, p, lo, hi, limit, got, want
    return None


ALL = range(256)

# A common first byte sends the search to its second method; 5,000 bytes and
# more span several of the copies that one makes.
N = 9000
NEAR = b'a' * N
PATTERN = b'a' * 40 + b'b'


def _near_miss(kind):
    h = kind(NEAR + b'b' + NEAR)
    long = b'a' * (N // 2) + b'b'
    return (h.find(PATTERN), h.rfind(PATTERN), h.count(PATTERN),
            h.find(long), h.rfind(long), h.find(b'a' * (N + 1)),
            h.rfind(b'b' + b'a' * 40), h.find(PATTERN, N - 39),
            h.find(PATTERN, 0, N), PATTERN in h, b'bb' in h)


def _at_every_offset():
    # The match falls on and around each boundary between copies.
    bad = []
    for at in [*range(4040, 4110), *range(12200, 12310, 3)]:
        h = b'a' * at + b'b' + b'a' * 50
        if h.find(PATTERN) != at - 40:
            bad.append(('find', at))
        h = b'a' * 50 + b'b' + b'a' * at
        if h.rfind(b'b' + b'a' * 40) != 50:
            bad.append(('rfind', at))
    return bad


def _error(fn):
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class Index:
    def __init__(self, v):
        self.v = v

    def __index__(self):
        return self.v


class Sub(bytes):
    pass


class SubArray(bytearray):
    pass


H = b'one, two, three, two'

RESULTS = [
    ('two letters, bytes', _wrong(_cases(1, 150, b'ab', 40, 5), bytes), None),
    ('two letters, bytearray', _wrong(_cases(2, 150, b'ab', 40, 5), bytearray),
     None),
    ('subclasses', _wrong(_cases(3, 40, b'ab', 40, 5), Sub), None),
    ('bytearray subclass', _wrong(_cases(4, 40, b'ab', 40, 5), SubArray),
     None),
    ('every byte value', _wrong(_cases(5, 60, ALL, 60, 3), bytes), None),
    ('high bytes and nulls', _wrong(_cases(6, 100, b'\x00\xff\xe9', 60, 4),
                                    bytes), None),
    ('long pattern', _wrong(_cases(7, 25, b'ab', 500, 60), bytes), None),
    ('near miss, bytes', _near_miss(bytes),
     (8960, 8960, 1, 4500, 4500, -1, 9000, -1, -1, True, False)),
    ('near miss, bytearray', _near_miss(bytearray),
     (8960, 8960, 1, 4500, 4500, -1, 9000, -1, -1, True, False)),
    ('across the copies', _at_every_offset(), []),
    ('letter case matters', (b'aaaaA' * 100).find(b'AA'), -1),
    ('case, common first byte', (b'ab' * 300).find(b'aB'), -1),

    ('an int', (H.find(116), H.rfind(116), H.count(116), 116 in H,
                H.find(120), H.rfind(120), H.count(120), 120 in H),
     (5, 17, 3, True, -1, -1, 0, False)),
    ('an int, in a window', (H.find(116, 6), H.rfind(116, 0, 17),
                             H.count(116, 6, 17), H.find(116, 6, 9)),
     (10, 10, 1, -1)),
    ('an int out of range', _error(lambda: H.find(256)),
     'ValueError: byte must be in range(0, 256)'),
    ('an int out of range, rfind', _error(lambda: H.rfind(-1)),
     'ValueError: byte must be in range(0, 256)'),
    ('an int out of range, count', _error(lambda: H.count(300)),
     'ValueError: byte must be in range(0, 256)'),
    ('an object with __index__', (H.find(Index(116)), H.rfind(Index(116)),
                                  H.count(Index(116)), Index(116) in H),
     (5, 17, 3, True)),
    ('bounds with __index__', (H.find(b'two', Index(6)),
                               H.rfind(b'two', None, Index(-1)),
                               H.count(b'two', Index(0), Index(9))),
     (17, 5, 1)),
    ('a memoryview', (H.find(memoryview(b'two')), H.rfind(memoryview(b'two')),
                      H.count(memoryview(b'two')), memoryview(b'two') in H),
     (5, 17, 2, True)),
    ('a bytearray', (H.find(bytearray(b'two')), H.split(bytearray(b', '))),
     (5, [b'one', b'two', b'three', b'two'])),
    ('a str', _error(lambda: H.find('two')),
     "TypeError: argument should be integer or bytes-like object, not 'str'"),

    ('empty pattern', (H.find(b''), H.rfind(b''), H.count(b''), b'' in H),
     (0, 20, 21, True)),
    ('empty pattern, window', (H.find(b'', 4), H.rfind(b'', 4, 9),
                               H.count(b'', 4, 9), H.find(b'', 20)),
     (4, 9, 6, 20)),
    ('empty pattern, past the end', (H.find(b'', 21), H.rfind(b'', 21),
                                     H.count(b'', 21), H.find(b'', 9, 4)),
     (-1, -1, 0, -1)),
    ('empty bytes', (b''.find(b''), b''.rfind(b''), b''.count(b''),
                     b''.find(b'a'), b''.rfind(b'a'), b'a' in b''),
     (0, 0, 1, -1, -1, False)),
    ('index', (H.index(b'two'), H.rindex(b'two'), H.index(b'two', 6)),
     (5, 17, 17)),
    ('index, missing', _error(lambda: H.index(b'four')),
     'ValueError: subsection not found'),
    ('partition', H.partition(b', '), (b'one', b', ', b'two, three, two')),
    ('rpartition', H.rpartition(b', '), (b'one, two, three', b', ', b'two')),
    ('overlapping separators', (b'a////b'.split(b'//'),
                                b'a///b'.split(b'//'), b'a///b'.rsplit(b'//'),
                                b'a////b'.rsplit(b'//', 2)),
     ([b'a', b'', b'b'], [b'a', b'/b'], [b'a/', b'b'], [b'a', b'', b'b'])),
    ('split keeps the type', [type(p).__name__ for p in
                              bytearray(H).split(b', ', 1)],
     ['bytearray', 'bytearray']),
    ('replace', (H.replace(b'two', b'2'), H.replace(b'two', b'2', 1),
                 H.replace(b'four', b'4') is H),
     (b'one, 2, three, 2', b'one, 2, three, two', True)),
]


def mismatches():
    return ['%s: got %r, want %r' % (n, got, want)
            for n, got, want in RESULTS if got != want]


if __name__ == '__main__':
    for name, got, want in RESULTS:
        ok = got == want
        print('OK  ' if ok else 'FAIL', name, '' if ok else (got, want))

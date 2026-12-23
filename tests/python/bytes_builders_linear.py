"""bytes and bytearray split, splitlines, expandtabs and hex in linear time (#3006).

Each built its result a byte at a time with a concatenation, which copies the
result so far, so the cost grew with the square of a part's length: a 128 KB
``split(b',')'' with no comma in it took 570 ms, ``splitlines'' of one
128 KB line 620 ms, ``expandtabs'' 650 ms and ``hex'' over a second, where
CPython takes well under a millisecond.  ``replace'' with no match, which
splits, and ``memoryview.hex'', which calls ``bytes.hex'', went the same way.
Each part is now copied once, ``expandtabs'' sizes its result and then fills
it, and ``hex'' is the kernel's primitive.

What must not change is every answer: each method on empty, short and
edge-placed operands, maxsplit and tabsize at their edges, the result type
for bytes, bytearray and their subclasses, which results are the receiver
itself (CPython answers an exact bytes unchanged from a split or replace
that finds nothing), and large results equal byte for byte to what they
copy.  The last rows time each operation on 256 KB against the same
operation on 16 KB: sixteen times the input costs about sixteen times as
long in CPython, and 256 times as long here before.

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


class B(bytes):
    pass


class BA(bytearray):
    pass


def typed(x):
    return (type(x).__name__, bytes(x))


def typed_all(xs):
    return [typed(x) for x in xs]


KINDS = (bytes, bytearray, B, BA)

SPLIT = (b'', b',', b',,', b'a', b'a,b', b',a,b,', b'a,,b', b'abc')
t('split(sep) with a one-byte separator',
  lambda: [typed_all(k(s).split(b',')) for k in KINDS for s in SPLIT])
t('split(sep) with a longer separator',
  lambda: [typed_all(bytes(s).split(sep)) for s in (b'', b'aaa', b'aaaa', b'xaay', b'aa', b'abaab')
           for sep in (b'aa', b'ab', b'aaaaa')])
t('split(sep) takes any buffer as the separator',
  lambda: [typed_all(b'a-b-c'.split(sep)) for sep in (bytearray(b'-'), memoryview(b'-'), B(b'-'), BA(b'-'))])
t('split(sep, maxsplit)',
  lambda: [typed_all(k(b',a,,b,c,').split(b',', n)) for k in (bytes, bytearray) for n in (-5, -1, 0, 1, 2, 3, 6, 99)])
t('split(sep, maxsplit) on a subclass', lambda: [typed_all(B(b'a,b,c').split(b',', 1)), typed_all(BA(b'a,b').split(b',', 0))])
t('split with an empty separator', lambda: b'abc'.split(b''))
t('split with an empty separator and maxsplit', lambda: b'abc'.split(b'', 1))
t('split with a str separator', lambda: b'abc'.split('b'))


def raised(thunk):
    try:
        return repr(thunk())
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


t('split and rsplit with an int separator',
  lambda: [raised(f) for f in (lambda: b'abc'.split(98), lambda: b'abc'.split(98, 1),
                               lambda: bytearray(b'abc').rsplit(98), lambda: b'abc'.rsplit(98, 1))])
t('split by keyword', lambda: typed_all(b'a,b,c'.split(sep=b',', maxsplit=1)))

LINES = (b'', b'a', b'\n', b'\r', b'\r\n', b'\n\r', b'\n\n', b'a\nb', b'a\nb\n', b'a\r\r\nb\r',
         b'\r\nab\r\n\r\n', b'a\x0bb\x0cc\x1cd\x1de\x1ef\x85g')
t('splitlines()', lambda: [typed_all(bytes(s).splitlines()) for s in LINES])
t('splitlines(True)', lambda: [typed_all(bytes(s).splitlines(True)) for s in LINES])
t('splitlines on bytearray and subclasses',
  lambda: [(typed_all(k(b'a\r\nb\rc\n').splitlines()), typed_all(k(b'a\r\nb\rc\n').splitlines(keepends=True)),
            typed_all(k(b'abc').splitlines())) for k in KINDS])
t('splitlines keepends takes any truth value',
  lambda: [typed_all(b'a\nb'.splitlines(v)) for v in (0, 1, '', 'x', None, [1])])

TABS = (b'', b'abc', b'\t', b'a\tb', b'ab\tc', b'\t\t', b'abcdefgh\tx', b'a\tb\nc\td', b'a\tb\rcd\te',
        b'a\r\n\tb', b'\tx\t')
t('expandtabs()', lambda: [typed(bytes(s).expandtabs()) for s in TABS])
t('expandtabs(tabsize)',
  lambda: [typed(bytes(s).expandtabs(n)) for s in TABS for n in (-1, 0, 1, 2, 3, 4)])
t('expandtabs on bytearray and subclasses',
  lambda: [(typed(k(b'a\tbc\td').expandtabs(4)), typed(k(b'abc').expandtabs())) for k in KINDS])
t('expandtabs by keyword', lambda: typed(b'a\tb'.expandtabs(tabsize=3)))

t('hex()', lambda: [bytes(s).hex() for s in (b'', b'\x00', b'\x0f\xf0', b'\xff' * 3, bytes(range(256)))])
t('hex() on bytearray, subclasses and a memoryview',
  lambda: [k(b'\x01\xab\xff').hex() for k in KINDS] + [memoryview(b'\x01\xab').hex(), memoryview(b'').hex()])
t('hex() answers a str', lambda: [type(k(b'\x01').hex()).__name__ for k in KINDS])

t('replace',
  lambda: [typed(k(b'a,b,,c').replace(old, new, n)) for k in (bytes, bytearray)
           for old, new in ((b',', b';;'), (b',,', b''), (b'x', b'y'), (b'a,b,,c', b'z'))
           for n in (-1, 0, 1, 2)])
t('replace on a subclass', lambda: [typed(B(b'a,b').replace(b',', b'-')), typed(BA(b'ab').replace(b'x', b'-'))])

X = bytes(range(14, 256))   # no TAB, LF or CR
XA = bytearray(X)
XB = B(X)


def identity_rows():
    # CPython answers an EXACT bytes unchanged from a split or replace that
    # finds nothing; a bytearray or a subclass gets a new base-type object.
    return [
        X.split(b'zz')[0] is X, X.split(b'\x00', 0)[0] is X, X.splitlines()[0] is X,
        X.replace(b'zz', b'y') is X, X.replace(b'zz', b'y', 3) is X, X.replace(b'\x00', b'y', 0) is X,
        XA.split(b'zz')[0] is XA, XA.splitlines()[0] is XA, XA.replace(b'zz', b'y') is XA,
        type(XB.split(b'zz')[0]).__name__, XB.split(b'zz')[0] is XB,
        type(XB.splitlines()[0]).__name__, type(XB.replace(b'zz', b'y')).__name__,
        X.expandtabs() is X, X.hex() is X.hex(),
    ]


t('which results are the receiver itself', identity_rows)

KB = 1 << 10
BIG = bytes(range(256)) * (1 << 12)   # 1 MB, every byte value, \t \n \r included


def big_rows():
    plain = BIG.replace(b'\t', b'').replace(b'\n', b'').replace(b'\r', b'')
    lines = BIG.splitlines(True)
    return [
        len(plain), plain.split(b'\t') == [plain], plain.splitlines() == [plain],
        b'\x00'.join(BIG.split(b'\x00')) == BIG, b'\x00\x01'.join(BIG.split(b'\x00\x01')) == BIG,
        BIG.split(b'\xff', 1) == [BIG[:255], BIG[256:]],
        b''.join(lines) == BIG, len(lines), len(BIG.splitlines()),
        plain.expandtabs() == plain, len(BIG.expandtabs()), len(BIG.expandtabs(1)),
        BIG.expandtabs(1) == BIG.replace(b'\t', b' '), BIG.expandtabs(0) == BIG.replace(b'\t', b''),
        bytes.fromhex(BIG.hex()) == BIG, BIG.hex()[:512] == bytes(range(256)).hex(), len(BIG.hex()),
        memoryview(BIG).hex() == BIG.hex(), bytearray(BIG).hex() == BIG.hex(),
    ]


t('1 MB results equal what they copy', big_rows)


def calls_for(thunk, seconds):
    # The number of calls, doubling from one, that takes ``seconds''.
    calls = 1
    while True:
        start = time.perf_counter()
        for _ in range(calls):
            thunk()
        if time.perf_counter() - start >= seconds:
            return calls
        calls *= 2


def per_call(thunk, calls):
    # Seconds per call over one round of ``calls'' calls.
    start = time.perf_counter()
    for _ in range(calls):
        thunk()
    return (time.perf_counter() - start) / calls


def ratio(op, small, large, calls):
    # The large operand's time per call over the small one's, each the best
    # of five rounds.  The rounds alternate between the two, so a stretch
    # in which the machine runs slowly (a busy CI runner) slows both alike,
    # and one paused round is outvoted by the other four.  Two rounds past
    # 128 times end the timing, so a quadratic fails without being timed
    # five times.
    fewer = max(1, calls // 16)
    best_small = best_large = None
    for n in range(5):
        took = per_call(lambda: op(small), calls)
        best_small = took if best_small is None else min(best_small, took)
        took = per_call(lambda: op(large), fewer)
        best_large = took if best_large is None else min(best_large, took)
        if n >= 1 and best_large > 128 * best_small:
            break
    return best_large / best_small


def linear(make, op):
    # 256 KB against 16 KB: about sixteen times as long per call when
    # linear, 256 times when quadratic.  The machine's speed cancels out.
    # A round of the small one lasts at least 2 ms, however fast one call
    # is: a call that copies 16 KB once takes microseconds.  A second
    # measurement must agree before an operation counts as quadratic.  The
    # operands are built before the clock starts.
    small, large = make(b'x' * (16 * KB)), make(b'x' * (256 * KB))
    calls = calls_for(lambda: op(small), 0.002)
    return ratio(op, small, large, calls) < 64 or ratio(op, small, large, calls) < 64


def same(x):
    return x


t('split(sep) of one long part is linear', lambda: linear(same, lambda x: x.split(b',')))
t('split(sep, 1) with a long tail is linear', lambda: linear(lambda x: b',' + x, lambda x: x.split(b',', 1)))
t('bytearray split(sep) is linear', lambda: linear(bytearray, lambda x: x.split(b',')))
t('splitlines() of one long line is linear', lambda: linear(same, lambda x: x.splitlines()))
t('splitlines(True) of two long lines is linear',
  lambda: linear(lambda x: x + b'\r\n' + x, lambda x: x.splitlines(True)))
t('expandtabs is linear', lambda: linear(lambda x: x + b'\t', lambda x: x.expandtabs()))
t('hex is linear', lambda: linear(same, lambda x: x.hex()))
t('replace with no match is linear', lambda: linear(same, lambda x: x.replace(b',', b';')))


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    '1 MB results equal what they copy': '[1036288, True, True, True, True, True, True, 8193, 8193, True, 1064962, 1048576, True, True, True, True, 2097152, True, True]',
    'bytearray split(sep) is linear': 'True',
    'expandtabs by keyword': "('bytes', b'a  b')",
    'expandtabs is linear': 'True',
    'expandtabs on bytearray and subclasses': "[(('bytes', b'a   bc  d'), ('bytes', b'abc')), (('bytearray', b'a   bc  d'), ('bytearray', b'abc')), (('bytes', b'a   bc  d'), ('bytes', b'abc')), (('bytearray', b'a   bc  d'), ('bytearray', b'abc'))]",
    'expandtabs()': "[('bytes', b''), ('bytes', b'abc'), ('bytes', b'        '), ('bytes', b'a       b'), ('bytes', b'ab      c'), ('bytes', b'                '), ('bytes', b'abcdefgh        x'), ('bytes', b'a       b\\nc       d'), ('bytes', b'a       b\\rcd      e'), ('bytes', b'a\\r\\n        b'), ('bytes', b'        x       ')]",
    'expandtabs(tabsize)': "[('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b'abc'), ('bytes', b'abc'), ('bytes', b'abc'), ('bytes', b'abc'), ('bytes', b'abc'), ('bytes', b'abc'), ('bytes', b''), ('bytes', b''), ('bytes', b' '), ('bytes', b'  '), ('bytes', b'   '), ('bytes', b'    '), ('bytes', b'ab'), ('bytes', b'ab'), ('bytes', b'a b'), ('bytes', b'a b'), ('bytes', b'a  b'), ('bytes', b'a   b'), ('bytes', b'abc'), ('bytes', b'abc'), ('bytes', b'ab c'), ('bytes', b'ab  c'), ('bytes', b'ab c'), ('bytes', b'ab  c'), ('bytes', b''), ('bytes', b''), ('bytes', b'  '), ('bytes', b'    '), ('bytes', b'      '), ('bytes', b'        '), ('bytes', b'abcdefghx'), ('bytes', b'abcdefghx'), ('bytes', b'abcdefgh x'), ('bytes', b'abcdefgh  x'), ('bytes', b'abcdefgh x'), ('bytes', b'abcdefgh    x'), ('bytes', b'ab\\ncd'), ('bytes', b'ab\\ncd'), ('bytes', b'a b\\nc d'), ('bytes', b'a b\\nc d'), ('bytes', b'a  b\\nc  d'), ('bytes', b'a   b\\nc   d'), ('bytes', b'ab\\rcde'), ('bytes', b'ab\\rcde'), ('bytes', b'a b\\rcd e'), ('bytes', b'a b\\rcd  e'), ('bytes', b'a  b\\rcd e'), ('bytes', b'a   b\\rcd  e'), ('bytes', b'a\\r\\nb'), ('bytes', b'a\\r\\nb'), ('bytes', b'a\\r\\n b'), ('bytes', b'a\\r\\n  b'), ('bytes', b'a\\r\\n   b'), ('bytes', b'a\\r\\n    b'), ('bytes', b'x'), ('bytes', b'x'), ('bytes', b' x '), ('bytes', b'  x '), ('bytes', b'   x  '), ('bytes', b'    x   ')]",
    'hex is linear': 'True',
    'hex()': "['', '00', '0ff0', 'ffffff', '000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff']",
    'hex() answers a str': "['str', 'str', 'str', 'str']",
    'hex() on bytearray, subclasses and a memoryview': "['01abff', '01abff', '01abff', '01abff', '01ab', '']",
    'replace': "[('bytes', b'a;;b;;;;c'), ('bytes', b'a,b,,c'), ('bytes', b'a;;b,,c'), ('bytes', b'a;;b;;,c'), ('bytes', b'a,bc'), ('bytes', b'a,b,,c'), ('bytes', b'a,bc'), ('bytes', b'a,bc'), ('bytes', b'a,b,,c'), ('bytes', b'a,b,,c'), ('bytes', b'a,b,,c'), ('bytes', b'a,b,,c'), ('bytes', b'z'), ('bytes', b'a,b,,c'), ('bytes', b'z'), ('bytes', b'z'), ('bytearray', b'a;;b;;;;c'), ('bytearray', b'a,b,,c'), ('bytearray', b'a;;b,,c'), ('bytearray', b'a;;b;;,c'), ('bytearray', b'a,bc'), ('bytearray', b'a,b,,c'), ('bytearray', b'a,bc'), ('bytearray', b'a,bc'), ('bytearray', b'a,b,,c'), ('bytearray', b'a,b,,c'), ('bytearray', b'a,b,,c'), ('bytearray', b'a,b,,c'), ('bytearray', b'z'), ('bytearray', b'a,b,,c'), ('bytearray', b'z'), ('bytearray', b'z')]",
    'replace on a subclass': "[('bytes', b'a-b'), ('bytearray', b'ab')]",
    'replace with no match is linear': 'True',
    'split and rsplit with an int separator': '["TypeError: a bytes-like object is required, not \'int\'", "TypeError: a bytes-like object is required, not \'int\'", "TypeError: a bytes-like object is required, not \'int\'", "TypeError: a bytes-like object is required, not \'int\'"]',
    'split by keyword': "[('bytes', b'a'), ('bytes', b'b,c')]",
    'split with a str separator': "TypeError: a bytes-like object is required, not 'str'",
    'split with an empty separator': 'ValueError: empty separator',
    'split with an empty separator and maxsplit': 'ValueError: empty separator',
    'split(sep) of one long part is linear': 'True',
    'split(sep) takes any buffer as the separator': "[[('bytes', b'a'), ('bytes', b'b'), ('bytes', b'c')], [('bytes', b'a'), ('bytes', b'b'), ('bytes', b'c')], [('bytes', b'a'), ('bytes', b'b'), ('bytes', b'c')], [('bytes', b'a'), ('bytes', b'b'), ('bytes', b'c')]]",
    'split(sep) with a longer separator': "[[('bytes', b'')], [('bytes', b'')], [('bytes', b'')], [('bytes', b''), ('bytes', b'a')], [('bytes', b'aaa')], [('bytes', b'aaa')], [('bytes', b''), ('bytes', b''), ('bytes', b'')], [('bytes', b'aaaa')], [('bytes', b'aaaa')], [('bytes', b'x'), ('bytes', b'y')], [('bytes', b'xaay')], [('bytes', b'xaay')], [('bytes', b''), ('bytes', b'')], [('bytes', b'aa')], [('bytes', b'aa')], [('bytes', b'ab'), ('bytes', b'b')], [('bytes', b''), ('bytes', b'a'), ('bytes', b'')], [('bytes', b'abaab')]]",
    'split(sep) with a one-byte separator': "[[('bytes', b'')], [('bytes', b''), ('bytes', b'')], [('bytes', b''), ('bytes', b''), ('bytes', b'')], [('bytes', b'a')], [('bytes', b'a'), ('bytes', b'b')], [('bytes', b''), ('bytes', b'a'), ('bytes', b'b'), ('bytes', b'')], [('bytes', b'a'), ('bytes', b''), ('bytes', b'b')], [('bytes', b'abc')], [('bytearray', b'')], [('bytearray', b''), ('bytearray', b'')], [('bytearray', b''), ('bytearray', b''), ('bytearray', b'')], [('bytearray', b'a')], [('bytearray', b'a'), ('bytearray', b'b')], [('bytearray', b''), ('bytearray', b'a'), ('bytearray', b'b'), ('bytearray', b'')], [('bytearray', b'a'), ('bytearray', b''), ('bytearray', b'b')], [('bytearray', b'abc')], [('bytes', b'')], [('bytes', b''), ('bytes', b'')], [('bytes', b''), ('bytes', b''), ('bytes', b'')], [('bytes', b'a')], [('bytes', b'a'), ('bytes', b'b')], [('bytes', b''), ('bytes', b'a'), ('bytes', b'b'), ('bytes', b'')], [('bytes', b'a'), ('bytes', b''), ('bytes', b'b')], [('bytes', b'abc')], [('bytearray', b'')], [('bytearray', b''), ('bytearray', b'')], [('bytearray', b''), ('bytearray', b''), ('bytearray', b'')], [('bytearray', b'a')], [('bytearray', b'a'), ('bytearray', b'b')], [('bytearray', b''), ('bytearray', b'a'), ('bytearray', b'b'), ('bytearray', b'')], [('bytearray', b'a'), ('bytearray', b''), ('bytearray', b'b')], [('bytearray', b'abc')]]",
    'split(sep, 1) with a long tail is linear': 'True',
    'split(sep, maxsplit)': "[[('bytes', b''), ('bytes', b'a'), ('bytes', b''), ('bytes', b'b'), ('bytes', b'c'), ('bytes', b'')], [('bytes', b''), ('bytes', b'a'), ('bytes', b''), ('bytes', b'b'), ('bytes', b'c'), ('bytes', b'')], [('bytes', b',a,,b,c,')], [('bytes', b''), ('bytes', b'a,,b,c,')], [('bytes', b''), ('bytes', b'a'), ('bytes', b',b,c,')], [('bytes', b''), ('bytes', b'a'), ('bytes', b''), ('bytes', b'b,c,')], [('bytes', b''), ('bytes', b'a'), ('bytes', b''), ('bytes', b'b'), ('bytes', b'c'), ('bytes', b'')], [('bytes', b''), ('bytes', b'a'), ('bytes', b''), ('bytes', b'b'), ('bytes', b'c'), ('bytes', b'')], [('bytearray', b''), ('bytearray', b'a'), ('bytearray', b''), ('bytearray', b'b'), ('bytearray', b'c'), ('bytearray', b'')], [('bytearray', b''), ('bytearray', b'a'), ('bytearray', b''), ('bytearray', b'b'), ('bytearray', b'c'), ('bytearray', b'')], [('bytearray', b',a,,b,c,')], [('bytearray', b''), ('bytearray', b'a,,b,c,')], [('bytearray', b''), ('bytearray', b'a'), ('bytearray', b',b,c,')], [('bytearray', b''), ('bytearray', b'a'), ('bytearray', b''), ('bytearray', b'b,c,')], [('bytearray', b''), ('bytearray', b'a'), ('bytearray', b''), ('bytearray', b'b'), ('bytearray', b'c'), ('bytearray', b'')], [('bytearray', b''), ('bytearray', b'a'), ('bytearray', b''), ('bytearray', b'b'), ('bytearray', b'c'), ('bytearray', b'')]]",
    'split(sep, maxsplit) on a subclass': "[[('bytes', b'a'), ('bytes', b'b,c')], [('bytearray', b'a,b')]]",
    'splitlines keepends takes any truth value': "[[('bytes', b'a'), ('bytes', b'b')], [('bytes', b'a\\n'), ('bytes', b'b')], [('bytes', b'a'), ('bytes', b'b')], [('bytes', b'a\\n'), ('bytes', b'b')], [('bytes', b'a'), ('bytes', b'b')], [('bytes', b'a\\n'), ('bytes', b'b')]]",
    'splitlines on bytearray and subclasses': "[([('bytes', b'a'), ('bytes', b'b'), ('bytes', b'c')], [('bytes', b'a\\r\\n'), ('bytes', b'b\\r'), ('bytes', b'c\\n')], [('bytes', b'abc')]), ([('bytearray', b'a'), ('bytearray', b'b'), ('bytearray', b'c')], [('bytearray', b'a\\r\\n'), ('bytearray', b'b\\r'), ('bytearray', b'c\\n')], [('bytearray', b'abc')]), ([('bytes', b'a'), ('bytes', b'b'), ('bytes', b'c')], [('bytes', b'a\\r\\n'), ('bytes', b'b\\r'), ('bytes', b'c\\n')], [('bytes', b'abc')]), ([('bytearray', b'a'), ('bytearray', b'b'), ('bytearray', b'c')], [('bytearray', b'a\\r\\n'), ('bytearray', b'b\\r'), ('bytearray', b'c\\n')], [('bytearray', b'abc')])]",
    'splitlines()': "[[], [('bytes', b'a')], [('bytes', b'')], [('bytes', b'')], [('bytes', b'')], [('bytes', b''), ('bytes', b'')], [('bytes', b''), ('bytes', b'')], [('bytes', b'a'), ('bytes', b'b')], [('bytes', b'a'), ('bytes', b'b')], [('bytes', b'a'), ('bytes', b''), ('bytes', b'b')], [('bytes', b''), ('bytes', b'ab'), ('bytes', b'')], [('bytes', b'a\\x0bb\\x0cc\\x1cd\\x1de\\x1ef\\x85g')]]",
    'splitlines() of one long line is linear': 'True',
    'splitlines(True)': "[[], [('bytes', b'a')], [('bytes', b'\\n')], [('bytes', b'\\r')], [('bytes', b'\\r\\n')], [('bytes', b'\\n'), ('bytes', b'\\r')], [('bytes', b'\\n'), ('bytes', b'\\n')], [('bytes', b'a\\n'), ('bytes', b'b')], [('bytes', b'a\\n'), ('bytes', b'b\\n')], [('bytes', b'a\\r'), ('bytes', b'\\r\\n'), ('bytes', b'b\\r')], [('bytes', b'\\r\\n'), ('bytes', b'ab\\r\\n'), ('bytes', b'\\r\\n')], [('bytes', b'a\\x0bb\\x0cc\\x1cd\\x1de\\x1ef\\x85g')]]",
    'splitlines(True) of two long lines is linear': 'True',
    'which results are the receiver itself': "[True, True, True, True, True, True, False, False, False, 'bytes', False, 'bytes', 'bytes', False, False]",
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

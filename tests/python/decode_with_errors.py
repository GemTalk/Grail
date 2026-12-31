"""bytes.decode(encoding, errors) answers what decode(encoding) does where every
byte can be decoded, and takes about as long (#3750).
"""

import time

ENCODINGS = ('utf-8', 'UTF8', 'ascii', 'US_ASCII', 'latin-1', 'latin1',
             'iso-8859-1', 'ISO8859-1', 'utf-16', 'utf-32', 'cp1252', 'iso8859-15')
POLICIES = ('strict', 'replace', 'ignore', 'backslashreplace', 'surrogateescape')


def attempt(f, *args):
    try:
        return f(*args)
    except (UnicodeError, LookupError, TypeError) as e:
        return type(e).__name__, str(e)


r = {}
text = 'name = 0000644\0'
for encoding in ENCODINGS:
    data = text.encode(encoding)
    r['good ' + encoding] = {(type(d).__name__, d == text) for d in
                             [data.decode(encoding, p) for p in POLICIES]
                             + [bytearray(data).decode(encoding, p) for p in POLICIES]}
    r['encode ' + encoding] = {text.encode(encoding, p) == data for p in POLICIES}
bad = b'a\xe9\xffb'
for encoding in ('utf-8', 'ascii', 'latin-1', 'iso8859-1'):
    r['bad ' + encoding] = [ascii(attempt(bad.decode, encoding, p)) for p in POLICIES]
r['wide'] = {'\u20ac\U0001f600'.encode().decode('utf-8', p) for p in POLICIES} == {'\u20ac\U0001f600'}
r['surrogatepass'] = [ascii(b'a\xed\xb2\x80'.decode('utf-8', 'surrogatepass')),
                      b'a'.decode('utf-8', 'surrogatepass'), b'a'.decode('ascii', 'surrogatepass')]
r['empty'] = {b''.decode(e, p) for e in ('utf-8', 'ascii', 'latin-1') for p in POLICIES}
r['unknown encoding'] = attempt(b'a'.decode, 'no_Such', 'strict')
r['not text'] = attempt(b'61'.decode, 'hex', 'strict')
r['errors of a wrong type'] = attempt(b'a'.decode, 'utf-8', None)


def best(f, *args):
    """The shortest of several rounds of calls, which a busy machine disturbs
    least."""
    times = []
    for _ in range(12):
        start = time.perf_counter()
        for _ in range(200):
            f(*args)
        times.append(time.perf_counter() - start)
    return min(times)


data = b'0000644\0'
plain = best(data.decode, 'ascii')
r['errors costs little'] = [p for p in ('strict', 'replace', 'surrogateescape')
                            if best(data.decode, 'ascii', p) > plain * 12]

EXPECTED = {}
for encoding in ENCODINGS:
    EXPECTED['good ' + encoding] = {('str', True)}
    EXPECTED['encode ' + encoding] = {True}
EXPECTED.update({
    'bad utf-8': ['(\'UnicodeDecodeError\', "\'utf-8\' codec can\'t decode byte 0xe9 in position 1: invalid continuation byte")', "'a\\ufffd\\ufffdb'", "'ab'", "'a\\\\xe9\\\\xffb'", "'a\\udce9\\udcffb'"],
    'bad ascii': ['(\'UnicodeDecodeError\', "\'ascii\' codec can\'t decode byte 0xe9 in position 1: ordinal not in range(128)")', "'a\\ufffd\\ufffdb'", "'ab'", "'a\\\\xe9\\\\xffb'", "'a\\udce9\\udcffb'"],
    'bad latin-1': ["'a\\xe9\\xffb'", "'a\\xe9\\xffb'", "'a\\xe9\\xffb'", "'a\\xe9\\xffb'", "'a\\xe9\\xffb'"],
    'bad iso8859-1': ["'a\\xe9\\xffb'", "'a\\xe9\\xffb'", "'a\\xe9\\xffb'", "'a\\xe9\\xffb'", "'a\\xe9\\xffb'"],
    'wide': True,
    'surrogatepass': ["'a\\udc80'", 'a', 'a'],
    'empty': {''},
    'unknown encoding': ('LookupError', 'unknown encoding: no_Such'),
    'not text': ('LookupError', "'hex' is not a text encoding; use codecs.decode() to handle arbitrary codecs"),
    'errors of a wrong type': ('TypeError', "decode() argument 'errors' must be str, not None"),
    'errors costs little': [],
})


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

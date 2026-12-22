"""A bytes or bytearray subclass's methods answer the base type (#2999).

CPython builds every new result of a bytes method as a ``bytes'' and of a
bytearray method as a ``bytearray'', whatever subclass the receiver is.
Grail allocated most results with the receiver's own class, so ``+'',
``%'', the strips, removeprefix and removesuffix, replace, partition and
rpartition, split, rsplit and splitlines, the padding methods, expandtabs
and the case methods answered the subclass.  The methods that change
nothing answered a copy of the subclass too, and the whitespace split
answered bytes even for a bytearray.

Each row applies every method to one receiver and records the type and the
bytes of what comes back; the receivers are a bytes and a bytearray
subclass, and plain bytes and bytearray, which must not change.  The last
rows pin the identities CPython hands back: an exact bytes that a method
leaves unchanged is answered itself (a pad to a width it already fills, a
prefix or suffix that is not there, a replace of no occurrences); partition
answers an immutable receiver itself when the separator is missing, a
subclass instance included; and the separator in partition's answer is the
argument itself for bytes, and a new bytearray for a bytearray.

EXPECTED is CPython 3.14's output, printed by ``--emit''; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import sys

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


CALLS = [
    ('+', lambda x: x + b'z'), ('+ empty', lambda x: x + b''), ('* 2', lambda x: x * 2),
    ('%', lambda x: (x + b'%s') % b'q'), ('% no args', lambda x: x % ()),
    ('strip()', lambda x: x.strip()), ('lstrip()', lambda x: x.lstrip()), ('rstrip()', lambda x: x.rstrip()),
    ('strip(chars)', lambda x: x.strip(b'a')),
    ('removeprefix', lambda x: x.removeprefix(b'a')), ('removesuffix', lambda x: x.removesuffix(b'b')),
    ('removeprefix miss', lambda x: x.removeprefix(b'zz')), ('removesuffix miss', lambda x: x.removesuffix(b'zz')),
    ('removeprefix all', lambda x: x.removeprefix(bytes(x))),
    ('replace', lambda x: x.replace(b'a', b'A')), ('replace count 1', lambda x: x.replace(b'a', b'A', 1)),
    ('replace count 0', lambda x: x.replace(b'a', b'A', 0)), ('replace miss', lambda x: x.replace(b'zz', b'y')),
    ('replace empty old', lambda x: x.replace(b'', b'-')), ('replace empty old count 1', lambda x: x.replace(b'', b'-', 1)),
    ('partition', lambda x: x.partition(b'a')), ('rpartition', lambda x: x.rpartition(b'a')),
    ('partition miss', lambda x: x.partition(b'zz')), ('rpartition miss', lambda x: x.rpartition(b'zz')),
    ('split(sep)', lambda x: x.split(b'a')), ('rsplit(sep)', lambda x: x.rsplit(b'a')), ('split miss', lambda x: x.split(b'zz')),
    ('split()', lambda x: x.split()), ('rsplit()', lambda x: x.rsplit()),
    ('split(None, 1)', lambda x: x.split(None, 1)), ('rsplit(None, 1)', lambda x: x.rsplit(None, 1)),
    ('splitlines', lambda x: (x + b'\n2\r\n3').splitlines()), ('splitlines(True)', lambda x: (x + b'\n2\r\n3').splitlines(True)),
    ('ljust', lambda x: x.ljust(8)), ('rjust', lambda x: x.rjust(8)), ('center', lambda x: x.center(8)),
    ('zfill', lambda x: x.zfill(8)), ('ljust(0)', lambda x: x.ljust(0)), ('rjust(0)', lambda x: x.rjust(0)),
    ('center(0)', lambda x: x.center(0)), ('zfill(0)', lambda x: x.zfill(0)),
    ('expandtabs', lambda x: (x + b'\t1').expandtabs()), ('expandtabs no tab', lambda x: x.expandtabs()),
    ('upper', lambda x: x.upper()), ('lower', lambda x: x.lower()), ('swapcase', lambda x: x.swapcase()),
    ('title', lambda x: x.title()), ('capitalize', lambda x: x.capitalize()),
    ('translate', lambda x: x.translate(None)), ('translate delete', lambda x: x.translate(None, b'z')),
    ('join', lambda x: x.join([b'1', b'2'])), ('[:]', lambda x: x[:]), ('[::2]', lambda x: x[::2]),
]


def shape(v):
    if isinstance(v, (tuple, list)):
        return [shape(e) for e in v]
    return (type(v).__name__, bytes(v))


def results(recv):
    return [(label, shape(call(recv))) for label, call in CALLS]


t('results for a bytes subclass', lambda: results(B(b'ab b')))
t('results for a bytearray subclass', lambda: results(BA(b'ab b')))
t('results for bytes', lambda: results(b'ab b'))
t('results for bytearray', lambda: results(bytearray(b'ab b')))
t('results for an empty bytes subclass', lambda: results(B(b'')))
t('results for an all-space bytearray subclass', lambda: results(BA(b'   ')))


def unchanged():
    b = b'ab b'
    return [b.ljust(0) is b, b.rjust(4) is b, b.center(2) is b, b.zfill(4) is b,
            b.removeprefix(b'zz') is b, b.removesuffix(b'zz') is b, b.replace(b'a', b'A', 0) is b]


def unchanged_copies():
    out = []
    for x in (B(b'ab b'), bytearray(b'ab b'), BA(b'ab b')):
        out.append([x.ljust(0) is x, x.zfill(0) is x, x.removeprefix(b'zz') is x, x.replace(b'a', b'A', 0) is x])
    return out


t('an unchanged exact bytes is answered itself', unchanged)
t('an unchanged subclass or bytearray is answered as a new object', unchanged_copies)


def partition_misses():
    out = []
    for x in (b'ab', B(b'ab'), bytearray(b'ab'), BA(b'ab')):
        out.append((x.partition(b'zz')[0] is x, x.rpartition(b'zz')[2] is x))
    return out


t('partition answers an immutable receiver itself when the separator is missing', partition_misses)


def separators():
    sep = bytearray(b'=')
    bsep = b'='
    return [(type(b'a=b'.partition(sep)[1]).__name__, b'a=b'.partition(sep)[1] is sep),
            (type(B(b'a=b').rpartition(bsep)[1]).__name__, B(b'a=b').rpartition(bsep)[1] is bsep),
            (type(bytearray(b'a=b').partition(bsep)[1]).__name__, bytearray(b'a=b').partition(bsep)[1] is bsep),
            (type(BA(b'a=b').rpartition(sep)[1]).__name__, BA(b'a=b').rpartition(sep)[1] is sep)]


t('the separator partition answers', separators)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'an unchanged exact bytes is answered itself': '[True, True, True, True, True, True, True]',
    'an unchanged subclass or bytearray is answered as a new object': '[[False, False, False, False], [False, False, False, False], [False, False, False, False]]',
    'partition answers an immutable receiver itself when the separator is missing': '[(True, True), (True, True), (False, False), (False, False)]',
    'results for a bytearray subclass': "[('+', ('bytearray', b'ab bz')), ('+ empty', ('bytearray', b'ab b')), ('* 2', ('bytearray', b'ab bab b')), ('%', ('bytearray', b'ab bq')), ('% no args', ('bytearray', b'ab b')), ('strip()', ('bytearray', b'ab b')), ('lstrip()', ('bytearray', b'ab b')), ('rstrip()', ('bytearray', b'ab b')), ('strip(chars)', ('bytearray', b'b b')), ('removeprefix', ('bytearray', b'b b')), ('removesuffix', ('bytearray', b'ab ')), ('removeprefix miss', ('bytearray', b'ab b')), ('removesuffix miss', ('bytearray', b'ab b')), ('removeprefix all', ('bytearray', b'')), ('replace', ('bytearray', b'Ab b')), ('replace count 1', ('bytearray', b'Ab b')), ('replace count 0', ('bytearray', b'ab b')), ('replace miss', ('bytearray', b'ab b')), ('replace empty old', ('bytearray', b'-a-b- -b-')), ('replace empty old count 1', ('bytearray', b'-ab b')), ('partition', [('bytearray', b''), ('bytearray', b'a'), ('bytearray', b'b b')]), ('rpartition', [('bytearray', b''), ('bytearray', b'a'), ('bytearray', b'b b')]), ('partition miss', [('bytearray', b'ab b'), ('bytearray', b''), ('bytearray', b'')]), ('rpartition miss', [('bytearray', b''), ('bytearray', b''), ('bytearray', b'ab b')]), ('split(sep)', [('bytearray', b''), ('bytearray', b'b b')]), ('rsplit(sep)', [('bytearray', b''), ('bytearray', b'b b')]), ('split miss', [('bytearray', b'ab b')]), ('split()', [('bytearray', b'ab'), ('bytearray', b'b')]), ('rsplit()', [('bytearray', b'ab'), ('bytearray', b'b')]), ('split(None, 1)', [('bytearray', b'ab'), ('bytearray', b'b')]), ('rsplit(None, 1)', [('bytearray', b'ab'), ('bytearray', b'b')]), ('splitlines', [('bytearray', b'ab b'), ('bytearray', b'2'), ('bytearray', b'3')]), ('splitlines(True)', [('bytearray', b'ab b\\n'), ('bytearray', b'2\\r\\n'), ('bytearray', b'3')]), ('ljust', ('bytearray', b'ab b    ')), ('rjust', ('bytearray', b'    ab b')), ('center', ('bytearray', b'  ab b  ')), ('zfill', ('bytearray', b'0000ab b')), ('ljust(0)', ('bytearray', b'ab b')), ('rjust(0)', ('bytearray', b'ab b')), ('center(0)', ('bytearray', b'ab b')), ('zfill(0)', ('bytearray', b'ab b')), ('expandtabs', ('bytearray', b'ab b    1')), ('expandtabs no tab', ('bytearray', b'ab b')), ('upper', ('bytearray', b'AB B')), ('lower', ('bytearray', b'ab b')), ('swapcase', ('bytearray', b'AB B')), ('title', ('bytearray', b'Ab B')), ('capitalize', ('bytearray', b'Ab b')), ('translate', ('bytearray', b'ab b')), ('translate delete', ('bytearray', b'ab b')), ('join', ('bytearray', b'1ab b2')), ('[:]', ('bytearray', b'ab b')), ('[::2]', ('bytearray', b'a '))]",
    'results for a bytes subclass': "[('+', ('bytes', b'ab bz')), ('+ empty', ('bytes', b'ab b')), ('* 2', ('bytes', b'ab bab b')), ('%', ('bytes', b'ab bq')), ('% no args', ('bytes', b'ab b')), ('strip()', ('bytes', b'ab b')), ('lstrip()', ('bytes', b'ab b')), ('rstrip()', ('bytes', b'ab b')), ('strip(chars)', ('bytes', b'b b')), ('removeprefix', ('bytes', b'b b')), ('removesuffix', ('bytes', b'ab ')), ('removeprefix miss', ('bytes', b'ab b')), ('removesuffix miss', ('bytes', b'ab b')), ('removeprefix all', ('bytes', b'')), ('replace', ('bytes', b'Ab b')), ('replace count 1', ('bytes', b'Ab b')), ('replace count 0', ('bytes', b'ab b')), ('replace miss', ('bytes', b'ab b')), ('replace empty old', ('bytes', b'-a-b- -b-')), ('replace empty old count 1', ('bytes', b'-ab b')), ('partition', [('bytes', b''), ('bytes', b'a'), ('bytes', b'b b')]), ('rpartition', [('bytes', b''), ('bytes', b'a'), ('bytes', b'b b')]), ('partition miss', [('B', b'ab b'), ('bytes', b''), ('bytes', b'')]), ('rpartition miss', [('bytes', b''), ('bytes', b''), ('B', b'ab b')]), ('split(sep)', [('bytes', b''), ('bytes', b'b b')]), ('rsplit(sep)', [('bytes', b''), ('bytes', b'b b')]), ('split miss', [('bytes', b'ab b')]), ('split()', [('bytes', b'ab'), ('bytes', b'b')]), ('rsplit()', [('bytes', b'ab'), ('bytes', b'b')]), ('split(None, 1)', [('bytes', b'ab'), ('bytes', b'b')]), ('rsplit(None, 1)', [('bytes', b'ab'), ('bytes', b'b')]), ('splitlines', [('bytes', b'ab b'), ('bytes', b'2'), ('bytes', b'3')]), ('splitlines(True)', [('bytes', b'ab b\\n'), ('bytes', b'2\\r\\n'), ('bytes', b'3')]), ('ljust', ('bytes', b'ab b    ')), ('rjust', ('bytes', b'    ab b')), ('center', ('bytes', b'  ab b  ')), ('zfill', ('bytes', b'0000ab b')), ('ljust(0)', ('bytes', b'ab b')), ('rjust(0)', ('bytes', b'ab b')), ('center(0)', ('bytes', b'ab b')), ('zfill(0)', ('bytes', b'ab b')), ('expandtabs', ('bytes', b'ab b    1')), ('expandtabs no tab', ('bytes', b'ab b')), ('upper', ('bytes', b'AB B')), ('lower', ('bytes', b'ab b')), ('swapcase', ('bytes', b'AB B')), ('title', ('bytes', b'Ab B')), ('capitalize', ('bytes', b'Ab b')), ('translate', ('bytes', b'ab b')), ('translate delete', ('bytes', b'ab b')), ('join', ('bytes', b'1ab b2')), ('[:]', ('bytes', b'ab b')), ('[::2]', ('bytes', b'a '))]",
    'results for an all-space bytearray subclass': "[('+', ('bytearray', b'   z')), ('+ empty', ('bytearray', b'   ')), ('* 2', ('bytearray', b'      ')), ('%', ('bytearray', b'   q')), ('% no args', ('bytearray', b'   ')), ('strip()', ('bytearray', b'')), ('lstrip()', ('bytearray', b'')), ('rstrip()', ('bytearray', b'')), ('strip(chars)', ('bytearray', b'   ')), ('removeprefix', ('bytearray', b'   ')), ('removesuffix', ('bytearray', b'   ')), ('removeprefix miss', ('bytearray', b'   ')), ('removesuffix miss', ('bytearray', b'   ')), ('removeprefix all', ('bytearray', b'')), ('replace', ('bytearray', b'   ')), ('replace count 1', ('bytearray', b'   ')), ('replace count 0', ('bytearray', b'   ')), ('replace miss', ('bytearray', b'   ')), ('replace empty old', ('bytearray', b'- - - -')), ('replace empty old count 1', ('bytearray', b'-   ')), ('partition', [('bytearray', b'   '), ('bytearray', b''), ('bytearray', b'')]), ('rpartition', [('bytearray', b''), ('bytearray', b''), ('bytearray', b'   ')]), ('partition miss', [('bytearray', b'   '), ('bytearray', b''), ('bytearray', b'')]), ('rpartition miss', [('bytearray', b''), ('bytearray', b''), ('bytearray', b'   ')]), ('split(sep)', [('bytearray', b'   ')]), ('rsplit(sep)', [('bytearray', b'   ')]), ('split miss', [('bytearray', b'   ')]), ('split()', []), ('rsplit()', []), ('split(None, 1)', []), ('rsplit(None, 1)', []), ('splitlines', [('bytearray', b'   '), ('bytearray', b'2'), ('bytearray', b'3')]), ('splitlines(True)', [('bytearray', b'   \\n'), ('bytearray', b'2\\r\\n'), ('bytearray', b'3')]), ('ljust', ('bytearray', b'        ')), ('rjust', ('bytearray', b'        ')), ('center', ('bytearray', b'        ')), ('zfill', ('bytearray', b'00000   ')), ('ljust(0)', ('bytearray', b'   ')), ('rjust(0)', ('bytearray', b'   ')), ('center(0)', ('bytearray', b'   ')), ('zfill(0)', ('bytearray', b'   ')), ('expandtabs', ('bytearray', b'        1')), ('expandtabs no tab', ('bytearray', b'   ')), ('upper', ('bytearray', b'   ')), ('lower', ('bytearray', b'   ')), ('swapcase', ('bytearray', b'   ')), ('title', ('bytearray', b'   ')), ('capitalize', ('bytearray', b'   ')), ('translate', ('bytearray', b'   ')), ('translate delete', ('bytearray', b'   ')), ('join', ('bytearray', b'1   2')), ('[:]', ('bytearray', b'   ')), ('[::2]', ('bytearray', b'  '))]",
    'results for an empty bytes subclass': "[('+', ('bytes', b'z')), ('+ empty', ('bytes', b'')), ('* 2', ('bytes', b'')), ('%', ('bytes', b'q')), ('% no args', ('bytes', b'')), ('strip()', ('bytes', b'')), ('lstrip()', ('bytes', b'')), ('rstrip()', ('bytes', b'')), ('strip(chars)', ('bytes', b'')), ('removeprefix', ('bytes', b'')), ('removesuffix', ('bytes', b'')), ('removeprefix miss', ('bytes', b'')), ('removesuffix miss', ('bytes', b'')), ('removeprefix all', ('bytes', b'')), ('replace', ('bytes', b'')), ('replace count 1', ('bytes', b'')), ('replace count 0', ('bytes', b'')), ('replace miss', ('bytes', b'')), ('replace empty old', ('bytes', b'-')), ('replace empty old count 1', ('bytes', b'-')), ('partition', [('B', b''), ('bytes', b''), ('bytes', b'')]), ('rpartition', [('bytes', b''), ('bytes', b''), ('B', b'')]), ('partition miss', [('B', b''), ('bytes', b''), ('bytes', b'')]), ('rpartition miss', [('bytes', b''), ('bytes', b''), ('B', b'')]), ('split(sep)', [('bytes', b'')]), ('rsplit(sep)', [('bytes', b'')]), ('split miss', [('bytes', b'')]), ('split()', []), ('rsplit()', []), ('split(None, 1)', []), ('rsplit(None, 1)', []), ('splitlines', [('bytes', b''), ('bytes', b'2'), ('bytes', b'3')]), ('splitlines(True)', [('bytes', b'\\n'), ('bytes', b'2\\r\\n'), ('bytes', b'3')]), ('ljust', ('bytes', b'        ')), ('rjust', ('bytes', b'        ')), ('center', ('bytes', b'        ')), ('zfill', ('bytes', b'00000000')), ('ljust(0)', ('bytes', b'')), ('rjust(0)', ('bytes', b'')), ('center(0)', ('bytes', b'')), ('zfill(0)', ('bytes', b'')), ('expandtabs', ('bytes', b'        1')), ('expandtabs no tab', ('bytes', b'')), ('upper', ('bytes', b'')), ('lower', ('bytes', b'')), ('swapcase', ('bytes', b'')), ('title', ('bytes', b'')), ('capitalize', ('bytes', b'')), ('translate', ('bytes', b'')), ('translate delete', ('bytes', b'')), ('join', ('bytes', b'12')), ('[:]', ('bytes', b'')), ('[::2]', ('bytes', b''))]",
    'results for bytearray': "[('+', ('bytearray', b'ab bz')), ('+ empty', ('bytearray', b'ab b')), ('* 2', ('bytearray', b'ab bab b')), ('%', ('bytearray', b'ab bq')), ('% no args', ('bytearray', b'ab b')), ('strip()', ('bytearray', b'ab b')), ('lstrip()', ('bytearray', b'ab b')), ('rstrip()', ('bytearray', b'ab b')), ('strip(chars)', ('bytearray', b'b b')), ('removeprefix', ('bytearray', b'b b')), ('removesuffix', ('bytearray', b'ab ')), ('removeprefix miss', ('bytearray', b'ab b')), ('removesuffix miss', ('bytearray', b'ab b')), ('removeprefix all', ('bytearray', b'')), ('replace', ('bytearray', b'Ab b')), ('replace count 1', ('bytearray', b'Ab b')), ('replace count 0', ('bytearray', b'ab b')), ('replace miss', ('bytearray', b'ab b')), ('replace empty old', ('bytearray', b'-a-b- -b-')), ('replace empty old count 1', ('bytearray', b'-ab b')), ('partition', [('bytearray', b''), ('bytearray', b'a'), ('bytearray', b'b b')]), ('rpartition', [('bytearray', b''), ('bytearray', b'a'), ('bytearray', b'b b')]), ('partition miss', [('bytearray', b'ab b'), ('bytearray', b''), ('bytearray', b'')]), ('rpartition miss', [('bytearray', b''), ('bytearray', b''), ('bytearray', b'ab b')]), ('split(sep)', [('bytearray', b''), ('bytearray', b'b b')]), ('rsplit(sep)', [('bytearray', b''), ('bytearray', b'b b')]), ('split miss', [('bytearray', b'ab b')]), ('split()', [('bytearray', b'ab'), ('bytearray', b'b')]), ('rsplit()', [('bytearray', b'ab'), ('bytearray', b'b')]), ('split(None, 1)', [('bytearray', b'ab'), ('bytearray', b'b')]), ('rsplit(None, 1)', [('bytearray', b'ab'), ('bytearray', b'b')]), ('splitlines', [('bytearray', b'ab b'), ('bytearray', b'2'), ('bytearray', b'3')]), ('splitlines(True)', [('bytearray', b'ab b\\n'), ('bytearray', b'2\\r\\n'), ('bytearray', b'3')]), ('ljust', ('bytearray', b'ab b    ')), ('rjust', ('bytearray', b'    ab b')), ('center', ('bytearray', b'  ab b  ')), ('zfill', ('bytearray', b'0000ab b')), ('ljust(0)', ('bytearray', b'ab b')), ('rjust(0)', ('bytearray', b'ab b')), ('center(0)', ('bytearray', b'ab b')), ('zfill(0)', ('bytearray', b'ab b')), ('expandtabs', ('bytearray', b'ab b    1')), ('expandtabs no tab', ('bytearray', b'ab b')), ('upper', ('bytearray', b'AB B')), ('lower', ('bytearray', b'ab b')), ('swapcase', ('bytearray', b'AB B')), ('title', ('bytearray', b'Ab B')), ('capitalize', ('bytearray', b'Ab b')), ('translate', ('bytearray', b'ab b')), ('translate delete', ('bytearray', b'ab b')), ('join', ('bytearray', b'1ab b2')), ('[:]', ('bytearray', b'ab b')), ('[::2]', ('bytearray', b'a '))]",
    'results for bytes': "[('+', ('bytes', b'ab bz')), ('+ empty', ('bytes', b'ab b')), ('* 2', ('bytes', b'ab bab b')), ('%', ('bytes', b'ab bq')), ('% no args', ('bytes', b'ab b')), ('strip()', ('bytes', b'ab b')), ('lstrip()', ('bytes', b'ab b')), ('rstrip()', ('bytes', b'ab b')), ('strip(chars)', ('bytes', b'b b')), ('removeprefix', ('bytes', b'b b')), ('removesuffix', ('bytes', b'ab ')), ('removeprefix miss', ('bytes', b'ab b')), ('removesuffix miss', ('bytes', b'ab b')), ('removeprefix all', ('bytes', b'')), ('replace', ('bytes', b'Ab b')), ('replace count 1', ('bytes', b'Ab b')), ('replace count 0', ('bytes', b'ab b')), ('replace miss', ('bytes', b'ab b')), ('replace empty old', ('bytes', b'-a-b- -b-')), ('replace empty old count 1', ('bytes', b'-ab b')), ('partition', [('bytes', b''), ('bytes', b'a'), ('bytes', b'b b')]), ('rpartition', [('bytes', b''), ('bytes', b'a'), ('bytes', b'b b')]), ('partition miss', [('bytes', b'ab b'), ('bytes', b''), ('bytes', b'')]), ('rpartition miss', [('bytes', b''), ('bytes', b''), ('bytes', b'ab b')]), ('split(sep)', [('bytes', b''), ('bytes', b'b b')]), ('rsplit(sep)', [('bytes', b''), ('bytes', b'b b')]), ('split miss', [('bytes', b'ab b')]), ('split()', [('bytes', b'ab'), ('bytes', b'b')]), ('rsplit()', [('bytes', b'ab'), ('bytes', b'b')]), ('split(None, 1)', [('bytes', b'ab'), ('bytes', b'b')]), ('rsplit(None, 1)', [('bytes', b'ab'), ('bytes', b'b')]), ('splitlines', [('bytes', b'ab b'), ('bytes', b'2'), ('bytes', b'3')]), ('splitlines(True)', [('bytes', b'ab b\\n'), ('bytes', b'2\\r\\n'), ('bytes', b'3')]), ('ljust', ('bytes', b'ab b    ')), ('rjust', ('bytes', b'    ab b')), ('center', ('bytes', b'  ab b  ')), ('zfill', ('bytes', b'0000ab b')), ('ljust(0)', ('bytes', b'ab b')), ('rjust(0)', ('bytes', b'ab b')), ('center(0)', ('bytes', b'ab b')), ('zfill(0)', ('bytes', b'ab b')), ('expandtabs', ('bytes', b'ab b    1')), ('expandtabs no tab', ('bytes', b'ab b')), ('upper', ('bytes', b'AB B')), ('lower', ('bytes', b'ab b')), ('swapcase', ('bytes', b'AB B')), ('title', ('bytes', b'Ab B')), ('capitalize', ('bytes', b'Ab b')), ('translate', ('bytes', b'ab b')), ('translate delete', ('bytes', b'ab b')), ('join', ('bytes', b'1ab b2')), ('[:]', ('bytes', b'ab b')), ('[::2]', ('bytes', b'a '))]",
    'the separator partition answers': "[('bytearray', True), ('bytes', True), ('bytearray', False), ('bytearray', False)]",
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

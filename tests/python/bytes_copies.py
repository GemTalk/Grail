"""bytes and bytearray copy their bytes with one primitive copy (#2974).

About 25 methods built their result a byte at a time, about 38 ns a byte, so
copying, concatenating or joining a megabyte took ~40 ms where CPython takes
tens of microseconds: the copy constructors (``bytes(bytearray)'',
``bytearray(bytes)'', a subclass's ``__bytes__''), ``+'', ``join'', the
strips, ``removeprefix'' and ``removesuffix'', ``partition'' and
``rpartition'', ``rsplit'', the padding methods, ``%'', ``translate'' with a
delete set, ``replace'' with an empty old, and ``bytearray.copy''.  Each now
copies its bytes with one replaceFrom:to:with:startingAt:, and the padding
methods double their fill the same way.

What must not change is every answer: each method on empty, short and
edge-placed operands, the result type for bytes, bytearray and (where
Grail already agrees: #2999) their subclasses, the buffers ``+'' and ``join'' accept, and a 1 MB result equal
byte for byte to what it copies.  The last rows time each 1 MB operation
against slicing 1 MB, which was already one primitive copy: about the same in
CPython, and several hundred times as long here before.

EXPECTED is CPython 3.14's output, printed by ``--emit''; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import array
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


SOURCES = (b'', b'a', b'abc', bytes(range(256)))

t('bytes(bytearray) and bytearray(bytes)',
  lambda: [(typed(bytes(bytearray(s))), typed(bytearray(s)), typed(bytearray(bytearray(s)))) for s in SOURCES])
t('subclass constructors copy',
  lambda: [typed(B(bytearray(b'xy'))), typed(BA(b'xy')), typed(BA(bytearray(b'xy'))), typed(B(B(b'xy')))])
t('a bytes subclass __bytes__ answers plain bytes',
  lambda: [typed(B(b'xy').__bytes__()), typed(bytes(B(b'xy'))), typed(B(b'').__bytes__())])
t('bytearray.copy is a new bytearray',
  lambda: [(typed(b.copy()), b.copy() is b) for b in (bytearray(), bytearray(b'abc'), BA(b'abc'))])
t('bytes from a str and an encoding',
  lambda: [typed(bytes('h\u00e9', 'utf-8')), typed(bytearray('h\u00e9', 'latin-1')), typed(BA('ab', 'ascii'))])

t('concatenation',
  lambda: [typed(x + y) for x in (b'', b'ab', bytearray(b'cd'))
           for y in (b'', b'xy', bytearray(b'z'), B(b'w'), BA(b'v'))])
t('concatenation takes any buffer',
  lambda: [typed(b'ab' + memoryview(b'cd')), typed(bytearray(b'ab') + array.array('B', [1, 2])),
           typed(b'' + memoryview(b'')), typed(b'ab' + memoryview(b'abcdef')[1:4])])
t('concatenating a bytes with itself', lambda: [typed(b + b) for b in (b'ab', bytearray(b'cd'))])
t('concatenating a str is refused', lambda: b'ab' + 'cd')

t('join',
  lambda: [typed(sep.join(parts)) for sep in (b'', b', ', bytearray(b'-'), B(b'+'))
           for parts in ([], [b'a'], [b'a', b'', b'bc'], [bytearray(b'x'), memoryview(b'yz'), b'w'])])
t('join of a generator of bytearrays', lambda: typed(b'|'.join(bytearray(bytes([c])) for c in b'abc')))

STRIP = (b'', b'   ', b'  ab c  ', b'\t\nab\x0b', b'abc')
t('strip, lstrip and rstrip',
  lambda: [(typed(s.strip()), typed(s.lstrip()), typed(s.rstrip())) for s in STRIP])
t('strip, lstrip and rstrip with chars',
  lambda: [(typed(s.strip(b'xa')), typed(s.lstrip(b'xa')), typed(s.rstrip(b'xa')))
           for s in (b'', b'xax', b'xabcax', b'bcd')])
t('bytearray strips answer bytearrays',
  lambda: [typed(bytearray(b'  ab  ').strip()), typed(BA(b'xabx').lstrip(b'x')), typed(BA(b' ab ').rstrip(b' '))])

t('removeprefix and removesuffix',
  lambda: [(typed(s.removeprefix(p)), typed(s.removesuffix(p)))
           for s in (b'', b'abcab', bytearray(b'abab'))
           for p in (b'', b'ab', b'abcab', b'zz')])

t('partition and rpartition',
  lambda: [[typed(x) for x in s.partition(sep)] + [typed(x) for x in s.rpartition(sep)]
           for s in (b'', b'a=b=c', b'=abc', b'abc=', b'k==v')
           for sep in (b'=', b'==', b'zz')])
t('a bytearray partition copies the parts around the separator',
  lambda: [[typed(x) for x in (parts[0], parts[2])]
           for parts in (bytearray(b'k==v').partition(b'=='), bytearray(b'k==v').rpartition(b'='),
                         bytearray(b'kv').partition(b'='), bytearray(b'kv').rpartition(b'='))])

t('rsplit',
  lambda: [[typed(x) for x in s.rsplit(sep, n)]
           for s in (b'', b'a,b,,c', b',a,', bytearray(b'x--y--z'))
           for sep in (b',', b'--')
           for n in (-1, 0, 1, 2)])

t('ljust, rjust and center',
  lambda: [(typed(s.ljust(w, b'*')), typed(s.rjust(w, b'*')), typed(s.center(w, b'*')))
           for s in (b'', b'a', b'abc', bytearray(b'ab'))
           for w in (-1, 0, 2, 3, 4, 7, 8)])
t('padding with the default fill', lambda: [typed(b'ab'.ljust(5)), typed(b'ab'.rjust(5)), typed(b'ab'.center(5))])
t('zfill',
  lambda: [typed(s.zfill(w)) for s in (b'', b'7', b'-7', b'+42', b'-', bytearray(b'12'))
           for w in (0, 1, 2, 3, 6)])

t('percent formatting',
  lambda: [typed(b'%s-%d' % (b'ab', 7)), typed(b'%(key)s/%(k)r' % {b'key': b'v', b'k': 1}),
           typed(bytearray(b'<%s>') % b'x'), typed(b'%5s|%-5s|' % (b'ab', b'cd')),
           typed(b'' % ())])

TABLE = bytes(range(255, -1, -1))
t('translate with a delete set',
  lambda: [typed(s.translate(table, delete))
           for s in (b'', b'abcabc', bytearray(b'hello'))
           for table in (None, TABLE)
           for delete in (b'', b'b', b'abc')])

t('replace with an empty old',
  lambda: [typed(s.replace(b'', new, n))
           for s in (b'', b'a', b'abc', bytearray(b'xy'))
           for new in (b'', b'-', b'<>')
           for n in (-1, 0, 1, 2, 5)])
t('replace on a bytearray answers a bytearray',
  lambda: [typed(bytearray(b'aXb').replace(b'X', b'-')), typed(bytearray(b'ab').replace(b'', b'-')),
           typed(b'aXb'.replace(bytearray(b'X'), bytearray(b'-')))])

# A megabyte, every result checked byte for byte against what it copies.
MB = 1 << 20
BIG = bytes(range(256)) * 4096
BIGBA = bytearray(BIG)
SPACED = b' ' + BIG + b' '


def big_rows():
    # BIG holds every byte value, but never two equal bytes in a row.
    head, sep, tail = (BIG + b'==' + BIG).partition(b'==')
    joined = b'--'.join((BIG, BIG))
    return [
        bytes(BIGBA) == BIG, bytearray(BIG) == BIGBA, BIGBA.copy() == BIGBA,
        (BIG + b'x')[:-1] == BIG, (b'x' + BIGBA)[1:] == BIGBA,
        joined[:MB] == BIG and joined[MB:MB + 2] == b'--' and joined[MB + 2:] == BIG,
        SPACED.strip() == BIG, SPACED.lstrip()[:-1] == BIG, SPACED.rstrip()[1:] == BIG,
        (b'ab' + BIG).removeprefix(b'ab') == BIG, (BIG + b'yz').removesuffix(b'yz') == BIG,
        head == BIG and sep == b'==' and tail == BIG,
        BIG.ljust(MB + 5, b'.') == BIG + b'.....', BIG.rjust(2 * MB, b'.') == b'.' * MB + BIG,
        BIG.center(MB + 3, b'.') == b'..' + BIG + b'.', b'-1'.zfill(MB) == b'-' + b'0' * (MB - 2) + b'1',
    ]


t('1 MB results equal what they copy', big_rows)


def best_of(thunk):
    best = None
    for _ in range(5):
        start = time.perf_counter()
        for _ in range(4):
            thunk()
        took = time.perf_counter() - start
        best = took if best is None else min(best, took)
    return best


def about_a_slice(thunk):
    # Several hundred times a 1 MB slice, which is one primitive copy, while
    # every byte was copied one at a time.  The machine's speed cancels out.
    return best_of(thunk) < 20 * best_of(lambda: BIG[1:])


PREFIXED = b'ab' + BIG
TWO = (BIG, b'x')

t('a 1 MB bytes(bytearray) costs about a 1 MB slice', lambda: about_a_slice(lambda: bytes(BIGBA)))
t('a 1 MB bytearray(bytes) costs about a 1 MB slice', lambda: about_a_slice(lambda: bytearray(BIG)))
t('a 1 MB bytearray.copy costs about a 1 MB slice', lambda: about_a_slice(BIGBA.copy))
t('a 1 MB bytes + costs about a 1 MB slice', lambda: about_a_slice(lambda: BIG + b'x'))
t('a 1 MB bytearray + costs about a 1 MB slice', lambda: about_a_slice(lambda: BIGBA + b'x'))
t('a 1 MB join costs about a 1 MB slice', lambda: about_a_slice(lambda: b''.join(TWO)))
t('a 1 MB strip costs about a 1 MB slice', lambda: about_a_slice(SPACED.strip))
t('a 1 MB removeprefix costs about a 1 MB slice', lambda: about_a_slice(lambda: PREFIXED.removeprefix(b'ab')))
t('a 1 MB ljust costs about a 1 MB slice', lambda: about_a_slice(lambda: BIG.ljust(2 * MB)))
t('a 1 MB zfill costs about a 1 MB slice', lambda: about_a_slice(lambda: b'7'.zfill(MB)))


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    '1 MB results equal what they copy': '[True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True]',
    'a 1 MB bytearray + costs about a 1 MB slice': 'True',
    'a 1 MB bytearray(bytes) costs about a 1 MB slice': 'True',
    'a 1 MB bytearray.copy costs about a 1 MB slice': 'True',
    'a 1 MB bytes + costs about a 1 MB slice': 'True',
    'a 1 MB bytes(bytearray) costs about a 1 MB slice': 'True',
    'a 1 MB join costs about a 1 MB slice': 'True',
    'a 1 MB ljust costs about a 1 MB slice': 'True',
    'a 1 MB removeprefix costs about a 1 MB slice': 'True',
    'a 1 MB strip costs about a 1 MB slice': 'True',
    'a 1 MB zfill costs about a 1 MB slice': 'True',
    'a bytearray partition copies the parts around the separator': "[[('bytearray', b'k'), ('bytearray', b'v')], [('bytearray', b'k='), ('bytearray', b'v')], [('bytearray', b'kv'), ('bytearray', b'')], [('bytearray', b''), ('bytearray', b'kv')]]",
    'a bytes subclass __bytes__ answers plain bytes': "[('bytes', b'xy'), ('bytes', b'xy'), ('bytes', b'')]",
    'bytearray strips answer bytearrays': "[('bytearray', b'ab'), ('bytearray', b'abx'), ('bytearray', b' ab')]",
    'bytearray.copy is a new bytearray': "[(('bytearray', b''), False), (('bytearray', b'abc'), False), (('bytearray', b'abc'), False)]",
    'bytes from a str and an encoding': "[('bytes', b'h\\xc3\\xa9'), ('bytearray', b'h\\xe9'), ('BA', b'ab')]",
    'bytes(bytearray) and bytearray(bytes)': '[((\'bytes\', b\'\'), (\'bytearray\', b\'\'), (\'bytearray\', b\'\')), ((\'bytes\', b\'a\'), (\'bytearray\', b\'a\'), (\'bytearray\', b\'a\')), ((\'bytes\', b\'abc\'), (\'bytearray\', b\'abc\'), (\'bytearray\', b\'abc\')), ((\'bytes\', b\'\\x00\\x01\\x02\\x03\\x04\\x05\\x06\\x07\\x08\\t\\n\\x0b\\x0c\\r\\x0e\\x0f\\x10\\x11\\x12\\x13\\x14\\x15\\x16\\x17\\x18\\x19\\x1a\\x1b\\x1c\\x1d\\x1e\\x1f !"#$%&\\\'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\\\]^_`abcdefghijklmnopqrstuvwxyz{|}~\\x7f\\x80\\x81\\x82\\x83\\x84\\x85\\x86\\x87\\x88\\x89\\x8a\\x8b\\x8c\\x8d\\x8e\\x8f\\x90\\x91\\x92\\x93\\x94\\x95\\x96\\x97\\x98\\x99\\x9a\\x9b\\x9c\\x9d\\x9e\\x9f\\xa0\\xa1\\xa2\\xa3\\xa4\\xa5\\xa6\\xa7\\xa8\\xa9\\xaa\\xab\\xac\\xad\\xae\\xaf\\xb0\\xb1\\xb2\\xb3\\xb4\\xb5\\xb6\\xb7\\xb8\\xb9\\xba\\xbb\\xbc\\xbd\\xbe\\xbf\\xc0\\xc1\\xc2\\xc3\\xc4\\xc5\\xc6\\xc7\\xc8\\xc9\\xca\\xcb\\xcc\\xcd\\xce\\xcf\\xd0\\xd1\\xd2\\xd3\\xd4\\xd5\\xd6\\xd7\\xd8\\xd9\\xda\\xdb\\xdc\\xdd\\xde\\xdf\\xe0\\xe1\\xe2\\xe3\\xe4\\xe5\\xe6\\xe7\\xe8\\xe9\\xea\\xeb\\xec\\xed\\xee\\xef\\xf0\\xf1\\xf2\\xf3\\xf4\\xf5\\xf6\\xf7\\xf8\\xf9\\xfa\\xfb\\xfc\\xfd\\xfe\\xff\'), (\'bytearray\', b\'\\x00\\x01\\x02\\x03\\x04\\x05\\x06\\x07\\x08\\t\\n\\x0b\\x0c\\r\\x0e\\x0f\\x10\\x11\\x12\\x13\\x14\\x15\\x16\\x17\\x18\\x19\\x1a\\x1b\\x1c\\x1d\\x1e\\x1f !"#$%&\\\'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\\\]^_`abcdefghijklmnopqrstuvwxyz{|}~\\x7f\\x80\\x81\\x82\\x83\\x84\\x85\\x86\\x87\\x88\\x89\\x8a\\x8b\\x8c\\x8d\\x8e\\x8f\\x90\\x91\\x92\\x93\\x94\\x95\\x96\\x97\\x98\\x99\\x9a\\x9b\\x9c\\x9d\\x9e\\x9f\\xa0\\xa1\\xa2\\xa3\\xa4\\xa5\\xa6\\xa7\\xa8\\xa9\\xaa\\xab\\xac\\xad\\xae\\xaf\\xb0\\xb1\\xb2\\xb3\\xb4\\xb5\\xb6\\xb7\\xb8\\xb9\\xba\\xbb\\xbc\\xbd\\xbe\\xbf\\xc0\\xc1\\xc2\\xc3\\xc4\\xc5\\xc6\\xc7\\xc8\\xc9\\xca\\xcb\\xcc\\xcd\\xce\\xcf\\xd0\\xd1\\xd2\\xd3\\xd4\\xd5\\xd6\\xd7\\xd8\\xd9\\xda\\xdb\\xdc\\xdd\\xde\\xdf\\xe0\\xe1\\xe2\\xe3\\xe4\\xe5\\xe6\\xe7\\xe8\\xe9\\xea\\xeb\\xec\\xed\\xee\\xef\\xf0\\xf1\\xf2\\xf3\\xf4\\xf5\\xf6\\xf7\\xf8\\xf9\\xfa\\xfb\\xfc\\xfd\\xfe\\xff\'), (\'bytearray\', b\'\\x00\\x01\\x02\\x03\\x04\\x05\\x06\\x07\\x08\\t\\n\\x0b\\x0c\\r\\x0e\\x0f\\x10\\x11\\x12\\x13\\x14\\x15\\x16\\x17\\x18\\x19\\x1a\\x1b\\x1c\\x1d\\x1e\\x1f !"#$%&\\\'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\\\]^_`abcdefghijklmnopqrstuvwxyz{|}~\\x7f\\x80\\x81\\x82\\x83\\x84\\x85\\x86\\x87\\x88\\x89\\x8a\\x8b\\x8c\\x8d\\x8e\\x8f\\x90\\x91\\x92\\x93\\x94\\x95\\x96\\x97\\x98\\x99\\x9a\\x9b\\x9c\\x9d\\x9e\\x9f\\xa0\\xa1\\xa2\\xa3\\xa4\\xa5\\xa6\\xa7\\xa8\\xa9\\xaa\\xab\\xac\\xad\\xae\\xaf\\xb0\\xb1\\xb2\\xb3\\xb4\\xb5\\xb6\\xb7\\xb8\\xb9\\xba\\xbb\\xbc\\xbd\\xbe\\xbf\\xc0\\xc1\\xc2\\xc3\\xc4\\xc5\\xc6\\xc7\\xc8\\xc9\\xca\\xcb\\xcc\\xcd\\xce\\xcf\\xd0\\xd1\\xd2\\xd3\\xd4\\xd5\\xd6\\xd7\\xd8\\xd9\\xda\\xdb\\xdc\\xdd\\xde\\xdf\\xe0\\xe1\\xe2\\xe3\\xe4\\xe5\\xe6\\xe7\\xe8\\xe9\\xea\\xeb\\xec\\xed\\xee\\xef\\xf0\\xf1\\xf2\\xf3\\xf4\\xf5\\xf6\\xf7\\xf8\\xf9\\xfa\\xfb\\xfc\\xfd\\xfe\\xff\'))]',
    'concatenating a bytes with itself': "[('bytes', b'abab'), ('bytearray', b'cdcd')]",
    'concatenating a str is refused': "TypeError: can't concat str to bytes",
    'concatenation': "[('bytes', b''), ('bytes', b'xy'), ('bytes', b'z'), ('bytes', b'w'), ('bytes', b'v'), ('bytes', b'ab'), ('bytes', b'abxy'), ('bytes', b'abz'), ('bytes', b'abw'), ('bytes', b'abv'), ('bytearray', b'cd'), ('bytearray', b'cdxy'), ('bytearray', b'cdz'), ('bytearray', b'cdw'), ('bytearray', b'cdv')]",
    'concatenation takes any buffer': "[('bytes', b'abcd'), ('bytearray', b'ab\\x01\\x02'), ('bytes', b''), ('bytes', b'abbcd')]",
    'join': "[('bytes', b''), ('bytes', b'a'), ('bytes', b'abc'), ('bytes', b'xyzw'), ('bytes', b''), ('bytes', b'a'), ('bytes', b'a, , bc'), ('bytes', b'x, yz, w'), ('bytearray', b''), ('bytearray', b'a'), ('bytearray', b'a--bc'), ('bytearray', b'x-yz-w'), ('bytes', b''), ('bytes', b'a'), ('bytes', b'a++bc'), ('bytes', b'x+yz+w')]",
    'join of a generator of bytearrays': "('bytes', b'a|b|c')",
    'ljust, rjust and center': "[(('bytes', b''), ('bytes', b''), ('bytes', b'')), (('bytes', b''), ('bytes', b''), ('bytes', b'')), (('bytes', b'**'), ('bytes', b'**'), ('bytes', b'**')), (('bytes', b'***'), ('bytes', b'***'), ('bytes', b'***')), (('bytes', b'****'), ('bytes', b'****'), ('bytes', b'****')), (('bytes', b'*******'), ('bytes', b'*******'), ('bytes', b'*******')), (('bytes', b'********'), ('bytes', b'********'), ('bytes', b'********')), (('bytes', b'a'), ('bytes', b'a'), ('bytes', b'a')), (('bytes', b'a'), ('bytes', b'a'), ('bytes', b'a')), (('bytes', b'a*'), ('bytes', b'*a'), ('bytes', b'a*')), (('bytes', b'a**'), ('bytes', b'**a'), ('bytes', b'*a*')), (('bytes', b'a***'), ('bytes', b'***a'), ('bytes', b'*a**')), (('bytes', b'a******'), ('bytes', b'******a'), ('bytes', b'***a***')), (('bytes', b'a*******'), ('bytes', b'*******a'), ('bytes', b'***a****')), (('bytes', b'abc'), ('bytes', b'abc'), ('bytes', b'abc')), (('bytes', b'abc'), ('bytes', b'abc'), ('bytes', b'abc')), (('bytes', b'abc'), ('bytes', b'abc'), ('bytes', b'abc')), (('bytes', b'abc'), ('bytes', b'abc'), ('bytes', b'abc')), (('bytes', b'abc*'), ('bytes', b'*abc'), ('bytes', b'abc*')), (('bytes', b'abc****'), ('bytes', b'****abc'), ('bytes', b'**abc**')), (('bytes', b'abc*****'), ('bytes', b'*****abc'), ('bytes', b'**abc***')), (('bytearray', b'ab'), ('bytearray', b'ab'), ('bytearray', b'ab')), (('bytearray', b'ab'), ('bytearray', b'ab'), ('bytearray', b'ab')), (('bytearray', b'ab'), ('bytearray', b'ab'), ('bytearray', b'ab')), (('bytearray', b'ab*'), ('bytearray', b'*ab'), ('bytearray', b'*ab')), (('bytearray', b'ab**'), ('bytearray', b'**ab'), ('bytearray', b'*ab*')), (('bytearray', b'ab*****'), ('bytearray', b'*****ab'), ('bytearray', b'***ab**')), (('bytearray', b'ab******'), ('bytearray', b'******ab'), ('bytearray', b'***ab***'))]",
    'padding with the default fill': "[('bytes', b'ab   '), ('bytes', b'   ab'), ('bytes', b'  ab ')]",
    'partition and rpartition': "[[('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b'')], [('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b'')], [('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b'')], [('bytes', b'a'), ('bytes', b'='), ('bytes', b'b=c'), ('bytes', b'a=b'), ('bytes', b'='), ('bytes', b'c')], [('bytes', b'a=b=c'), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b'a=b=c')], [('bytes', b'a=b=c'), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b'a=b=c')], [('bytes', b''), ('bytes', b'='), ('bytes', b'abc'), ('bytes', b''), ('bytes', b'='), ('bytes', b'abc')], [('bytes', b'=abc'), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b'=abc')], [('bytes', b'=abc'), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b'=abc')], [('bytes', b'abc'), ('bytes', b'='), ('bytes', b''), ('bytes', b'abc'), ('bytes', b'='), ('bytes', b'')], [('bytes', b'abc='), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b'abc=')], [('bytes', b'abc='), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b'abc=')], [('bytes', b'k'), ('bytes', b'='), ('bytes', b'=v'), ('bytes', b'k='), ('bytes', b'='), ('bytes', b'v')], [('bytes', b'k'), ('bytes', b'=='), ('bytes', b'v'), ('bytes', b'k'), ('bytes', b'=='), ('bytes', b'v')], [('bytes', b'k==v'), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b'k==v')]]",
    'percent formatting': "[('bytes', b'ab-7'), ('bytes', b'v/1'), ('bytearray', b'<x>'), ('bytes', b'   ab|cd   |'), ('bytes', b'')]",
    'removeprefix and removesuffix': "[(('bytes', b''), ('bytes', b'')), (('bytes', b''), ('bytes', b'')), (('bytes', b''), ('bytes', b'')), (('bytes', b''), ('bytes', b'')), (('bytes', b'abcab'), ('bytes', b'abcab')), (('bytes', b'cab'), ('bytes', b'abc')), (('bytes', b''), ('bytes', b'')), (('bytes', b'abcab'), ('bytes', b'abcab')), (('bytearray', b'abab'), ('bytearray', b'abab')), (('bytearray', b'ab'), ('bytearray', b'ab')), (('bytearray', b'abab'), ('bytearray', b'abab')), (('bytearray', b'abab'), ('bytearray', b'abab'))]",
    'replace on a bytearray answers a bytearray': "[('bytearray', b'a-b'), ('bytearray', b'-a-b-'), ('bytes', b'a-b')]",
    'replace with an empty old': "[('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b'-'), ('bytes', b''), ('bytes', b'-'), ('bytes', b'-'), ('bytes', b'-'), ('bytes', b'<>'), ('bytes', b''), ('bytes', b'<>'), ('bytes', b'<>'), ('bytes', b'<>'), ('bytes', b'a'), ('bytes', b'a'), ('bytes', b'a'), ('bytes', b'a'), ('bytes', b'a'), ('bytes', b'-a-'), ('bytes', b'a'), ('bytes', b'-a'), ('bytes', b'-a-'), ('bytes', b'-a-'), ('bytes', b'<>a<>'), ('bytes', b'a'), ('bytes', b'<>a'), ('bytes', b'<>a<>'), ('bytes', b'<>a<>'), ('bytes', b'abc'), ('bytes', b'abc'), ('bytes', b'abc'), ('bytes', b'abc'), ('bytes', b'abc'), ('bytes', b'-a-b-c-'), ('bytes', b'abc'), ('bytes', b'-abc'), ('bytes', b'-a-bc'), ('bytes', b'-a-b-c-'), ('bytes', b'<>a<>b<>c<>'), ('bytes', b'abc'), ('bytes', b'<>abc'), ('bytes', b'<>a<>bc'), ('bytes', b'<>a<>b<>c<>'), ('bytearray', b'xy'), ('bytearray', b'xy'), ('bytearray', b'xy'), ('bytearray', b'xy'), ('bytearray', b'xy'), ('bytearray', b'-x-y-'), ('bytearray', b'xy'), ('bytearray', b'-xy'), ('bytearray', b'-x-y'), ('bytearray', b'-x-y-'), ('bytearray', b'<>x<>y<>'), ('bytearray', b'xy'), ('bytearray', b'<>xy'), ('bytearray', b'<>x<>y'), ('bytearray', b'<>x<>y<>')]",
    'rsplit': "[[('bytes', b'')], [('bytes', b'')], [('bytes', b'')], [('bytes', b'')], [('bytes', b'')], [('bytes', b'')], [('bytes', b'')], [('bytes', b'')], [('bytes', b'a'), ('bytes', b'b'), ('bytes', b''), ('bytes', b'c')], [('bytes', b'a,b,,c')], [('bytes', b'a,b,'), ('bytes', b'c')], [('bytes', b'a,b'), ('bytes', b''), ('bytes', b'c')], [('bytes', b'a,b,,c')], [('bytes', b'a,b,,c')], [('bytes', b'a,b,,c')], [('bytes', b'a,b,,c')], [('bytes', b''), ('bytes', b'a'), ('bytes', b'')], [('bytes', b',a,')], [('bytes', b',a'), ('bytes', b'')], [('bytes', b''), ('bytes', b'a'), ('bytes', b'')], [('bytes', b',a,')], [('bytes', b',a,')], [('bytes', b',a,')], [('bytes', b',a,')], [('bytearray', b'x--y--z')], [('bytearray', b'x--y--z')], [('bytearray', b'x--y--z')], [('bytearray', b'x--y--z')], [('bytearray', b'x'), ('bytearray', b'y'), ('bytearray', b'z')], [('bytearray', b'x--y--z')], [('bytearray', b'x--y'), ('bytearray', b'z')], [('bytearray', b'x'), ('bytearray', b'y'), ('bytearray', b'z')]]",
    'strip, lstrip and rstrip': "[(('bytes', b''), ('bytes', b''), ('bytes', b'')), (('bytes', b''), ('bytes', b''), ('bytes', b'')), (('bytes', b'ab c'), ('bytes', b'ab c  '), ('bytes', b'  ab c')), (('bytes', b'ab'), ('bytes', b'ab\\x0b'), ('bytes', b'\\t\\nab')), (('bytes', b'abc'), ('bytes', b'abc'), ('bytes', b'abc'))]",
    'strip, lstrip and rstrip with chars': "[(('bytes', b''), ('bytes', b''), ('bytes', b'')), (('bytes', b''), ('bytes', b''), ('bytes', b'')), (('bytes', b'bc'), ('bytes', b'bcax'), ('bytes', b'xabc')), (('bytes', b'bcd'), ('bytes', b'bcd'), ('bytes', b'bcd'))]",
    'subclass constructors copy': "[('B', b'xy'), ('BA', b'xy'), ('BA', b'xy'), ('B', b'xy')]",
    'translate with a delete set': "[('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b''), ('bytes', b'abcabc'), ('bytes', b'acac'), ('bytes', b''), ('bytes', b'\\x9e\\x9d\\x9c\\x9e\\x9d\\x9c'), ('bytes', b'\\x9e\\x9c\\x9e\\x9c'), ('bytes', b''), ('bytearray', b'hello'), ('bytearray', b'hello'), ('bytearray', b'hello'), ('bytearray', b'\\x97\\x9a\\x93\\x93\\x90'), ('bytearray', b'\\x97\\x9a\\x93\\x93\\x90'), ('bytearray', b'\\x97\\x9a\\x93\\x93\\x90')]",
    'zfill': "[('bytes', b''), ('bytes', b'0'), ('bytes', b'00'), ('bytes', b'000'), ('bytes', b'000000'), ('bytes', b'7'), ('bytes', b'7'), ('bytes', b'07'), ('bytes', b'007'), ('bytes', b'000007'), ('bytes', b'-7'), ('bytes', b'-7'), ('bytes', b'-7'), ('bytes', b'-07'), ('bytes', b'-00007'), ('bytes', b'+42'), ('bytes', b'+42'), ('bytes', b'+42'), ('bytes', b'+42'), ('bytes', b'+00042'), ('bytes', b'-'), ('bytes', b'-'), ('bytes', b'-0'), ('bytes', b'-00'), ('bytes', b'-00000'), ('bytearray', b'12'), ('bytearray', b'12'), ('bytearray', b'12'), ('bytearray', b'012'), ('bytearray', b'000012')]",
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

"""The C API functions popular wheels import that Grail's shim went without
(#4139, src/c/shim/shim_wheels.cc), each called from C by _grail_demo.wapi.

Loaded by CPythonShimTestCase>>testTheFunctionsPopularWheelsImport; not
self-running, because CPython cannot import _grail_demo from here.  EXPECTED is
CPython 3.14's, from the same extension built against its Python.h.
"""

import contextvars
import hashlib
import math
import os
import random
import re
import sys
import threading
import types

import _grail_demo as d

w = d.wapi


def t(*a):
    try:
        r = w(*a)
    except BaseException as e:
        r = (
            type(e).__name__,
            re.sub(r'^\S+\.c:\d+: ', '', str(e)),
        )  # without CPython's own file and line
    return r


r = []


def p(n, *rows):
    for x in rows:
        r.append('%s %s' % (n, ascii(x)))


U = 'h\xe9llo \u20ac \U0001f600 x'
B = U.encode()
p(
    'dec',
    t('decode', B, None, None),
    t('decode', b'\xff\x00a\x00', 'utf-16', None),
    t('decode', b'\xe9', 'latin-1', None),
    t('decode', b'a\xff', None, None),
    t('decode', b'a\xff', None, 'replace'),
    t('decode', b'a', 'nope', None),
    t('decode', b'', 'ascii', None),
    t('decode_ascii', b'abc', None),
    t('decode_ascii', b'a\xe9', None),
    t('decode_ascii', b'a\xe9', 'ignore'),
)
for e in ('utf-16', 'utf-16-le', 'utf-16-be'):
    p('d16', t('decode_utf16', U.encode(e), 0), t('decode_utf16', U.encode(e), -1, 'replace'))
for e in ('utf-32', 'utf-32-le', 'utf-32-be'):
    p('d32', *(t('decode_utf32', U.encode(e), o, 'replace') for o in (0, -1)))
p(
    'd16x',
    t('decode_utf16', b'\xfe\xff\x00a', 0),
    t('decode_utf16', b'a\0b', 0),
    t('decode_utf32', b'\0\0\xfe\xff\0\0\0a', 0),
    t('decode_utf16', b'', 0),
)
p('enc', t('encodings', U), t('encodings', ''))
p('fs', t('fs', U), t('fs', 'a\udcff'), t('locale', U))


class P:
    def __fspath__(self):
        return 'p\xe9'


p(
    'path',
    t('fspath', 'a'),
    t('fspath', P()),
    t('fspath', 3),
    t('fsconverter', 'a\xe9'),
    t('fsconverter', b'a\xff'),
    t('fsconverter', P()),
    t('fsconverter', 'a\0b'),
    t('fsconverter', 3),
    t('fsdecoder', b'a\xff'),
    t('fsdecoder', 'a\xe9'),
    t('fsdecoder', P()),
    t('fsdecoder', 'a\0'),
    t('fsdecoder', None),
)
p(
    'wide',
    t('wide', U),
    t('wide', 'ab'),
    t('wide', 'a'),
    t('wide', 'a\0b'),
    t('wide', ''),
    t('wide_nosize', 'a\0b'),
    t('wide_nosize', U),
)
p(
    'split',
    t('split', 'a b  c', None, -1),
    t('split', 'a,b,c', ',', 1),
    t('split', 'a', "", -1),
    t('split', 'a', 3, -1),
    t('rsplit', 'a,b,c', ',', 1),
    t('rsplit', ' a b ', None, 1),
    t('splitlines', 'a\nb\r\nc', 0),
    t('splitlines', 'a\nb\r\nc', 1),
    t('partition', 'a=b=c', '='),
    t('rpartition', 'a=b=c', '='),
    t('partition', 'a', ''),
    t('find', 'abcabc', 'c', 1),
    t('find', 'abcabc', 'c', -1),
    t('find', 'abc', 'z', 1),
    t('find', 'abc', 3, 1),
    t('count', 'ababab', 'ab'),
    t('count', 'aaa', 2),
)
p(
    'chr',
    t('readchar', U, 1),
    t('readchar', U, 8),
    t('readchar', 'a', 1),
    t('readchar', 'a', -1),
    t('append', 'a\xe9', 'b'),
    t('append', 'a', b'b'),
    t('append', 'a', 3),
    t('equal_utf8', U, U),
    t('equal_utf8', 'a', 'b'),
    t('ascii', U),
    t('ascii', [U]),
    t('identifier', 'a1'),
    t('identifier', '1a'),
)
vals = [
    0.0,
    -0.0,
    1.0,
    -1.5,
    0.1,
    1e22,
    1e16,
    123456789.123,
    1e-5,
    3.14159e-10,
    2.5,
    5e-324,
    1.7976931348623157e308,
    math.inf,
    -math.inf,
    math.nan,
    100000.0,
    1234567.0,
    -0.0004,
]
random.seed(3)
vals += [random.uniform(-1, 1) * 10 ** random.randint(-30, 30) for _ in range(40)]
for c in 'eEfFgGr':
    out = []
    for v in vals:
        for prec in ((0,) if c == 'r' else (0, 1, 6, 17)):
            for fl in (0, 1, 2, 4, 8, 3, 15):
                out.append(t('double', v, c, prec, fl))
    p('dbl', c, len(out), hashlib.md5(repr(out).encode()).hexdigest(), out[3:12])
p('dblx', t('double', 1.0, 'r', 3, 0), t('double', 1.0, 'x', 3, 0))
p('pack', *(t('pack', v) for v in (1.5, -0.1, 0.0, math.inf, 3e38, 1e39, -1e300)))
p(
    'base',
    *(t('tobase', v, b) for v in (10, -255, 0, True) for b in (2, 8, 10, 16)),
    t('tobase', 5, 3),
    t('tobase', 1.5, 10),
)
p(
    'size',
    t('size_t', 5),
    t('size_t', 2**64 - 1),
    t('size_t', 2**64),
    t('size_t', -1),
    t('size_t', 1.5),
    t('size_t', True),
)
p(
    'bytes',
    t('bytes_format'),
    *(t('bytes_resize', n) for n in (6, 3, 0, 9, -1)),
    t('bytes_concat', b'ab', b'cd'),
    t('bytes_concat', b'ab', 'cd'),
)
l = [1, 2, 3, 4, 5]
p(
    'seq',
    t('getslice', l, 1, 3),
    t('getslice', 'abcdef', -3, -1),
    t('getslice', (1, 2), 0, 9),
    t('getslice', 3, 0, 1),
    t('setslice', l, 'xy'),
    t('setslice', (1,), 'xy'),
    l,
    t('delslice', l, 0, 2),
    l,
    t('delitem', l, 0),
    l,
    t('delitem', l, 9),
    t('delitem', 'ab', 0),
    t('delitem', 3, 0),
    t('delslice', (1,), 0, 1),
    t('seq_count', [1, 2, 1.0], 1),
    t('seq_count', 'aba', 'a'),
    t('seq_index', (3, 4), 4),
    t('seq_index', (3, 4), 5),
    t('seq_count', 3, 1),
)


class L(list):
    pass


l = [1]
s = {7}
m = L()
p(
    'list',
    t('list_extend', l, (2, 3)),
    l,
    t('list_extend', l, 5),
    t('list_extend', (1,), []),
    t('list_extend', l, {'a': 1}.items()),
    t('list_extend', m, 'ab'),
    m,
    t('list_clear', l),
    l,
    t('list_clear', 3),
    t('set_pop', s),
    s,
    t('set_pop', s),
)


class M:
    def __init__(self):
        self.a = 5

    def __getitem__(self, k):
        if k == 'k':
            return 1
        if k == 'v':
            raise ValueError('no')
        raise KeyError(k)

    def keys(self):
        return iter(['k'])

    def values(self):
        return (1,)


class R:
    @property
    def bad(self):
        raise ValueError('bad')


p(
    'map',
    *(
        t('mapping', x)
        for x in (
            {},
            [],
            '',
            b'',
            (),
            3,
            None,
            M(),
            range(3),
            {1},
            object(),
            memoryview(b'a'),
            bytearray(),
            types.MappingProxyType({}),
            list,
            1.5,
        )
    ),
    t('keys', {'a': 1}),
    t('values', {'a': 1}),
    t('keys', M()),
    t('values', M()),
    t('keys', 3),
    t('haskey', {'k': 1, 2: 3}, 2),
    t('haskey', [1], 0),
    t('optional_item', M(), 'k'),
    t('optional_item', M(), 'z'),
    t('optional_item', M(), 'v'),
    t('optional_attr', M(), 'a'),
    t('optional_attr', M(), 'zz'),
    t('optional_attr', R(), 'bad'),
)
o = M()
p('attr', t('delattr', o, 'a'), o.__dict__, t('delattr', o, 'a'))


class C:
    pass


def f(*a):
    return a


C.cm = w('classmethod', f)
C.sm = w('staticmethod', f)
p(
    'meth',
    C().cm(1) == (C, 1),
    C().sm(1),
    type(C.__dict__['cm']).__name__,
    type(C.__dict__['sm']).__name__,
)
mv = memoryview(bytearray(range(12))).cast('B', (3, 4))
z = memoryview(b'abcdef')[::2]
p(
    'mem',
    t('contiguous', b'abc', 0x100, 'C').tobytes(),
    t('contiguous', z, 0x100, 'C').tobytes(),
    t('contiguous', z, 0x200, 'C'),
    t('contiguous', mv, 0x100, 'C').shape,
    [mv.tobytes(o) for o in ('C', None, 'A', 'F')],
    t('contiguous', mv, 0x100, 'A').shape,
    t('contiguous', 3, 0x100, 'C'),
)
p(
    'mod',
    t('addmodule', 'sys') is sys,
    t('addmodule', '_wapi_new').__name__,
    '_wapi_new' in sys.modules,
    t('importlevel', 'os.path', None) is os,
    t('importlevel', 'os.path', ('join',)) is os.path,
    t('importlevel', 'nope_x', None),
    os.path.basename(t('filename', os)),
    t('filename', sys),
)
del sys.modules['_wapi_new']
try:
    raise ValueError('h')
except ValueError as e:
    p(
        'exc',
        w('handled') is e,
        t('set_handled', KeyError('k')),
        w('handled') is e,
        sys.exception() is e,
    )
p('exc', w('handled'), t('set_handled', KeyError('k')))
v = contextvars.ContextVar('v', default=0)
tok = v.set(1)
p('var', t('var_reset', v, tok), v.get(), t('var_reset', v, tok)[0])
p(
    'thr',
    t('tss'),
    t('ident') == threading.get_ident(),
    t('version').split('.')[:2] == [str(x) for x in sys.version_info[:2]],
    t('recursion') == sys.getrecursionlimit(),
    t('repr_enter', [], {}),
)
for (
    n
) in 'Warning PendingDeprecationWarning SyntaxWarning UnicodeWarning BytesWarning ResourceWarning EncodingWarning BlockingIOError ChildProcessError ConnectionError BrokenPipeError ConnectionAbortedError ConnectionRefusedError ConnectionResetError FileExistsError FileNotFoundError InterruptedError IsADirectoryError NotADirectoryError PermissionError ProcessLookupError TimeoutError SyntaxError IndentationError TabError SystemExit ReferenceError EnvironmentError'.split():
    p('raise', t('raise', n))


def raiser(e):
    def g():
        raise e

    return g


p(
    'match',
    t('matches', raiser(FileNotFoundError(2, 'x'))),
    t('matches', raiser(OSError(13, 'x'))),
    t('matches', raiser(UserWarning())),
    t('matches', raiser(BrokenPipeError())),
    t('matches', lambda: open('/nope/x')),
)
H = d.ClsHolder


class K(H):
    __module__ = 'here'


p(
    'cls',
    H.make(1),
    H().make(2),
    K.make(3),
    K().make(4),
    type(H.__dict__['make']).__name__,
    t and H.make.__name__,
)
try:
    H.__dict__['make'](3)
except TypeError as e:
    p('cls', str(e))
p(
    'cls',
    H.__dict__['make'](K, 5),
    repr(H.__dict__['make']),
    H.echo(1),
    H().echo(2),
    K.echo(3),
    K().echo(4),
    type(H.__dict__['echo']).__name__,
)
p(
    'mod',
    t('module_state'),
    t('module_state'),
    t('tuple_hash', [1, 2, 3]) == (hash((1, 2, 3)), hash(())),
    t('tuple_hash', ['a', None])[0] == hash(('a', None)),
    {t('tuple_hash', [1])[0]} == {hash((1,))},
)


def sub(c, k):
    try:
        return c[k]
    except TypeError as e:
        return str(e)


p(
    'type',
    sub(H, int),
    sub(K, int),
    H[int].__origin__ is H,
    H[int, str].__args__,
    sub(d.Box, int),
    sub(d.Plain, int),
    [c.__flags__ >> 8 & 1 for c in (d.Box, d.BoxChild, H, K, int, type)],
    format(d.Box),
    f'{d.Box}',
    f'{H!s:>30}',
    t and format(H),
)


class K2(H):
    def __class_getitem__(cls, i):
        return cls


p('type', K2[int] is K2, K[int].__origin__ is K)
for o in (H(), d.Box):
    try:
        format(o, 'x')
    except TypeError as e:
        p('type', str(e))
try:
    format(H, 'x')
except TypeError as e:
    p('type', str(e))
try:
    try:
        raise KeyError('k')
    except KeyError as k:
        raise ValueError('v') from k
except ValueError as e:
    p('exc', t('exception_links', e))
try:
    try:
        raise KeyError('k')
    except KeyError:
        raise ValueError('v')
except ValueError as e:
    p('exc', t('exception_links', e), t('exception_links', ValueError('w')))
E1 = t('new_exception', 'spam.Err', ValueError)
E2 = t('new_exception', 'spam.sub.Two', (E1, KeyError), {'__module__': 'eggs', 'x': 4})
p(
    'newexc',
    E1,
    E1.__mro__,
    E1.__doc__,
    E1.__module__,
    E1.__qualname__,
    E2,
    E2.__mro__,
    E2.x,
    issubclass(E2, ValueError),
    isinstance(E1, type),
)
p('newexc', t('new_exception', 'bare', ValueError))
for T, B in ((E1, ValueError), (E2, E1), (E2, KeyError), (E1, KeyError)):
    try:
        d.wapi('raise_type', T, B)
    except Exception as e:
        p('newexc', type(e), e.args, type(e) is T)


class HasD:
    __module__ = 'here'
    x = d.Descr()

    def __repr__(self):
        return 'hd'


hd = HasD()
p('descr', hd.x, HasD.x, HasD.named, type(HasD.__dict__['x']), getattr(hd, 'x'))
hd.x = 'v'
p('descr', hd.__dict__)
hd.__dict__['x'] = 1
p('descr', hd.x)
del hd.x
p('descr', hd.__dict__)


class HasD2(HasD):
    __module__ = 'here'
    y = d.Descr()


p('descr', HasD2().x, HasD2().y, HasD2.named, HasD.named)
HasD.z = d.Descr()
p('descr', hd.z, HasD.named)
try:

    class Refused:
        refused = d.Descr()

except TypeError as e:
    p('descr', str(e), e.__notes__)


EXPECTED = r"""
dec 'h\xe9llo \u20ac \U0001f600 x'
dec '\xffa'
dec '\xe9'
dec ('UnicodeDecodeError', "'utf-8' codec can't decode byte 0xff in position 1: invalid start byte")
dec 'a\ufffd'
dec ('LookupError', 'unknown encoding: nope')
dec ''
dec 'abc'
dec ('UnicodeDecodeError', "'ascii' codec can't decode byte 0xe9 in position 1: ordinal not in range(128)")
dec 'a'
d16 ('h\xe9llo \u20ac \U0001f600 x', -1)
d16 ('\ufeffh\xe9llo \u20ac \U0001f600 x', -1)
d16 ('h\xe9llo \u20ac \U0001f600 x', 0)
d16 ('h\xe9llo \u20ac \U0001f600 x', -1)
d16 ('\u6800\ue900\u6c00\u6c00\u6f00\u2000\uac20\u2000\u3dd8\xde\u2000\u7800', 0)
d16 ('\u6800\ue900\u6c00\u6c00\u6f00\u2000\uac20\u2000\u3dd8\xde\u2000\u7800', -1)
d32 ('h\xe9llo \u20ac \U0001f600 x', -1)
d32 ('\ufeffh\xe9llo \u20ac \U0001f600 x', -1)
d32 ('h\xe9llo \u20ac \U0001f600 x', 0)
d32 ('h\xe9llo \u20ac \U0001f600 x', -1)
d32 ('\ufffd\ufffd\ufffd\ufffd\ufffd\ufffd\ufffd\ufffd\ufffd\ufffd\ufffd', 0)
d32 ('\ufffd\ufffd\ufffd\ufffd\ufffd\ufffd\ufffd\ufffd\ufffd\ufffd\ufffd', -1)
d16x ('a', 1)
d16x ('UnicodeDecodeError', "'utf-16-le' codec can't decode byte 0x62 in position 2: truncated data")
d16x ('a', 1)
d16x ('', 0)
enc (b'\xff\xfeh\x00\xe9\x00l\x00l\x00o\x00 \x00\xac  \x00=\xd8\x00\xde \x00x\x00', b'\xff\xfe\x00\x00h\x00\x00\x00\xe9\x00\x00\x00l\x00\x00\x00l\x00\x00\x00o\x00\x00\x00 \x00\x00\x00\xac \x00\x00 \x00\x00\x00\x00\xf6\x01\x00 \x00\x00\x00x\x00\x00\x00', b'h\\xe9llo \\u20ac \\U0001f600 x', b'h\xe9llo \\u20ac \\U0001f600 x', 'utf-8')
enc (b'\xff\xfe', b'\xff\xfe\x00\x00', b'', b'', 'utf-8')
fs (b'h\xc3\xa9llo \xe2\x82\xac \xf0\x9f\x98\x80 x', 'h\xe9llo \u20ac \U0001f600 x')
fs (b'a\xff', 'a\udcff')
fs (b'h\xc3\xa9llo \xe2\x82\xac \xf0\x9f\x98\x80 x', 'h\xe9llo \u20ac \U0001f600 x')
path 'a'
path 'p\xe9'
path ('TypeError', 'expected str, bytes or os.PathLike object, not int')
path b'a\xc3\xa9'
path b'a\xff'
path b'p\xc3\xa9'
path ('ValueError', 'embedded null byte')
path ('TypeError', 'expected str, bytes or os.PathLike object, not int')
path 'a\udcff'
path 'a\xe9'
path 'p\xe9'
path ('ValueError', 'embedded null character')
path ('TypeError', 'expected str, bytes or os.PathLike object, not NoneType')
wide (11, 'h\xe9llo \u20ac \U0001f600 x', 'h\xe9llo \u20ac \U0001f600 x', 2, 7)
wide (2, 'ab', 'ab', 2, 7)
wide (1, 'a', 'a', 1, 7)
wide (3, 'a\x00b', 'a', 2, 7)
wide (0, '', '', 0, 7)
wide ('ValueError', 'embedded null character')
wide 'h\xe9llo \u20ac \U0001f600 x'
split ['a', 'b', 'c']
split ['a', 'b,c']
split ('ValueError', 'empty separator')
split ('TypeError', 'must be str, not int')
split ['a,b', 'c']
split [' a', 'b']
split ['a', 'b', 'c']
split ['a\n', 'b\r\n', 'c']
split ('a', '=', 'b=c')
split ('a=b', '=', 'c')
split ('ValueError', 'empty separator')
split 2
split 5
split -1
split ('TypeError', 'must be str, not int')
split 3
split ('TypeError', 'must be str, not int')
chr 233
chr 128512
chr ('IndexError', 'string index out of range')
chr ('IndexError', 'string index out of range')
chr 'a\xe9b'
chr ('SystemError', 'bad argument to internal function')
chr ('SystemError', 'bad argument to internal function')
chr True
chr False
chr "'h\\xe9llo \\u20ac \\U0001f600 x'"
chr "['h\\xe9llo \\u20ac \\U0001f600 x']"
chr True
chr False
dbl 'e'
dbl 1652
dbl 'd7ce42e707300349b7e3e4ea385aa059'
dbl [('0.e+00', 0), ('0e+00', 0), ('+0e+00', 0), ('+0.e+00', 0), ('0.0e+00', 0), ('+0.0e+00', 0), ('0.0e+00', 0), ('0.0e+00', 0), ('0.0e+00', 0)]
dbl 'E'
dbl 1652
dbl '0a521d44c9abdf19c101c69d452b78ee'
dbl [('0.E+00', 0), ('0E+00', 0), ('+0E+00', 0), ('+0.E+00', 0), ('0.0E+00', 0), ('+0.0E+00', 0), ('0.0E+00', 0), ('0.0E+00', 0), ('0.0E+00', 0)]
dbl 'f'
dbl 1652
dbl '06c7791cb4c8db09297afba4e6b1db4a'
dbl [('0.', 0), ('0', 0), ('+0.0', 0), ('+0.0', 0), ('0.0', 0), ('+0.0', 0), ('0.0', 0), ('0.0', 0), ('0.0', 0)]
dbl 'F'
dbl 1652
dbl '2f55488f29ef008c8731f364de5fa3c3'
dbl [('0.', 0), ('0', 0), ('+0.0', 0), ('+0.0', 0), ('0.0', 0), ('+0.0', 0), ('0.0', 0), ('0.0', 0), ('0.0', 0)]
dbl 'g'
dbl 1652
dbl '29d88a46ed09809b653fee0a1434b198'
dbl [('0.', 0), ('0', 0), ('+0e+00', 0), ('+0.e+00', 0), ('0', 0), ('+0', 0), ('0e+00', 0), ('0.', 0), ('0', 0)]
dbl 'G'
dbl 1652
dbl 'd87d1346715db5ace2344bc6f7ea3d64'
dbl [('0.', 0), ('0', 0), ('+0E+00', 0), ('+0.E+00', 0), ('0', 0), ('+0', 0), ('0E+00', 0), ('0.', 0), ('0', 0)]
dbl 'r'
dbl 413
dbl 'd8bb5dfca55fc0445bc3ba5d56a9757e'
dbl [('0.', 0), ('0', 0), ('+0.0', 0), ('+0.0', 0), ('-0', 0), ('-0', 0), ('-0.0', 0), ('-0.', 0), ('0', 0)]
dblx ('SystemError', 'bad argument to internal function')
dblx ('SystemError', 'bad argument to internal function')
pack (b'?\xc0\x00\x00\x00\x00\xc0??\xf8\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xf8?', 1.5, 1.5, 1.5, 1.5)
pack (b'\xbd\xcc\xcc\xcd\xcd\xcc\xcc\xbd\xbf\xb9\x99\x99\x99\x99\x99\x9a\x9a\x99\x99\x99\x99\x99\xb9\xbf', -0.10000000149011612, -0.10000000149011612, -0.1, -0.1)
pack (b'\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00', 0.0, 0.0, 0.0, 0.0)
pack (b'\x7f\x80\x00\x00\x00\x00\x80\x7f\x7f\xf0\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\xf0\x7f', inf, inf, inf, inf)
pack (b'\x7fa\xb1\xe6\xe6\xb1a\x7fG\xec6<\xbf!\xf2\x8a\x8a\xf2!\xbf<6\xecG', 3.0000000054977558e+38, 3.0000000054977558e+38, 3e+38, 3e+38)
pack ('OverflowError', 'float too large to pack with f format')
pack ('OverflowError', 'float too large to pack with f format')
base '0b1010'
base '0o12'
base '10'
base '0xa'
base '-0b11111111'
base '-0o377'
base '-255'
base '-0xff'
base '0b0'
base '0o0'
base '0'
base '0x0'
base '0b1'
base '0o1'
base '1'
base '0x1'
base ('SystemError', 'PyNumber_ToBase: base must be 2, 8, 10 or 16')
base ('TypeError', "'float' object cannot be interpreted as an integer")
size 5
size 18446744073709551615
size ('OverflowError', 'Python int too large to convert to C size_t')
size ('OverflowError', "can't convert negative value to size_t")
size ('TypeError', 'an integer is required')
size 1
bytes b'ab=7 xy|ff q -3%'
bytes b'abcdef'
bytes b'abc'
bytes b''
bytes b'abcdef...'
bytes ('SystemError', 'bad argument to internal function')
bytes b'abcd'
bytes ('TypeError', "can't concat str to bytes")
seq [2, 3]
seq 'de'
seq (1, 2)
seq ('TypeError', "'int' object is unsliceable")
seq None
seq ('TypeError', "'tuple' object doesn't support slice assignment")
seq [4, 5]
seq None
seq [4, 5]
seq None
seq [4, 5]
seq ('IndexError', 'list assignment index out of range')
seq ('TypeError', "'str' object doesn't support item deletion")
seq ('TypeError', "'int' object doesn't support item deletion")
seq ('TypeError', "'tuple' object doesn't support slice deletion")
seq 2
seq 2
seq 1
seq ('ValueError', 'sequence.index(x): x not in sequence')
seq ('TypeError', "argument of type 'int' is not iterable")
list None
list []
list ('TypeError', "'int' object is not iterable")
list ('SystemError', 'bad argument to internal function')
list None
list None
list ['a', 'b']
list None
list []
list ('SystemError', 'bad argument to internal function')
list 7
list set()
list ('KeyError', "'pop from an empty set'")
map True
map True
map True
map True
map True
map False
map False
map True
map True
map False
map False
map True
map True
map True
map False
map False
map ['a']
map [1]
map ['k']
map [1]
map ('AttributeError', "'int' object has no attribute 'keys'")
map (1, 1)
map (1, 0)
map 1
map 'absent'
map ('ValueError', 'no')
map 5
map 'absent'
map ('ValueError', 'bad')
attr None
attr {}
attr ('AttributeError', "'M' object has no attribute 'a'")
meth True
meth (1,)
meth 'classmethod'
meth 'staticmethod'
mem b'abc'
mem b'ace'
mem ('BufferError', 'underlying buffer is not writable')
mem (3, 4)
mem [b'\x00\x01\x02\x03\x04\x05\x06\x07\x08\t\n\x0b', b'\x00\x01\x02\x03\x04\x05\x06\x07\x08\t\n\x0b', b'\x00\x01\x02\x03\x04\x05\x06\x07\x08\t\n\x0b', b'\x00\x04\x08\x01\x05\t\x02\x06\n\x03\x07\x0b']
mem (3, 4)
mem ('TypeError', "memoryview: a bytes-like object is required, not 'int'")
mod True
mod '_wapi_new'
mod True
mod True
mod True
mod ('ModuleNotFoundError', "No module named 'nope_x'")
mod 'os.py'
mod ('SystemError', 'module filename missing')
exc True
exc True
exc True
exc True
exc None
exc True
var None
var 0
var 'RuntimeError'
thr (0, 0, 1, 1, 0)
thr True
thr True
thr True
thr (0, 1, 0, 0)
raise ('Warning', 'why')
raise ('PendingDeprecationWarning', 'why')
raise ('SyntaxWarning', 'why')
raise ('UnicodeWarning', 'why')
raise ('BytesWarning', 'why')
raise ('ResourceWarning', 'why')
raise ('EncodingWarning', 'why')
raise ('BlockingIOError', 'why')
raise ('ChildProcessError', 'why')
raise ('ConnectionError', 'why')
raise ('BrokenPipeError', 'why')
raise ('ConnectionAbortedError', 'why')
raise ('ConnectionRefusedError', 'why')
raise ('ConnectionResetError', 'why')
raise ('FileExistsError', 'why')
raise ('FileNotFoundError', 'why')
raise ('InterruptedError', 'why')
raise ('IsADirectoryError', 'why')
raise ('NotADirectoryError', 'why')
raise ('PermissionError', 'why')
raise ('ProcessLookupError', 'why')
raise ('TimeoutError', 'why')
raise ('SyntaxError', 'why')
raise ('IndentationError', 'why')
raise ('TabError', 'why')
raise ('SystemExit', 'why')
raise ('ReferenceError', 'why')
raise ('OSError', 'why')
match (1, 1, 0, 0)
match (1, 0, 0, 0)
match (0, 0, 1, 0)
match (1, 0, 0, 1)
match (1, 1, 0, 0)
cls (<class '_grail_demo.ClsHolder'>, 1)
cls (<class '_grail_demo.ClsHolder'>, 2)
cls (<class 'here.K'>, 3)
cls (<class 'here.K'>, 4)
cls 'classmethod_descriptor'
cls 'make'
cls "descriptor 'make' for type '_grail_demo.ClsHolder' needs a type, not a 'int' as arg 2"
cls (<class 'here.K'>, 5)
cls "<method 'make' of '_grail_demo.ClsHolder' objects>"
cls 1
cls 2
cls 3
cls 4
cls 'staticmethod'
mod (1, 1)
mod (1, 0)
mod True
mod True
mod True
type _grail_demo.ClsHolder[int]
type here.K[int]
type True
type (<class 'int'>, <class 'str'>)
type "type '_grail_demo.Box' is not subscriptable"
type "type '_grail_demo.Plain' is not subscriptable"
type [1, 1, 0, 0, 1, 1]
type "<class '_grail_demo.Box'>"
type "<class '_grail_demo.Box'>"
type "<class '_grail_demo.ClsHolder'>"
type "<class '_grail_demo.ClsHolder'>"
type True
type True
type 'unsupported format string passed to _grail_demo.ClsHolder.__format__'
type 'unsupported format string passed to type.__format__'
type 'unsupported format string passed to type.__format__'
exc (KeyError('k'), KeyError('k'))
exc (False, KeyError('k'))
exc (False, False)
newexc <class 'spam.Err'>
newexc (<class 'spam.Err'>, <class 'ValueError'>, <class 'Exception'>, <class 'BaseException'>, <class 'object'>)
newexc 'its doc'
newexc 'spam'
newexc 'Err'
newexc <class 'eggs.Two'>
newexc (<class 'eggs.Two'>, <class 'spam.Err'>, <class 'ValueError'>, <class 'KeyError'>, <class 'LookupError'>, <class 'Exception'>, <class 'BaseException'>, <class 'object'>)
newexc 4
newexc True
newexc True
newexc ('SystemError', 'PyErr_NewException: name must be module.class')
newexc <class 'spam.Err'>
newexc ('from C',)
newexc True
newexc <class 'eggs.Two'>
newexc ('from C',)
newexc True
newexc <class 'eggs.Two'>
newexc ('from C',)
newexc True
newexc <class 'SystemError'>
newexc ('no match',)
newexc False
descr ('get', hd, <class 'here.HasD'>)
descr ('get', None, <class 'here.HasD'>)
descr 'x'
descr <class '_grail_demo.Descr'>
descr ('get', hd, <class 'here.HasD'>)
descr {'v': None}
descr ('get', hd, <class 'here.HasD'>)
descr {'v': None, 'x': 1, None: None}
descr ('get', hd, <class 'here.HasD2'>)
descr ('get', hd, <class 'here.HasD2'>)
descr 'y'
descr 'x'
descr ('get', hd, <class 'here.HasD'>)
descr 'x'
descr 'no name refused'
descr ["Error calling __set_name__ on '_grail_demo.Descr' instance 'refused' in 'Refused'"]
""".strip('\n').split('\n')


def mismatches():
    bad = [(got, want) for got, want in zip(r, EXPECTED) if got != want]
    if len(r) != len(EXPECTED):
        bad.append((len(r), len(EXPECTED)))
    return bad

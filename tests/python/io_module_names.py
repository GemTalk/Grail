"""io's buffered and text classes are _io's, and _pyio's are _pyio's.

CPython's io re-exports the C classes of _io, so `io.BufferedReader.__module__`
is `'_io'`, and _pyio defines classes of its own under its own name.  A buffer
io makes therefore prints `<_io.BufferedReader>` and one _pyio makes
`<_pyio.BufferedReader>`.  Grail has no C classes: io's buffered classes, its
IncrementalNewlineDecoder and the TextIOWrapper it wraps a buffer in are
_pyio's code.  They were the very same classes as _pyio's, so everything io
built printed `_pyio`: `sock.makefile('rb')` read `<_pyio.BufferedReader
name=-1>` (#3247; test_socket test_name_closed_socketio).

_pyio now defines those six under _io's name, for io, and rebinds its own
names to subclasses that carry `'_pyio'`.  The rows check both reprs, both
modules, that the two are distinct classes, and that each still works:
BufferedRandom's methods call `BufferedReader.read(self, ...)` by name, so they
run on io's class and on _pyio's subclass alike.

Every expectation was measured against CPython 3.14.
"""

import io
import os
import socket
import tempfile

import _io
import _pyio

RESULTS = {}

SIX = ('BufferedReader', 'BufferedWriter', 'BufferedRandom', 'BufferedRWPair',
       'IncrementalNewlineDecoder', 'TextIOWrapper')


def check(name, got, want):
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:120])


# --------------------------------------------------------------- the modules

check("io's six classes are _io's",
      [getattr(io, n).__module__ for n in SIX], ['_io'] * 6)

check("_pyio's six classes are _pyio's",
      [getattr(_pyio, n).__module__ for n in SIX], ['_pyio'] * 6)

check("io's and _pyio's are different classes",
      [getattr(io, n) is getattr(_pyio, n) for n in SIX], [False] * 6)

check("_io's are io's",
      [getattr(_io, n) is getattr(io, n) for n in SIX], [True] * 6)

check('the names are the same',
      [(getattr(io, n).__qualname__, getattr(_pyio, n).__qualname__)
       for n in SIX], [(n, n) for n in SIX])


# ------------------------------------------------------------------ the reprs

check('io.BufferedReader over a BytesIO prints _io',
      repr(io.BufferedReader(io.BytesIO(b'abc'))), '<_io.BufferedReader>')

check('_pyio.BufferedReader over a BytesIO prints _pyio',
      repr(_pyio.BufferedReader(io.BytesIO(b'abc'))), '<_pyio.BufferedReader>')

check('io.BufferedWriter prints _io',
      repr(io.BufferedWriter(io.BytesIO())), '<_io.BufferedWriter>')

check('io.BufferedRandom prints _io',
      repr(io.BufferedRandom(io.BytesIO())), '<_io.BufferedRandom>')

check('io.TextIOWrapper over a BytesIO prints _io',
      repr(io.TextIOWrapper(io.BytesIO(b''), encoding='utf-8')),
      "<_io.TextIOWrapper encoding='utf-8'>")

check('_pyio.TextIOWrapper over a BytesIO prints _pyio',
      repr(_pyio.TextIOWrapper(io.BytesIO(b''), encoding='utf-8')),
      "<_pyio.TextIOWrapper encoding='utf-8'>")


def _closed_makefile_repr():
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as sock:
        fp = sock.makefile('rb')
        fp.close()
        return repr(fp)


check("a closed socket's makefile('rb') prints _io (test_name_closed_socketio)",
      _closed_makefile_repr(), '<_io.BufferedReader name=-1>')


def _open_reprs():
    with open(__file__, 'rb') as f:
        binary = repr(f).split(' ')[0]
    with open(__file__, encoding='utf-8') as f:
        text = (repr(f).split(' ')[0], repr(f.buffer).split(' ')[0])
    return binary, text


check("open()'s files print _io",
      _open_reprs(), ('<_io.BufferedReader',
                      ('<_io.TextIOWrapper', '<_io.BufferedReader')))


# ------------------------------------------------------------ the hierarchies

check("_pyio's BufferedRandom is one of _pyio's readers and writers",
      (issubclass(_pyio.BufferedRandom, _pyio.BufferedReader),
       issubclass(_pyio.BufferedRandom, _pyio.BufferedWriter)), (True, True))

check("_pyio's StringIO is one of _pyio's TextIOWrappers",
      isinstance(_pyio.StringIO(), _pyio.TextIOWrapper), True)

def _open_kinds():
    with open(__file__, 'rb') as f:
        reader = (isinstance(f, io.BufferedReader),
                  isinstance(f, io.BufferedIOBase))
    with tempfile.NamedTemporaryFile() as t:
        rand = (isinstance(t.file, io.BufferedRandom),
                repr(t.file).split(' ')[0])
    with open(__file__, 'rb', opener=lambda path, flags: os.open(path, flags)) as f:
        from_opener = isinstance(f, io.BufferedReader)
    fd = os.open(__file__, os.O_RDONLY)
    with open(fd, 'rb') as f:
        from_fd = isinstance(f, io.BufferedReader)
    return reader, rand, from_opener, from_fd


check("open()'s binary files are io's classes, from a path, a "
      "NamedTemporaryFile, an opener or a descriptor", _open_kinds(),
      ((True, True), (True, '<_io.BufferedRandom'), True, True))


def _name(f):
    return repr(f).split(' ')[0]


def _opened(name, how):
    # The classes a file is made of, in each mode, and that it works.
    path = os.path.join(name, 'f')
    out = []
    for mode in ('w+b', 'wb', 'rb', 'w+', 'w', 'r'):
        if how == 'opener':
            f = open(path, mode, opener=lambda p, flags: os.open(p, flags, 0o600))
        else:
            flags = {'w': os.O_RDWR | os.O_CREAT | os.O_TRUNC, 'r': os.O_RDONLY}
            f = open(os.open(path, flags[mode[0]], 0o600), mode)
        with f:
            data = 'ab\n' if 'b' not in mode else b'ab\n'
            if 'w' in mode:
                f.write(data)
            if '+' in mode or 'r' in mode:
                f.seek(0)
                same = f.read() == data
            else:
                same = True
            out.append((mode, _name(f), _name(getattr(f, 'buffer', None)),
                        type(f).__module__, same))
    os.unlink(path)
    return out


_MODES = [('w+b', '<_io.BufferedRandom', 'None', '_io', True),
          ('wb', '<_io.BufferedWriter', 'None', '_io', True),
          ('rb', '<_io.BufferedReader', 'None', '_io', True),
          ('w+', '<_io.TextIOWrapper', '<_io.BufferedRandom', '_io', True),
          ('w', '<_io.TextIOWrapper', '<_io.BufferedWriter', '_io', True),
          ('r', '<_io.TextIOWrapper', '<_io.BufferedReader', '_io', True)]

with tempfile.TemporaryDirectory() as _dir:
    check("a file open() makes through an opener is one of _io's",
          _opened(_dir, 'opener'), _MODES)
    check("a file open() makes from a descriptor is one of _io's",
          _opened(_dir, 'descriptor'), _MODES)

    def _pyio_open():
        with _pyio.open(os.path.join(_dir, 'g'), 'w+b') as f:
            return _name(f), type(f) is _pyio.BufferedRandom
    check("_pyio.open()'s stay _pyio's", _pyio_open(),
          ('<_pyio.BufferedRandom', True))


class _Text(io.TextIOWrapper):
    pass


check('a subclass of io.TextIOWrapper is rooted at _io.TextIOWrapper',
      (_Text.__mro__[1].__module__, _Text.__mro__[1].__qualname__,
       _Text(io.BytesIO(b'hi'), encoding='utf-8').read()),
      ('_io', 'TextIOWrapper', 'hi'))


# ------------------------------------------------------------- they still work

def _random_round_trip(cls):
    f = cls(io.BytesIO(b'abcdef'))
    out = [f.read(2), f.seek(0), f.write(b'X'), f.seek(0), f.read(),
           f.peek(1)[:0], f.tell()]
    f.seek(1)
    out.append(f.read1(2))
    return out


check("io's BufferedRandom reads, writes, seeks and peeks",
      _random_round_trip(io.BufferedRandom),
      [b'ab', 0, 1, 0, b'Xbcdef', b'', 6, b'bc'])

check("_pyio's BufferedRandom reads, writes, seeks and peeks",
      _random_round_trip(_pyio.BufferedRandom),
      [b'ab', 0, 1, 0, b'Xbcdef', b'', 6, b'bc'])


def _pair(cls):
    w = io.BytesIO()
    p = cls(io.BytesIO(b'xy'), w)
    out = (p.read(1), p.peek(1)[:1], p.write(b'z'))
    p.flush()
    return out + (w.getvalue(),)


check('both BufferedRWPairs read, peek and write',
      (_pair(io.BufferedRWPair), _pair(_pyio.BufferedRWPair)),
      ((b'x', b'y', 1, b'z'),) * 2)


def _decode(cls):
    d = cls(None, translate=True)
    return d.decode('a\r\nb\rc\n', final=True), d.newlines


check('both IncrementalNewlineDecoders translate newlines',
      (_decode(io.IncrementalNewlineDecoder),
       _decode(_pyio.IncrementalNewlineDecoder)),
      (('a\nb\nc\n', ('\r', '\n', '\r\n')),) * 2)


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    for _name in sorted(RESULTS):
        _v = RESULTS[_name]
        print('%-4s %s' % ('OK' if _v is True else 'FAIL', _name),
              '' if _v is True else _v)

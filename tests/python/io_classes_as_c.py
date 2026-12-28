"""io's buffered and text classes do what CPython's C classes do.

Grail has no C io: io.BufferedReader, BufferedWriter, BufferedRandom and
TextIOWrapper are the classes the vendored _pyio defines, and _pyio's own
names are thin subclasses of them.  test_io's C test classes check behaviour
only C's have, which io's now have and _pyio's still do not:

* a failed __init__ leaves the object unusable, every operation ValueError;
* TextIOWrapper() and reconfigure() check encoding and errors as C's
  argument parsing does, and reconfigure() looks the codec up;
* _CHUNK_SIZE starts at 8192, takes only a positive int, and cannot be
  deleted;
* text writes are held until they come to _CHUNK_SIZE bytes, then written
  as one (bpo-43260), in order even when buffer.write() writes again
  (gh-119506);
* but a text file open() makes is on disk once it is dropped, unclosed, as
  CPython's refcount makes it, for an encoding, errors or newline that
  Grail's own text file does not handle;
* close() is quiet when asking closed detaches the wrapper (gh-142594);
* BufferedReader fills its buffer through raw.readinto() and refuses a
  count it cannot use;
* io.IOBase, RawIOBase, BufferedIOBase and TextIOBase, which are _pyio's,
  report the module io, as CPython's do, where they reported _pyio; _pyio's
  own classes still report _pyio.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import io
import os
import shutil
import sys
import tempfile

EXPECTED = {
    "io's four ABCs report the module io, _pyio's classes _pyio": (['io', 'io', 'io', 'io'], ['_pyio', '_pyio', '_pyio', '_pyio', '_pyio']),
    'TextIOWrapper() checks encoding and errors': [['TypeError', "TextIOWrapper() argument 'encoding' must be str or None, not int"], ['TypeError', "TextIOWrapper() argument 'errors' must be str or None, not int"], ['UnicodeEncodeError', "'utf-8' codec can't encode character '\\udcfe' in position 0: surrogates not allowed"], ['ValueError', 'embedded null character'], ['UnicodeEncodeError', "'utf-8' codec can't encode character '\\udcfe' in position 0: surrogates not allowed"], ['ValueError', 'embedded null character']],
    '_CHUNK_SIZE starts at 8192, takes only a positive int and stays': [8192, 'ok', 'ValueError', 'TypeError', 'ValueError', 'ValueError', 'ValueError', ['AttributeError', "attribute '_CHUNK_SIZE' of '_io.TextIOWrapper' objects cannot be deleted"], 1024],
    'a dropped file open() made is on disk': [b'\xff\xfea\x00\n\x00b\x00', b'a\nb', b'a\rb'],
    'a failed TextIOWrapper.__init__ leaves it unusable': ['ValueError', ['ValueError', 'I/O operation on uninitialized object'], 'ValueError'],
    'a failed buffered __init__ leaves it unusable': ['ValueError', ['ValueError', 'I/O operation on uninitialized object'], 'ValueError', ['ValueError', 'I/O operation on uninitialized object']],
    'a raw readinto() count is checked': [['OSError', None], ['OSError', 'TypeError'], 'OSError', b'hello\n'],
    'a write from inside buffer.write keeps the order': [b'abcdef', b'middle', b'gggggg'],
    'an __init__ after a failed one works again': [b'abc', 'text\n'],
    'close() is quiet when closed detaches': [['ok', None], 1],
    'reconfigure() checks its arguments': ['TypeError', 'UnicodeEncodeError', 'LookupError', 'TypeError', 'UnicodeEncodeError', 'ZeroDivisionError', 'OverflowError', 'ZeroDivisionError', 'ZeroDivisionError'],
    'short text writes are held until _CHUNK_SIZE': [[], 'RuntimeError', [b'abcdef'], [6, 3, 8192]],
    'when held text reaches the buffer': [b'', b'ab', b'ab', b'a\n', 6, 'hello\n'],
}


def _outcome(f):
    try:
        r = f()
        return ['ok', r]
    except Exception as e:
        return [type(e).__name__, str(e)]


class _Raw(io.RawIOBase):
    def __init__(self, data=b''):
        self.stack = []
        self._data = data

    def readable(self):
        return True

    def writable(self):
        return True

    def readinto(self, b):
        n = min(len(b), len(self._data))
        b[:n] = self._data[:n]
        self._data = self._data[n:]
        return n

    def write(self, b):
        self.stack.append(bytes(b))
        return len(b)


def check_abcs_belong_to_io():
    # _pyio's own classes keep reporting _pyio: on Grail io's ABCs ARE
    # _pyio's, so renaming their module must not reach the subclasses.
    import _pyio
    return ([c.__module__ for c in
             (io.IOBase, io.RawIOBase, io.BufferedIOBase, io.TextIOBase)],
            [c.__module__ for c in
             (_pyio.FileIO, _pyio.BytesIO, _pyio.StringIO,
              _pyio.BufferedReader, _pyio.TextIOWrapper)])


def check_chunk_size():
    t = io.TextIOWrapper(io.BytesIO(), encoding='utf-8')
    out = [t._CHUNK_SIZE]
    def setter(v):
        return lambda: setattr(t, '_CHUNK_SIZE', v)
    for v in (1024, 0, 'x', sys.maxsize + 1, -sys.maxsize - 2, -2**1000):
        out.append(_outcome(setter(v))[0])
    out.append(_outcome(lambda: delattr(t, '_CHUNK_SIZE')))
    out.append(t._CHUNK_SIZE)
    return out


def check_textiowrapper_argument_checks():
    b = io.BytesIO()
    cases = (dict(encoding=42), dict(encoding='utf-8', errors=42),
             dict(encoding='utf-8', errors='\udcfe'),
             dict(encoding='utf-8', errors='replace\0'),
             dict(encoding='\udcfe'), dict(encoding='utf-8\0'))
    return [_outcome(lambda: io.TextIOWrapper(b, **kw) and None)
            for kw in cases]


def check_failed_text_init_leaves_it_unusable():
    b = io.BufferedReader(io.BytesIO(b'\xc3\xa9\n\n'), 1000)
    t = io.TextIOWrapper(b, encoding='utf-8')
    first = _outcome(lambda: t.__init__(b, encoding='utf-8', newline='xyzzy'))[0]
    return [first, _outcome(t.read), _outcome(lambda: t.write('x'))[0]]


def check_failed_buffered_init_leaves_it_unusable():
    raw = _Raw(b'abc')
    r = io.BufferedReader(raw)
    w = io.BufferedWriter(_Raw())
    return [_outcome(lambda: r.__init__(raw, buffer_size=0))[0],
            _outcome(r.read),
            _outcome(lambda: w.__init__(_Raw(), buffer_size=-16))[0],
            _outcome(lambda: w.write(b'def'))]


def check_a_reinit_after_a_failure_works_again():
    raw = _Raw(b'abc')
    r = io.BufferedReader(raw)
    _outcome(lambda: r.__init__(raw, buffer_size=0))
    r.__init__(raw)
    b = io.BytesIO(b'text\n')
    t = io.TextIOWrapper(b, encoding='utf-8')
    _outcome(lambda: t.__init__(b, encoding='utf-8', newline='xyzzy'))
    t.__init__(b, encoding='utf-8')
    return [r.read(), t.read()]


def check_short_writes_are_held_until_chunk_size():
    out = []
    class Limited(_Raw):
        def write(self, data):
            if len(data) > chunk:
                raise RuntimeError('too big')
            return super().write(data)
    raw = Limited()
    t = io.TextIOWrapper(raw, encoding='ascii')
    chunk = t._CHUNK_SIZE
    t.write('abc')
    t.write('def')
    out.append(list(raw.stack))
    out.append(_outcome(lambda: t.write('x' * (chunk + 1)))[0])
    out.append(list(raw.stack))
    t.write('ghi')
    t.write('x' * chunk)
    out.append([len(s) for s in raw.stack])
    return out


def check_a_reentrant_write_keeps_the_order():
    class Reentrant(_Raw):
        written = False
        def write(self, data):
            if not self.written:
                self.written = True
                t.write('middle')
            return super().write(data)
    raw = Reentrant()
    t = io.TextIOWrapper(raw, encoding='ascii')
    t.write('abc')
    t.write('def')
    t.write('g' * 8192)
    t.flush()
    return [s[:6] for s in raw.stack]


def check_when_held_text_reaches_the_buffer():
    out = []
    b = io.BytesIO()
    t = io.TextIOWrapper(b, encoding='utf-8')
    t.write('ab')
    out.append(b.getvalue())
    t.flush()
    out.append(b.getvalue())
    b = io.BytesIO()
    t = io.TextIOWrapper(b, encoding='utf-8', write_through=True)
    t.write('ab')
    out.append(b.getvalue())
    b = io.BytesIO()
    t = io.TextIOWrapper(b, encoding='utf-8', line_buffering=True)
    t.write('a\n')
    out.append(b.getvalue())
    b = io.BytesIO()
    t = io.TextIOWrapper(b, encoding='utf-8')
    t.write('hello\n')
    out.append(t.tell())
    t.seek(0)
    out.append(t.read())
    return out


def check_a_dropped_file_open_made_is_on_disk():
    # CPython's refcount closes the dropped file, writing what its
    # TextIOWrapper held; Grail has none, so the text file open() makes
    # over its own binary file hands each write on at once.
    out = []
    root = tempfile.mkdtemp()
    try:
        for i, kw in enumerate(({'encoding': 'utf-16'},
                                {'encoding': 'utf-8', 'errors': 'replace'},
                                {'encoding': 'utf-8', 'newline': '\r'})):
            path = os.path.join(root, str(i))
            open(path, 'w', **kw).write('a\nb')
            with open(path, 'rb') as f:
                out.append(f.read())
    finally:
        shutil.rmtree(root)
    return out


def check_reconfigure_argument_checks():
    class BadIndex:
        def __index__(self):
            1 / 0
    txt = io.TextIOWrapper(io.BytesIO(), 'ascii', 'replace', '\r')
    cases = (dict(encoding=42), dict(encoding='\udcfe'),
             dict(encoding='locale\0'), dict(errors=42),
             dict(errors='\udcfe'), dict(line_buffering=BadIndex()),
             dict(line_buffering=2**1000), dict(write_through=BadIndex()),
             dict(line_buffering=BadIndex(), write_through=BadIndex()))
    return [_outcome(lambda: txt.reconfigure(**kw))[0] for kw in cases]


def check_close_is_quiet_when_closed_detaches():
    wrapper = None
    detached = []
    class ReentrantRaw(io.RawIOBase):
        @property
        def closed(self):
            if wrapper is not None and not detached:
                detached.append(True)
                wrapper.detach()
            return False
    wrapper = io.TextIOWrapper(ReentrantRaw(), encoding='utf-8')
    return [_outcome(wrapper.close), len(detached)]


def check_readinto_counts_are_checked():
    out = []
    for value in (-1, b''):
        raw = io.BufferedReader(io.BytesIO(b'12'))
        raw.readinto = lambda buf, value=value: value
        try:
            io.BufferedReader(raw).readline()
            out.append('read')
        except OSError as e:
            out.append([e.__class__.__name__,
                        type(e.__cause__).__name__ if e.__cause__ else None])
    class Misbehaved(_Raw):
        def readinto(self, b):
            return len(b) * 5
    out.append(_outcome(lambda: io.BufferedReader(Misbehaved()).read(10))[0])
    out.append(io.BufferedReader(_Raw(b'hello\nworld')).readline())
    return out


def _results():
    checks = {
        "io's four ABCs report the module io, _pyio's classes _pyio": check_abcs_belong_to_io,
        '_CHUNK_SIZE starts at 8192, takes only a positive int and stays': check_chunk_size,
        'TextIOWrapper() checks encoding and errors': check_textiowrapper_argument_checks,
        'a failed TextIOWrapper.__init__ leaves it unusable': check_failed_text_init_leaves_it_unusable,
        'a failed buffered __init__ leaves it unusable': check_failed_buffered_init_leaves_it_unusable,
        'an __init__ after a failed one works again': check_a_reinit_after_a_failure_works_again,
        'short text writes are held until _CHUNK_SIZE': check_short_writes_are_held_until_chunk_size,
        'a write from inside buffer.write keeps the order': check_a_reentrant_write_keeps_the_order,
        'when held text reaches the buffer': check_when_held_text_reaches_the_buffer,
        'a dropped file open() made is on disk': check_a_dropped_file_open_made_is_on_disk,
        'reconfigure() checks its arguments': check_reconfigure_argument_checks,
        'close() is quiet when closed detaches': check_close_is_quiet_when_closed_detaches,
        'a raw readinto() count is checked': check_readinto_counts_are_checked,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in sorted(_results().items()):
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

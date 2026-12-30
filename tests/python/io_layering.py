"""open() answers CPython's layers: a buffered binary file over a raw one,
and text over the buffer.

Every binary file open() answered was the raw ``_io.FileIO``, whatever the
mode or buffering -- no peek, read1, raw or detach, and not an
io.BufferedIOBase -- and a text file was a SUBCLASS of FileIO, so it had
readinto, readall, closefd and _blksize, and no buffer, errors,
line_buffering, write_through or detach (#2782).  open() now answers a
BufferedReader, BufferedWriter or BufferedRandom by the mode, the raw FileIO
for buffering=0, and a TextIOWrapper whose ``buffer`` is the buffered file
and whose buffer's ``raw`` is the FileIO, closing together.

Reading through two layers at once is left out: CPython's buffer reads
ahead of its raw file, and Grail's layers share one position.  So is
``buffer`` after a text file's detach() and an assignment to it: 3.14.9
made it a getter that raises, where 3.14.8, which CI checks against, has a
read-only member that reads None.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import io
import os
import shutil
import sys
import tempfile
import warnings

DIR = tempfile.mkdtemp()
P = os.path.join(DIR, 'f')
with open(P, 'wb') as f:
    f.write(b'abc\ndef\n')


def new_path(name):
    return os.path.join(DIR, name)


def err(fn):
    try:
        return repr(fn())
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


def kind(f):
    try:
        return [type(f).__name__] + [c.__name__ for c in type(f).__mro__[1:]]
    finally:
        f.close()


def abcs(f):
    try:
        return [n for n in ('IOBase', 'RawIOBase', 'BufferedIOBase', 'TextIOBase',
                            'FileIO', 'BufferedReader', 'BufferedWriter', 'TextIOWrapper')
                if isinstance(f, getattr(io, n))]
    finally:
        f.close()


NAMES = ('read1', 'readinto', 'readinto1', 'peek', 'raw', 'detach', 'readall',
         'closefd', '_blksize', 'buffer', 'errors', 'line_buffering',
         'write_through', '_checkClosed', '_checkSeekable')


def has(f):
    try:
        return [n for n in NAMES if hasattr(f, n)]
    finally:
        f.close()


def shown(text):
    return text.replace(DIR, 'D')


def closed_then(mode, call):
    f = open(new_path('w') if 'w' in mode else P, mode)
    f.close()
    return err(lambda: call(f))


def detached(mode, call):
    f = open(P, mode)
    raw = f.detach()
    try:
        return err(lambda: call(f))
    finally:
        raw.close()


def detached_raw():
    raw = open(P, 'rb').detach()
    out = [type(raw).__name__, raw.read(), raw.closed]
    raw.close()
    return out + [raw.closed]


def layers():
    t = open(P, encoding='utf-8')
    b = t.buffer
    r = b.raw
    out = [t.buffer is b, b.raw is r, type(b).__name__, type(r).__name__, b.mode, r.mode,
           b.name == P, r.name == P]
    t.close()
    return out + [b.closed, r.closed]


def closing_the_buffer():
    t = open(P, encoding='utf-8')
    t.buffer.close()
    return [t.closed, err(t.read)]


def closing_the_raw():
    b = open(P, 'rb')
    b.raw.close()
    return [b.closed, err(b.read)]


def line_buffered():
    q = new_path('lines')
    w = open(q, 'w', buffering=1, encoding='utf-8')
    w.write('one\n')
    with open(q, encoding='utf-8') as r:
        seen = r.read()
    w.close()
    return [w.line_buffering, seen]


def binary_line_buffering():
    with warnings.catch_warnings(record=True) as caught:
        warnings.simplefilter('always')
        # Files the checks above left open warn when they are collected, which
        # Grail may do at any time, so also here (#3610).
        warnings.simplefilter('ignore', ResourceWarning)
        f = open(P, 'rb', buffering=1)
        f.close()
    return [type(f).__name__] + [(w.category.__name__, str(w.message)) for w in caught]


def text_detach():
    t = open(P, encoding='utf-8')
    b = t.detach()
    out = [type(b).__name__, err(t.read), err(lambda: t.closed), repr(t), b.read()]
    b.close()
    return out


def codec_text():
    q = new_path('utf16')
    with open(q, 'w', encoding='utf-16') as w:
        w.write('h\xe9llo\n')
    with open(q, encoding='utf-16') as r:
        return [type(r.buffer).__name__, r.read()]


def reads():
    with open(P, 'rb') as f:
        out = [f.read(2), f.peek(1)[:1], f.tell(), f.read1(2), f.tell()]
        b = bytearray(2)
        out += [f.readinto(b), bytes(b), f.read1(), f.read()]
    return out


def random_access():
    q = new_path('random')
    shutil.copyfile(P, q)
    with open(q, 'r+b') as f:
        out = [f.peek(1)[:1], f.write(b'X'), f.seek(0), f.read()]
    return out


def unbuffered_text():
    q = new_path('unbuffered')
    out = err(lambda: open(q, 'w', buffering=0))
    return [out, os.path.exists(q)]


RESULTS = {
    'rb': kind(open(P, 'rb')),
    'wb': kind(open(new_path('w'), 'wb')),
    'ab': kind(open(new_path('a'), 'ab')),
    'xb': kind(open(new_path('x'), 'xb')),
    'r+b': kind(open(P, 'r+b')),
    'w+b': kind(open(new_path('wplus'), 'w+b')),
    'rb, buffering=0': kind(open(P, 'rb', buffering=0)),
    'rb, buffering=5': kind(open(P, 'rb', buffering=5)),
    'r': kind(open(P, encoding='utf-8')),
    'open_code': kind(io.open_code(P)),
    'rb ABCs': abcs(open(P, 'rb')),
    'wb ABCs': abcs(open(new_path('w'), 'wb')),
    'rb, buffering=0 ABCs': abcs(open(P, 'rb', buffering=0)),
    'r ABCs': abcs(open(P, encoding='utf-8')),
    'rb has': has(open(P, 'rb')),
    'wb has': has(open(new_path('w'), 'wb')),
    'rb, buffering=0 has': has(open(P, 'rb', buffering=0)),
    'r has': has(open(P, encoding='utf-8')),
    'rb repr': shown(repr(open(P, 'rb'))),
    'closed rb repr': closed_then('rb', lambda f: shown(repr(f))),
    'reads': reads(),
    'random access': random_access(),
    'iteration': list(open(P, 'rb')),
    'wb read': err(lambda: open(new_path('w'), 'wb').read()),
    'wb read1': err(lambda: open(new_path('w'), 'wb').read1(1)),
    'wb readline': err(lambda: open(new_path('w'), 'wb').readline()),
    'rb write': err(lambda: open(P, 'rb').write(b'x')),
    'rb truncate': err(lambda: open(P, 'rb').truncate()),
    'closed read': closed_then('rb', lambda f: f.read()),
    'closed readline': closed_then('rb', lambda f: f.readline()),
    'closed peek': closed_then('rb', lambda f: f.peek()),
    'closed seek': closed_then('rb', lambda f: f.seek(0)),
    'closed readinto': closed_then('rb', lambda f: f.readinto(bytearray(1))),
    'closed write': closed_then('wb', lambda f: f.write(b'x')),
    'closed flush': closed_then('wb', lambda f: f.flush()),
    'closed wb read': closed_then('wb', lambda f: f.read()),
    'set mode': err(lambda: setattr(open(P, 'rb'), 'mode', 'x')),
    'set name': err(lambda: setattr(open(P, 'rb'), 'name', 'x')),
    'set closed': err(lambda: setattr(open(P, 'rb'), 'closed', 1)),
    'set raw': err(lambda: setattr(open(P, 'rb'), 'raw', 1)),
    'read after detach': detached('rb', lambda f: f.read()),
    'closed after detach': detached('rb', lambda f: f.closed),
    'name after detach': detached('rb', lambda f: f.name),
    'close after detach': detached('rb', lambda f: f.close()),
    'repr after detach': detached('rb', lambda f: repr(f)),
    'the detached raw reads on': detached_raw(),
    'layers': layers(),
    'closing the buffer': closing_the_buffer(),
    'closing the raw': closing_the_raw(),
    'text detach': text_detach(),
    'text attributes': err(lambda: (lambda t: [t.errors, t.line_buffering, t.write_through,
                                                 t.close()])(open(P, encoding='utf-8'))),
    'set errors': err(lambda: setattr(open(P, encoding='utf-8'), 'errors', 'x')),
    'set encoding': err(lambda: setattr(open(P, encoding='utf-8'), 'encoding', 'x')),
    'set text mode': err(lambda: setattr(open(P, encoding='utf-8'), 'mode', 'x')),
    'line buffered': line_buffered(),
    'binary buffering=1': binary_line_buffering(),
    'unbuffered text': unbuffered_text(),
    'buffering str': err(lambda: open(P, 'rb', buffering='x')),
    'codec text': codec_text(),
}

shutil.rmtree(DIR)


EXPECTED = {
    'rb': ['BufferedReader', '_BufferedIOBase', '_IOBase', 'object'],
    'wb': ['BufferedWriter', '_BufferedIOBase', '_IOBase', 'object'],
    'ab': ['BufferedWriter', '_BufferedIOBase', '_IOBase', 'object'],
    'xb': ['BufferedWriter', '_BufferedIOBase', '_IOBase', 'object'],
    'r+b': ['BufferedRandom', '_BufferedIOBase', '_IOBase', 'object'],
    'w+b': ['BufferedRandom', '_BufferedIOBase', '_IOBase', 'object'],
    'rb, buffering=0': ['FileIO', '_RawIOBase', '_IOBase', 'object'],
    'rb, buffering=5': ['BufferedReader', '_BufferedIOBase', '_IOBase', 'object'],
    'r': ['TextIOWrapper', '_TextIOBase', '_IOBase', 'object'],
    'open_code': ['BufferedReader', '_BufferedIOBase', '_IOBase', 'object'],
    'rb ABCs': ['IOBase', 'BufferedIOBase', 'BufferedReader'],
    'wb ABCs': ['IOBase', 'BufferedIOBase', 'BufferedWriter'],
    'rb, buffering=0 ABCs': ['IOBase', 'RawIOBase', 'FileIO'],
    'r ABCs': ['IOBase', 'TextIOBase', 'TextIOWrapper'],
    'rb has': ['read1', 'readinto', 'readinto1', 'peek', 'raw', 'detach', '_checkClosed', '_checkSeekable'],
    'wb has': ['read1', 'readinto', 'readinto1', 'raw', 'detach', '_checkClosed', '_checkSeekable'],
    'rb, buffering=0 has': ['readinto', 'readall', 'closefd', '_blksize', '_checkClosed', '_checkSeekable'],
    'r has': ['detach', 'buffer', 'errors', 'line_buffering', 'write_through', '_checkClosed', '_checkSeekable'],
    'rb repr': "<_io.BufferedReader name='D/f'>",
    'closed rb repr': '"<_io.BufferedReader name=\'D/f\'>"',
    'reads': [b'ab', b'c', 2, b'c\n', 4, 2, b'de', b'f\n', b''],
    'random access': [b'a', 1, 0, b'Xbc\ndef\n'],
    'iteration': [b'abc\n', b'def\n'],
    'wb read': 'UnsupportedOperation: read',
    'wb read1': 'UnsupportedOperation: read1',
    'wb readline': 'UnsupportedOperation: read',
    'rb write': 'UnsupportedOperation: write',
    'rb truncate': 'UnsupportedOperation: truncate',
    'closed read': 'ValueError: read of closed file',
    'closed readline': 'ValueError: readline of closed file',
    'closed peek': 'ValueError: peek of closed file',
    'closed seek': 'ValueError: seek of closed file',
    'closed readinto': 'ValueError: readinto of closed file',
    'closed write': 'ValueError: write to closed file',
    'closed flush': 'ValueError: flush of closed file',
    'closed wb read': 'UnsupportedOperation: read',
    'set mode': "AttributeError: attribute 'mode' of '_io.BufferedReader' objects is not writable",
    'set name': "AttributeError: attribute 'name' of '_io.BufferedReader' objects is not writable",
    'set closed': "AttributeError: attribute 'closed' of '_io.BufferedReader' objects is not writable",
    'set raw': 'AttributeError: readonly attribute',
    'read after detach': 'ValueError: raw stream has been detached',
    'closed after detach': 'ValueError: raw stream has been detached',
    'name after detach': 'ValueError: raw stream has been detached',
    'close after detach': 'ValueError: raw stream has been detached',
    'repr after detach': "'<_io.BufferedReader>'",
    'the detached raw reads on': ['FileIO', b'abc\ndef\n', False, True],
    'layers': [True, True, 'BufferedReader', 'FileIO', 'rb', 'rb', True, True, True, True],
    'closing the buffer': [True, 'ValueError: I/O operation on closed file.'],
    'closing the raw': [True, 'ValueError: read of closed file'],
    'text detach': ['BufferedReader', 'ValueError: underlying buffer has been detached', 'ValueError: underlying buffer has been detached', "<_io.TextIOWrapper mode='r' encoding='utf-8'>", b'abc\ndef\n'],
    'text attributes': "['strict', False, False, None]",
    'set errors': "AttributeError: attribute 'errors' of '_io.TextIOWrapper' objects is not writable",
    'set encoding': 'AttributeError: readonly attribute',
    'set text mode': 'None',
    'line buffered': [True, 'one\n'],
    'binary buffering=1': ['BufferedReader', ('RuntimeWarning', "line buffering (buffering=1) isn't supported in binary mode, the default buffer size will be used")],
    'unbuffered text': ["ValueError: can't have unbuffered text I/O", True],
    'buffering str': "TypeError: 'str' object cannot be interpreted as an integer",
    'codec text': ['BufferedReader', 'héllo\n'],
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

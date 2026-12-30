"""os.pipe, os.dup, os.dup2, os.get_blocking and os.set_blocking (#2818).

EXPECTED is CPython 3.14's output: run this file with --emit to print it.
OsPipeAndDupTestCase compares every row.
"""

import errno
import os
import signal
import sys
import tempfile
import threading
import time

r = {}


def check(label, fn):
    r[label] = outcome(fn)


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return [type(e).__name__, str(e)]


def with_pipe(fn):
    def run():
        ends = os.pipe()
        try:
            return fn(*ends)
        finally:
            for fd in ends:
                try:
                    os.close(fd)
                except OSError:
                    pass
    return run


def closed_descriptor():
    """A number that was a descriptor and is not one now."""
    a, b = os.pipe()
    os.close(a)
    os.close(b)
    return b


def free_number():
    """A number well above the open descriptors that none of them has."""
    n = 90
    while True:
        try:
            os.get_inheritable(n)
        except OSError:
            return n
        n += 1


# -- pipe ---------------------------------------------------------------------

def carries_bytes(a, b):
    n = os.write(b, b'some bytes')
    return [n, os.read(a, 4), os.read(a, 100)]


def end_of_file(a, b):
    os.write(b, b'x')
    os.close(b)
    return [os.read(a, 10), os.read(a, 10)]


def wrong_end(a, b):
    return [outcome(lambda: os.write(a, b'x')), outcome(lambda: os.read(b, 1))]


def no_position(a, b):
    return outcome(lambda: os.lseek(a, 0, os.SEEK_CUR))


def through_files():
    a, b = os.pipe()
    with os.fdopen(b, 'w') as w:
        w.write('one\ntwo\n')
    with os.fdopen(a) as f:
        lines = f.readlines()
    return [lines, outcome(lambda: os.read(a, 1)), outcome(lambda: os.write(b, b'x'))]


def file_abilities(a, b):
    with open(a, 'rb', 0, closefd=False) as r, open(b, 'wb', 0, closefd=False) as w:
        return [[f.readable(), f.writable(), f.seekable(), outcome(f.tell)] for f in (r, w)]


check('a file over a pipe', with_pipe(file_abilities))
check('pipe answers a pair of ints', with_pipe(
    lambda a, b: [type(os.pipe).__name__, a != b, type(a).__name__, type(b).__name__]))
check('pipe takes no argument', lambda: outcome(lambda: os.pipe(1))[0])
check('a pipe is a tuple', lambda: [type(p := os.pipe()).__name__, len(p), os.close(p[0]), os.close(p[1])])
check('a pipe carries bytes', with_pipe(carries_bytes))
check('end of file once the write end is closed', with_pipe(end_of_file))
check('the wrong end', with_pipe(wrong_end))
check('a pipe has no position', with_pipe(no_position))
check('neither end is inheritable', with_pipe(
    lambda a, b: [os.get_inheritable(a), os.get_inheritable(b)]))
check('through os.fdopen', through_files)


# -- dup ----------------------------------------------------------------------

def dup_outlives(a, b):
    c = os.dup(b)
    os.close(b)
    try:
        n = os.write(c, b'via the copy')
        return [c not in (a, b), n, os.read(a, 100), os.get_inheritable(c)]
    finally:
        os.close(c)


def dup_shares_position():
    with tempfile.TemporaryFile() as f:
        f.write(b'0123456789')
        f.flush()
        c = os.dup(f.fileno())
        try:
            os.lseek(c, 3, os.SEEK_SET)
            return [os.read(c, 2), os.lseek(f.fileno(), 0, os.SEEK_CUR)]
        finally:
            os.close(c)


check('a dup outlives the original', with_pipe(dup_outlives))
check('a dup shares the position', dup_shares_position)
check('dup of a closed descriptor', lambda: os.dup(closed_descriptor()))
check('dup of a negative number', lambda: os.dup(-1))
check('dup of a str', lambda: os.dup('1'))
check('dup of too large a number', lambda: os.dup(1 << 40))


# -- dup2 ---------------------------------------------------------------------

def onto_an_open_one(a, b):
    """fd2 is closed first, so the second pipe's reader sees end of file."""
    c, d = os.pipe()
    try:
        same = os.dup2(b, d) == d
        os.write(d, b'to the first')
        return [same, os.read(a, 100), os.read(c, 10), os.get_inheritable(d)]
    finally:
        os.close(c)
        os.close(d)


def onto_a_free_number(a, b):
    n = free_number()
    got = os.dup2(b, n)
    try:
        os.write(n, b'free')
        return [got == n, os.read(a, 10), os.get_inheritable(n)]
    finally:
        os.close(n)


def not_inheritable(a, b):
    n = free_number()
    out = []
    os.dup2(b, n, inheritable=False)
    out.append(os.get_inheritable(n))
    os.dup2(fd=b, fd2=n)
    out.append(os.get_inheritable(n))
    os.dup2(b, n, False)
    out.append(os.get_inheritable(n))
    os.close(n)
    return out


def onto_itself(a, b):
    return [os.dup2(b, b) == b, os.write(b, b'still'), os.read(a, 10)]


def bad_source(a, b):
    """A failing dup2 leaves fd2 as it was."""
    e = outcome(lambda: os.dup2(closed_descriptor(), b))
    return [e, os.write(b, b'kept'), os.read(a, 10)]


check('dup2 onto an open descriptor', with_pipe(onto_an_open_one))
check('dup2 onto a free number', with_pipe(onto_a_free_number))
check('dup2 inheritable or not', with_pipe(not_inheritable))
check('dup2 onto itself', with_pipe(onto_itself))
check('dup2 from a closed descriptor', with_pipe(bad_source))
check('dup2 onto a negative number', with_pipe(lambda a, b: os.dup2(b, -1)))
check('dup2 onto a str', with_pipe(lambda a, b: os.dup2(b, 'x')))
check('dup2 of one argument', with_pipe(lambda a, b: os.dup2(b)))
check('dup2 with an unknown keyword', with_pipe(lambda a, b: os.dup2(b, a, nope=1)))


# -- get_blocking and set_blocking ----------------------------------------------

def blocking(a, b):
    out = [os.get_blocking(a), os.set_blocking(a, False), os.get_blocking(a), os.get_blocking(b)]
    try:
        os.read(a, 1)
    except BlockingIOError as e:
        out.append(e.errno == errno.EAGAIN)
    os.write(b, b'x')
    out.append(os.read(a, 1))
    os.set_blocking(a, 1)
    out.append(os.get_blocking(a))
    return out


def fills_up(a, b):
    """A full pipe takes no more, rather than waiting for a reader."""
    os.set_blocking(b, False)
    total = 0
    try:
        while total < 1 << 24:
            total += os.write(b, b'x' * 4096)
    except BlockingIOError:
        return total > 0
    return 'never filled'


def reader_first(a, b):
    """The reader waits on an empty pipe while the writer has yet to run."""
    got = []
    t = threading.Thread(target=lambda: got.append(os.read(a, 100)))
    t.start()
    time.sleep(0.02)
    before = list(got)
    os.write(b, b'late')
    t.join()
    return [before, got]


def readinto_first(a, b):
    got = bytearray(4)
    t = threading.Thread(target=lambda: os.readinto(a, got))
    t.start()
    time.sleep(0.02)
    os.write(b, b'late')
    t.join()
    return bytes(got)


def more_than_it_holds(a, b):
    """The writer waits on a full pipe while the reader has yet to run."""
    data = bytes(range(256)) * 1000
    wrote = []
    t = threading.Thread(target=lambda: wrote.append(os.write(b, data)))
    t.start()
    time.sleep(0.02)
    before = list(wrote)
    got = b''
    while len(got) < len(data):
        got += os.read(a, 65536)
    t.join()
    return [before, wrote, got == data]


def waits_on_a_copy(a, b):
    c = os.dup(a)
    n = free_number()
    os.dup2(a, n)
    out = []
    for fd in (c, n):
        t = threading.Thread(target=lambda: out.append(os.read(fd, 100)))
        t.start()
        time.sleep(0.02)
        os.write(b, b'copy')
        t.join()
        os.close(fd)
    return out


def nobody_reads(a, b):
    os.close(a)
    return outcome(lambda: os.write(b, b'x'))


def wakeup_fd(a, b):
    out = [outcome(lambda: signal.set_wakeup_fd(b))[0]]
    os.set_blocking(b, False)
    out.append(signal.set_wakeup_fd(b))
    out.append(signal.set_wakeup_fd(-1) == b)
    return out


check('a thread that reads first', with_pipe(reader_first))
check('a thread that reads into a buffer first', with_pipe(readinto_first))
check('more than a pipe holds', with_pipe(more_than_it_holds))
check('waiting on a copy', with_pipe(waits_on_a_copy))
check('a pipe nobody reads', with_pipe(nobody_reads))
check('signal.set_wakeup_fd wants a non-blocking one', with_pipe(wakeup_fd))
check('blocking', with_pipe(blocking))
check('a full pipe', with_pipe(fills_up))
check('get_blocking of a closed descriptor', lambda: os.get_blocking(closed_descriptor()))
check('set_blocking of a closed descriptor', lambda: os.set_blocking(closed_descriptor(), False))
check('set_blocking of a str', lambda: os.set_blocking('x', False))


EXPECTED = {
    'a file over a pipe': [[True, False, False, ['OSError', '[Errno 29] Illegal seek']], [False, True, False, ['OSError', '[Errno 29] Illegal seek']]],
    'pipe answers a pair of ints': ['builtin_function_or_method', True, 'int', 'int'],
    'pipe takes no argument': 'TypeError',
    'a pipe is a tuple': ['tuple', 2, None, None],
    'a pipe carries bytes': [10, b'some', b' bytes'],
    'end of file once the write end is closed': [b'x', b''],
    'the wrong end': [['OSError', '[Errno 9] Bad file descriptor'], ['OSError', '[Errno 9] Bad file descriptor']],
    'a pipe has no position': ['OSError', '[Errno 29] Illegal seek'],
    'neither end is inheritable': [False, False],
    'through os.fdopen': [['one\n', 'two\n'], ['OSError', '[Errno 9] Bad file descriptor'], ['OSError', '[Errno 9] Bad file descriptor']],
    'a dup outlives the original': [True, 12, b'via the copy', False],
    'a dup shares the position': [b'34', 5],
    'dup of a closed descriptor': ['OSError', '[Errno 9] Bad file descriptor'],
    'dup of a negative number': ['OSError', '[Errno 9] Bad file descriptor'],
    'dup of a str': ['TypeError', "'str' object cannot be interpreted as an integer"],
    'dup of too large a number': ['OverflowError', 'Python int too large to convert to C int'],
    'dup2 onto an open descriptor': [True, b'to the first', b'', True],
    'dup2 onto a free number': [True, b'free', True],
    'dup2 inheritable or not': [False, True, False],
    'dup2 onto itself': [True, 5, b'still'],
    'dup2 from a closed descriptor': [['OSError', '[Errno 9] Bad file descriptor'], 4, b'kept'],
    'dup2 onto a negative number': ['OSError', '[Errno 9] Bad file descriptor'],
    'dup2 onto a str': ['TypeError', "'str' object cannot be interpreted as an integer"],
    'dup2 of one argument': ['TypeError', "dup2() missing required argument 'fd2' (pos 2)"],
    'dup2 with an unknown keyword': ['TypeError', "dup2() got an unexpected keyword argument 'nope'"],
    'a thread that reads first': [[], [b'late']],
    'a thread that reads into a buffer first': b'late',
    'more than a pipe holds': [[], [256000], True],
    'waiting on a copy': [b'copy', b'copy'],
    'a pipe nobody reads': ['BrokenPipeError', '[Errno 32] Broken pipe'],
    'signal.set_wakeup_fd wants a non-blocking one': ['ValueError', -1, True],
    'blocking': [True, None, False, True, True, b'x', True],
    'a full pipe': True,
    'get_blocking of a closed descriptor': ['OSError', '[Errno 9] Bad file descriptor'],
    'set_blocking of a closed descriptor': ['OSError', '[Errno 9] Bad file descriptor'],
    'set_blocking of a str': ['TypeError', "'str' object cannot be interpreted as an integer"],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in EXPECTED:
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in [k for k in r if k not in EXPECTED]:
            print('FAIL %s is not in EXPECTED' % extra)

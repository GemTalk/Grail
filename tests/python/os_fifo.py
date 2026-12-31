"""Opening a named pipe waits for its other end while the other threads run
(#3615).  Grail's threads share one thread of the operating system, and the open
waited inside the C library, so the thread about to open the other end never did
and the program stopped.
"""

import errno
import io
import os
import subprocess
import tempfile
import threading
import time

r = {}
TOP = tempfile.mkdtemp()


def pipe(name):
    path = os.path.join(TOP, name)
    os.mkfifo(path)
    return path


def together(first, second, delay=0.05):
    """What two functions answer when second starts a little after first."""
    got = {}

    def run(name, f):
        try:
            got[name] = f()
        except Exception as e:
            got[name] = '%s: %s' % (type(e).__name__, e)

    threads = [threading.Thread(target=run, args=a) for a in (('first', first), ('second', second))]
    threads[0].start()
    time.sleep(delay)
    threads[1].start()
    for each in threads:
        each.join()
    return got['first'], got['second']


def read(path, mode='rb', **kwargs):
    def body():
        with open(path, mode, **kwargs) as f:
            return f.read()
    return body


def write(path, data, mode='wb', **kwargs):
    def body():
        with open(path, mode, **kwargs) as f:
            return f.write(data)
    return body


def with_descriptors(path):
    def reader():
        fd = os.open(path, os.O_RDONLY)
        try:
            return [os.read(fd, 3), os.read(fd, 10), os.read(fd, 10), os.get_blocking(fd)]
        finally:
            os.close(fd)

    def writer():
        fd = os.open(path, os.O_WRONLY)
        try:
            return os.write(fd, b'abcde'), os.get_blocking(fd), os.get_inheritable(fd)
        finally:
            os.close(fd)
    return reader, writer


def raw(path):
    def body():
        with io.FileIO(path) as f:
            return f.read(), type(f).__name__, f.name == path
    return body


def refused():
    path = pipe('refused')
    try:
        os.open(path, os.O_WRONLY | os.O_NONBLOCK)
    except OSError as e:
        first = errno.errorcode[e.errno], e.filename == path
    fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
    other = os.open(path, os.O_WRONLY | os.O_NONBLOCK)
    os.write(other, b'now')
    os.close(other)
    got = os.read(fd, 10), os.read(fd, 10), os.get_blocking(fd)
    os.close(fd)
    return first, got


def both_ways():
    # One descriptor for both ends never waits.
    fd = os.open(pipe('both ways'), os.O_RDWR)
    try:
        return os.write(fd, b'self'), os.read(fd, 10)
    finally:
        os.close(fd)


def other_program():
    path = pipe('program')
    with subprocess.Popen(['cat', path], stdout=subprocess.PIPE) as p:
        write(path, b'to a program')()
        return p.stdout.read(), p.wait()


p = pipe('a')
r['reader first'] = together(read(p), write(p, b'hello'))
r['writer first'] = together(write(p, b'again'), read(p))
r['text'] = together(read(p, 'r', encoding='utf-8'), write(p, 'caf\xe9\n', 'a', encoding='utf-8'))
r['unbuffered'] = together(write(p, b'raw', buffering=0), read(p, buffering=0))
r['more than it holds'] = tuple(
    len(x) if isinstance(x, bytes) else x
    for x in together(write(p, b'x' * 200000), read(p)))
r['descriptors'] = together(*with_descriptors(pipe('b')))
r['descriptors, writer first'] = together(*reversed(with_descriptors(pipe('c'))))
r['FileIO'] = together(raw(p), write(p, b'through FileIO'))
r['not waiting'] = refused()
r['both ways'] = both_ways()
r['a program reads'] = other_program()
r['a directory'] = None
try:
    open(TOP)
except IsADirectoryError as e:
    r['a directory'] = e.filename == TOP

for name in os.listdir(TOP):
    os.remove(os.path.join(TOP, name))
os.rmdir(TOP)

EXPECTED = {
    'reader first': (b'hello', 5),
    'writer first': (5, b'again'),
    'text': ('caf\xe9\n', 5),
    'unbuffered': (3, b'raw'),
    'more than it holds': (200000, 200000),
    'descriptors': ([b'abc', b'de', b'', True], (5, True, False)),
    'descriptors, writer first': ((5, True, False), [b'abc', b'de', b'', True]),
    'FileIO': ((b'through FileIO', 'FileIO', True), 14),
    'not waiting': (('ENXIO', True), (b'now', b'', False)),
    'both ways': (4, b'self'),
    'a program reads': (b'to a program', 0),
    'a directory': True,
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

"""A FileIO subclass with an __init__ of its own (#3664).

``super().__init__(...)'' opens the file, as it does for any other base.  Grail's
FileIO had no __init__, so the file was never opened, and close() at the end of
a ``with'' was a Smalltalk error that no ``except'' catches.

EXPECTED is CPython 3.14's.
"""

import io
import os
import tempfile

r = {}
fd, path = tempfile.mkstemp()
os.close(fd)


def check(name, f):
    try:
        r[name] = f()
    except (OSError, TypeError, ValueError) as e:
        r[name] = type(e).__name__


class Forwards(io.FileIO):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)


class Reads(io.FileIO):
    def __init__(self, path):
        self.before = 1
        super().__init__(path)
        self.after = self.read()


class Inherits(Reads):
    pass


class Chains(Forwards):
    def __init__(self, path):
        super().__init__(path, 'r+b')


class Names(io.FileIO):
    def __init__(self, path):
        io.FileIO.__init__(self, path, mode='rb')


class NeverOpens(io.FileIO):
    def __init__(self, path):
        pass


class New(io.FileIO):
    def __new__(cls, *args):
        return super().__new__(cls, *args)


class Records(io.FileIO):
    """Construction calls no method of the subclass."""

    calls = []

    def close(self):
        self.calls.append('close')
        super().close()

    def flush(self):
        self.calls.append('flush')
        super().flush()


def records():
    Records.calls.clear()
    f = Records(path, 'rb')
    made = list(Records.calls)
    f.__init__(path, 'rb')
    again = list(Records.calls)
    f.close()
    return made, again, Records.calls


def write():
    with Forwards(path, 'wb') as f:
        answer = f.write(b'ab'), f.mode, f.name == path, f.writable(), f.readable()
    return answer, f.closed


def read(cls):
    def run():
        with cls(path) as f:
            return f.read(), f.mode

    return run


def attributes(cls):
    def run():
        with cls(path) as f:
            return f.before, f.after

    return run


def again():
    f = io.FileIO(path)
    f.__init__(path, 'r+')
    answer = f.mode, f.read()
    f.close()
    return answer


def buffered():
    with io.BufferedReader(Forwards(path, 'rb')) as f:
        return f.read()


def not_opened():
    f = NeverOpens(path)
    return f.closed, f.close()


check('writes', write)
check('reads in __init__', attributes(Reads))
check('inherits an __init__', attributes(Inherits))
for cls in Forwards, Chains, Names, New:
    check('%s reads' % cls.__name__, read(cls))
check('__init__ again', again)
check('calls no close()', records)
check('under a BufferedReader', buffered)
check('never opened', not_opened)
check('never opened, read', lambda: NeverOpens(path).read())
check('never opened, write', lambda: NeverOpens(path).write(b''))
check('no arguments', lambda: Forwards())
check('a bad mode', lambda: Forwards(path, 'zz'))
check('no such file', lambda: Forwards(path + 'none'))
os.unlink(path)


EXPECTED = {
    'writes': ((2, 'wb', True, True, False), True),
    'reads in __init__': (1, b'ab'),
    'inherits an __init__': (1, b'ab'),
    'Forwards reads': (b'ab', 'rb'),
    'Chains reads': (b'ab', 'rb+'),
    'Names reads': (b'ab', 'rb'),
    'New reads': (b'ab', 'rb'),
    '__init__ again': ('rb+', b'ab'),
    'calls no close()': ([], [], ['close', 'flush']),
    'under a BufferedReader': b'ab',
    'never opened': (True, None),
    'never opened, read': 'ValueError',
    'never opened, write': 'ValueError',
    'no arguments': 'TypeError',
    'a bad mode': 'ValueError',
    'no such file': 'FileNotFoundError',
}


def mismatches():
    """The names of the checks whose result is not CPython's."""
    return sorted(
        k for k in set(r) | set(EXPECTED) if k not in r or k not in EXPECTED or r[k] != EXPECTED[k]
    )


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k, 'missing')
        print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('FAIL %s is not in EXPECTED' % extra)

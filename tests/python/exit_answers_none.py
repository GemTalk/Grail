"""``__exit__'' of the built-in context managers answers None, not False (#3959).

Neither stops an exception, but a program can call the method itself, and
test_file's testMethods compares what it answers with None.

EXPECTED is CPython 3.14's answers.  Run this file to compare, or with --emit to
print them.
"""

import decimal
import io
import os
import socket
import sys
import tempfile
import threading
import warnings

r = {}


def answers(manager):
    """What __exit__ answers after a block that ended, and one that raised."""
    manager.__enter__()
    return manager.__exit__(None, None, None)


def raising(manager):
    manager.__enter__()
    try:
        raise KeyError('a')
    except KeyError:
        return manager.__exit__(*sys.exc_info())


def propagates(manager):
    try:
        with manager:
            raise KeyError('a')
    except KeyError:
        return True
    return False


handle, NAME = tempfile.mkstemp()
os.close(handle)
MANAGERS = {
    'open(name)': lambda: open(NAME),
    "open(name, 'rb')": lambda: open(NAME, 'rb'),
    "open(name, 'rb', 0)": lambda: open(NAME, 'rb', 0),
    "open(name, 'r+b')": lambda: open(NAME, 'r+b'),
    'StringIO': lambda: io.StringIO('a'),
    'BytesIO': lambda: io.BytesIO(b'a'),
    'memoryview': lambda: memoryview(b'a'),
    'Lock': threading.Lock,
    'RLock': threading.RLock,
    'Condition': threading.Condition,
    'Semaphore': threading.Semaphore,
    'scandir': lambda: os.scandir('/'),
    'catch_warnings': warnings.catch_warnings,
    'socket': socket.socket,
    'localcontext': decimal.localcontext,
}
try:
    for name, make in MANAGERS.items():
        r[name] = [answers(make()), raising(make()), propagates(make())]
    closed = open(NAME)
    closed.close()
    r['a file closed before'] = [closed.__exit__(None, None, None), closed.closed]
finally:
    os.unlink(NAME)

EXPECTED = {
    'open(name)':
        [None, None, True],
    "open(name, 'rb')":
        [None, None, True],
    "open(name, 'rb', 0)":
        [None, None, True],
    "open(name, 'r+b')":
        [None, None, True],
    'StringIO':
        [None, None, True],
    'BytesIO':
        [None, None, True],
    'memoryview':
        [None, None, True],
    'Lock':
        [None, None, True],
    'RLock':
        [None, None, True],
    'Condition':
        [None, None, True],
    'Semaphore':
        [None, None, True],
    'scandir':
        [None, None, True],
    'catch_warnings':
        [None, None, True],
    'socket':
        [None, None, True],
    'localcontext':
        [None, None, True],
    'a file closed before':
        [None, True],
}

RESULTS = {name: r.get(name) == EXPECTED[name] for name in EXPECTED}
RESULTS['every row has an expected value'] = set(r) == set(EXPECTED)


def mismatches():
    return ['%s: got %r, not %r' % (name, r.get(name), EXPECTED.get(name))
            for name, passed in RESULTS.items() if not passed]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        print('EXPECTED = {')
        for name in r:
            print('    %r:\n        %r,' % (name, r[name]))
        print('}')
        sys.exit()
    for name, passed in RESULTS.items():
        print(('OK   ' if passed else 'FAIL ') + name
              + ('' if passed else '\n     got      %r\n     expected %r'
                 % (r.get(name), EXPECTED.get(name))))

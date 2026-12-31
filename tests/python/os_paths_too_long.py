"""Paths longer than the 1,023 bytes GemStone's file primitives take (#3695).

The primitives raise an error no Python handler sees, so os.mkdir of one ended
the program.  A path too long for the system is ENAMETOOLONG.  A relative path
is measured as it was given, however deep the current directory is.
"""

import errno
import io
import os
import shutil
import tempfile

HOME = os.getcwd()
TOP = os.path.realpath(tempfile.mkdtemp())
NAME = 'n' * 200


def outcome(f, *args):
    try:
        result = f(*args)
        if hasattr(result, 'close'):
            result.close()
        return 'done'
    except OSError as e:
        named = e.filename is args[0] or e.filename == args[0]
        return errno.errorcode[e.errno], named


def too_long():
    # Longer than PATH_MAX everywhere: 1,024 on macOS, 4,096 on Linux.
    path = TOP + ('/' + NAME) * 21
    raw = os.fsencode(path)
    wide = TOP + ('/' + '\xe9' * 100) * 21
    r = {f.__name__: outcome(f, path) for f in (
        os.mkdir, os.rmdir, os.remove, os.unlink, os.chdir, os.listdir, os.stat, open)}
    r['write'] = outcome(open, path, 'w')
    r['FileIO'] = outcome(io.FileIO, path)
    r['bytes'] = outcome(os.mkdir, raw)
    r['not ASCII'] = outcome(os.mkdir, wide)
    r['rename from'] = outcome(os.rename, path, TOP + '/x')
    r['exists'] = os.path.exists(path)
    return r


def deep():
    """Work in a directory whose own path is over 1,024 bytes."""
    rows = []
    try:
        os.chdir(TOP)
        for _ in range(7):
            os.mkdir(NAME)
            os.chdir(NAME)
        rows.append(os.getcwd() == TOP + ('/' + NAME) * 7)
        rows.append(os.getcwdb() == os.fsencode(os.getcwd()))
        with open('f', 'w') as f:
            f.write('text')
        with open('f') as f:
            rows.append(f.read())
        with io.FileIO('f') as f:
            rows.append(f.read())
        rows.append(os.path.getsize('f'))
        os.rename('f', 'g')
        os.replace('g', 'h')
        os.makedirs('a/b')
        os.rmdir('a/b')
        rows.append(sorted(os.listdir()))
        rows.append(sorted(e.name for e in os.scandir()))
        os.remove('h')
        rows.append(outcome(os.remove, 'h'))
        os.rmdir('a')
        rows.append(os.listdir('.'))
    finally:
        # Up one level at a time: shutil.rmtree in Grail works by full paths,
        # and these are too long.
        while os.getcwd() != TOP:
            for name in os.listdir('.'):
                (os.rmdir if os.path.isdir(name) else os.remove)(name)
            os.chdir('..')
            os.rmdir(NAME)
        os.chdir(HOME)
    rows.append(os.listdir(TOP))
    return rows


def boundary():
    """An absolute path each side of the primitives' limit, 1,023 bytes.  The
    components are not there, so both are ENOENT where the system takes them."""
    rows = []
    for size in (900, 1023):
        path = TOP
        while size - len(path) > 201:
            path += '/' + NAME
        path += '/' + 'm' * (size - len(path) - 1)
        rows.append((len(path), outcome(os.rmdir, path)))
    return rows


try:
    r = {'too long': too_long(), 'a deep directory': deep(), 'the limit': boundary()}
finally:
    shutil.rmtree(TOP)

LONG = ('ENAMETOOLONG', True)
EXPECTED = {
    'too long': {
        'mkdir': LONG, 'rmdir': LONG, 'remove': LONG, 'unlink': LONG,
        'chdir': LONG, 'listdir': LONG, 'stat': LONG, 'open': LONG,
        'write': LONG, 'FileIO': LONG, 'bytes': LONG, 'not ASCII': LONG,
        'rename from': LONG, 'exists': False},
    'a deep directory': [
        True, True, 'text', b'text', 4, ['a', 'h'], ['a', 'h'], ('ENOENT', True),
        [], []],
    'the limit': [(900, ('ENOENT', True)), (1023, ('ENOENT', True))],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

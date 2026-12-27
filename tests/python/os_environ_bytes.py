"""os.environ holds bytes, and answers them as os.fsdecode decodes them.

CPython's os.environ encodes each key and value with os.fsencode and decodes
what the environment holds with os.fsdecode, both with surrogateescape.  So a
str holding a surrogate escape -- what os.listdir, os.getcwd and sys.argv give
for a name that is not UTF-8 -- is stored as the bytes it stands for, and an
environment value that is not UTF-8 reads back as such a str.

Grail stored and read values through a kernel primitive that coded them as
UTF-8 strictly: storing a surrogate escape raised NotImplementedError (#3315),
and reading a value that is not UTF-8 raised a Smalltalk error no ``except''
sees, which ended the program.

Grail's os.environ reads the live environment, where CPython's is a snapshot
taken at startup, so no row reads back what os.putenv stored: a child process
is asked instead.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import os
import subprocess
import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def message(f):
    """f's exception, as its type name and text."""
    try:
        f()
    except Exception as e:
        return (type(e).__name__, str(e))
    return 'no error'


def child_sees(name):
    """The bytes a child shell process finds in the variable name."""
    out = subprocess.run(['/bin/sh', '-c', 'printf %s "$' + name + '"'],
                         capture_output=True).stdout
    return out


K = 'GRAIL_ENVIRON_BYTES'
SURROGATE = os.fsdecode(b'_dir_\xff')


def surrogate_value():
    os.environ[K] = SURROGATE
    return (os.environ[K] == SURROGATE, os.fsencode(os.environ[K]),
            os.getenv(K) == SURROGATE, child_sees(K))


r['a surrogate escape is stored as its byte'] = outcome(surrogate_value)


def undecodable_read():
    os.environ[K] = os.fsdecode(b'\xe9t\xe9')
    v = os.environ[K]
    return (ascii(v), os.fsencode(v))


r['bytes that are not UTF-8 read as surrogate escapes'] = outcome(undecodable_read)


def round_trip(text):
    def f():
        os.environ[K] = text
        return (os.environ[K] == text, os.fsencode(os.environ[K]), child_sees(K))
    return outcome(f)


r['non-ASCII values round trip'] = [round_trip(t) for t in ('\xe9', '\u2603', '\U0001f600')]


def empty_value():
    os.environ[K] = ''
    return (K in os.environ, os.environ[K], os.environ.get(K, 'absent'))


r['an empty value is set'] = outcome(empty_value)


def long_value():
    os.environ[K] = 'a' * 5000
    return (len(os.environ[K]), len(child_sees(K)))


r['a long value is stored whole'] = outcome(long_value)


def delete():
    os.environ[K] = 'v'
    del os.environ[K]
    return (K in os.environ, os.environ.get(K), message(lambda: os.environ.__delitem__(K)),
            child_sees(K))


r['delete unsets it'] = outcome(delete)


def surrogate_key():
    key = os.fsdecode(b'GRAIL_K\xff')
    os.environ[key] = 'v'
    seen = (os.environ[key], key in os.environ, key in list(os.environ),
            os.environ.copy().get(key))
    del os.environ[key]
    return seen + (key in os.environ,)


r['a surrogate escape in a name'] = outcome(surrogate_key)


def mapping_reads():
    os.environ[K] = SURROGATE
    return (os.environ.copy()[K] == SURROGATE, dict(os.environ.items())[K] == SURROGATE,
            SURROGATE in list(os.environ.values()), os.environ.pop(K) == SURROGATE,
            K in os.environ, os.environ.setdefault(K, SURROGATE) == SURROGATE,
            os.environ[K] == SURROGATE)


r['the mapping methods answer the decoded value'] = outcome(mapping_reads)

r['a key that is not a str'] = [
    message(lambda: os.environ.__setitem__(1, 'v')),
    message(lambda: os.environ.__setitem__(b'GRAIL_B', 'v')),
    message(lambda: os.environ.__getitem__(1)),
]
r['a value that is not a str'] = [
    message(lambda: os.environ.__setitem__(K, 1)),
    message(lambda: os.environ.__setitem__(K, b'v')),
]
r['a name the environment cannot hold'] = [
    message(lambda: os.environ.__setitem__('GRAIL_A=B', 'v')),
    message(lambda: os.environ.__setitem__('', 'v')),
    message(lambda: os.environ.__setitem__('GRAIL_A\0', 'v')),
    message(lambda: os.environ.__setitem__(K, 'v\0')),
]
r['looking up a name the environment cannot hold'] = [
    outcome(lambda: os.environ['GRAIL_A=B']),
    outcome(lambda: os.environ.get('')),
    outcome(lambda: 'GRAIL_A\0' in os.environ),
]
r['putenv refuses as CPython'] = [
    message(lambda: os.putenv('GRAIL_A=B', 'v')),
    message(lambda: os.putenv('', 'v')),
    message(lambda: os.putenv('GRAIL_A\0', 'v')),
    message(lambda: os.putenv(K, 'v\0')),
    message(lambda: os.putenv(1, 'v')),
    message(lambda: os.putenv(K, 1)),
]
r['unsetenv refuses as CPython'] = [
    message(lambda: os.unsetenv('GRAIL_A=B')),
    message(lambda: os.unsetenv('')),
    message(lambda: os.unsetenv('GRAIL_A\0')),
    message(lambda: os.unsetenv(1)),
]


def putenv_bytes():
    os.putenv(b'GRAIL_PUT', b'\xfe\xff')
    first = child_sees('GRAIL_PUT')
    os.putenv('GRAIL_PUT', SURROGATE)
    second = child_sees('GRAIL_PUT')
    os.unsetenv(b'GRAIL_PUT')
    return (first, second, child_sees('GRAIL_PUT'))


r['putenv and unsetenv take bytes and surrogate escapes'] = outcome(putenv_bytes)

os.environ.pop(K, None)


EXPECTED = {
    'a key that is not a str': [('TypeError', 'str expected, not int'), ('TypeError', 'str expected, not bytes'), ('TypeError', 'str expected, not int')],
    'a long value is stored whole': (5000, 5000),
    'a name the environment cannot hold': [('ValueError', 'illegal environment variable name'), ('OSError', '[Errno 22] Invalid argument'), ('ValueError', 'embedded null byte'), ('ValueError', 'embedded null byte')],
    'a surrogate escape in a name': ('v', True, True, 'v', False),
    'a surrogate escape is stored as its byte': (True, b'_dir_\xff', True, b'_dir_\xff'),
    'a value that is not a str': [('TypeError', 'str expected, not int'), ('TypeError', 'str expected, not bytes')],
    'an empty value is set': (True, '', ''),
    'bytes that are not UTF-8 read as surrogate escapes': ("'\\udce9t\\udce9'", b'\xe9t\xe9'),
    'delete unsets it': (False, None, ('KeyError', "'GRAIL_ENVIRON_BYTES'"), b''),
    'looking up a name the environment cannot hold': ['KeyError', None, False],
    'non-ASCII values round trip': [(True, b'\xc3\xa9', b'\xc3\xa9'), (True, b'\xe2\x98\x83', b'\xe2\x98\x83'), (True, b'\xf0\x9f\x98\x80', b'\xf0\x9f\x98\x80')],
    'putenv and unsetenv take bytes and surrogate escapes': (b'\xfe\xff', b'_dir_\xff', b''),
    'putenv refuses as CPython': [('ValueError', 'illegal environment variable name'), ('OSError', '[Errno 22] Invalid argument'), ('ValueError', 'embedded null byte'), ('ValueError', 'embedded null byte'), ('TypeError', 'expected str, bytes or os.PathLike object, not int'), ('TypeError', 'expected str, bytes or os.PathLike object, not int')],
    'the mapping methods answer the decoded value': (True, True, True, True, False, True, True),
    'unsetenv refuses as CPython': [('OSError', '[Errno 22] Invalid argument'), ('OSError', '[Errno 22] Invalid argument'), ('ValueError', 'embedded null byte'), ('TypeError', 'expected str, bytes or os.PathLike object, not int')],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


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

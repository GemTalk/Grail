"""The socket lookups encode a host name with the idna codec (#3561).

gethostbyname(), gethostbyname_ex(), gethostbyaddr() and getaddrinfo() take a
str, and CPython hands the resolver its IDNA encoding when it is not ASCII.
Grail handed it the name itself, so no internationalised name resolved; bind()
and connect() did encode theirs.  CPython's test_socket test_idna checks this
against a real host, under ``-u network``.

NO NETWORK IS NEEDED HERE: IDNA maps full-width letters and digits to ASCII
ones, so the full-width spellings of 'localhost' and '127.0.0.1' reach the
resolver as those.

On some CI runners 127.0.0.1 itself has no reverse name (#2836, #3364).  There
a gethostbyaddr() that should answer has nothing to check, so its row counts
as agreeing; but only if gethostbyaddr('127.0.0.1') fails as well.

EXPECTED is CPython 3.14's output (--emit prints it).
"""

import socket
import sys

WIDE_LOCALHOST = ''.join(chr(ord(c) + 0xfee0) for c in 'localhost')
WIDE_LOOPBACK = ''.join(chr(ord(c) + 0xfee0) if c != '.' else c for c in '127.0.0.1')
LONG_LABEL = 'x' * 70 + '\xe9.invalid'


def addresses(host):
    return sorted({r[4][0] for r in socket.getaddrinfo(host, 80, socket.AF_INET,
                                                       socket.SOCK_STREAM)})


def outcome(fn, *args):
    try:
        return fn(*args)
    except UnicodeError as exc:
        return type(exc).__name__, exc.encoding
    except TypeError as exc:
        return 'TypeError', str(exc)
    except Exception as exc:
        return type(exc).__name__


UNRESOLVED = '<127.0.0.1 has no reverse name here>'


def by_address(host):
    try:
        return socket.gethostbyaddr(host)[2]
    except socket.herror:
        try:
            socket.gethostbyaddr('127.0.0.1')
        except socket.herror:
            return UNRESOLVED
        raise


LOOKUPS = {
    'gethostbyname': socket.gethostbyname,
    'gethostbyname_ex': lambda h: socket.gethostbyname_ex(h)[2],
    'gethostbyaddr': by_address,
    'getaddrinfo': addresses,
}

ACTUAL = {}
for _name, _fn in LOOKUPS.items():
    ACTUAL[_name + ' of a full-width 127.0.0.1'] = outcome(_fn, WIDE_LOOPBACK)
    ACTUAL[_name + ' of bytes'] = outcome(_fn, b'127.0.0.1')
    ACTUAL[_name + ' of a lone surrogate'] = outcome(_fn, 'a\udcff')
    ACTUAL[_name + ' of a label too long for idna'] = outcome(_fn, LONG_LABEL)
    ACTUAL[_name + ' of an int'] = outcome(_fn, 5)
ACTUAL['gethostbyname of a full-width localhost'] = outcome(socket.gethostbyname, WIDE_LOCALHOST)
ACTUAL['getaddrinfo of a full-width localhost'] = outcome(addresses, WIDE_LOCALHOST)
ACTUAL['gethostbyname of a name with a NUL'] = outcome(socket.gethostbyname, 'a\0b')
# gethostbyname_ex() is IPv4 only.  A set, because Linux's C library can name
# localhost's address twice.
ACTUAL['gethostbyname_ex of localhost'] = outcome(
    lambda h: set(socket.gethostbyname_ex(h)[2]), 'localhost')
ACTUAL['gethostbyname_ex of an IPv6 address'] = outcome(LOOKUPS['gethostbyname_ex'], '::1')

EXPECTED = {'gethostbyname of a full-width 127.0.0.1': '127.0.0.1',
 'gethostbyname of bytes': '127.0.0.1',
 'gethostbyname of a lone surrogate': ('UnicodeEncodeError', 'idna'),
 'gethostbyname of a label too long for idna': ('UnicodeEncodeError', 'idna'),
 'gethostbyname of an int': ('TypeError',
                             'gethostbyname() argument 1 must be str, bytes or bytearray, not int'),
 'gethostbyname_ex of a full-width 127.0.0.1': ['127.0.0.1'],
 'gethostbyname_ex of bytes': ['127.0.0.1'],
 'gethostbyname_ex of a lone surrogate': ('UnicodeEncodeError', 'idna'),
 'gethostbyname_ex of a label too long for idna': ('UnicodeEncodeError', 'idna'),
 'gethostbyname_ex of an int': ('TypeError',
                                'gethostbyname_ex() argument 1 must be str, bytes or bytearray, '
                                'not int'),
 'gethostbyaddr of a full-width 127.0.0.1': ['127.0.0.1'],
 'gethostbyaddr of bytes': ['127.0.0.1'],
 'gethostbyaddr of a lone surrogate': ('UnicodeEncodeError', 'idna'),
 'gethostbyaddr of a label too long for idna': ('UnicodeEncodeError', 'idna'),
 'gethostbyaddr of an int': ('TypeError',
                             'gethostbyaddr() argument 1 must be str, bytes or bytearray, not int'),
 'getaddrinfo of a full-width 127.0.0.1': ['127.0.0.1'],
 'getaddrinfo of bytes': ['127.0.0.1'],
 'getaddrinfo of a lone surrogate': ('UnicodeEncodeError', 'idna'),
 'getaddrinfo of a label too long for idna': ('UnicodeEncodeError', 'idna'),
 'getaddrinfo of an int': ('TypeError', 'getaddrinfo() argument 1 must be string or None'),
 'gethostbyname of a full-width localhost': '127.0.0.1',
 'getaddrinfo of a full-width localhost': ['127.0.0.1'],
 'gethostbyname of a name with a NUL': ('TypeError',
                                        'gethostbyname() argument 1 must be encoded string without '
                                        'null bytes, not str'),
 'gethostbyname_ex of localhost': {'127.0.0.1'},
 'gethostbyname_ex of an IPv6 address': 'gaierror'}

RESULTS = {}
for _name, _got in ACTUAL.items():
    _want = EXPECTED.get(_name, '<no expectation>')
    RESULTS[_name] = (_got in (_want, UNRESOLVED)) or ('got: ' + ascii(_got) + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        import pprint
        pprint.pprint(ACTUAL, width=100, sort_dicts=False)
    else:
        for name, got in RESULTS.items():
            print('OK' if got is True else 'FAIL', name, '' if got is True else got)

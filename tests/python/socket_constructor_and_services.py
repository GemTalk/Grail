"""socket()'s family, type and proto, a raw socket's repr and names, and
getservbyname() and getservbyport() are checked and answered as CPython's
are.

Grail's _socket.socket is a Smalltalk class over GemStone's GsSocket.  It
took socket(2, 1.0) as it was, refused socket(2.5) as "Bad file descriptor"
with no errno, and reported an unknown family as [Errno 97], Linux's number,
everywhere; so pickling a socket at protocol 0 or 1, which calls
_socket.socket(sock), was an OSError rather than a TypeError.  A bare
_socket.socket printed as a PyRawSocket, its class had no __module__, and
GsSocket's service lookups read '80' as a service and answered '0' for a
port with none (test_socket's test_csocket_repr, test_pickle,
testGetServBy).

Where the platforms' socket() give different errnos for the same refusal (a
protocol of the other type, an unknown socket type), only the exception's
class is shown.  No service is looked up by name: a container may have no
services database.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
SocketConstructorAndServicesTestCase asserts is empty.
"""

import _socket
import errno
import pickle
import socket
import sys

r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


def outcome(thunk):
    # The answer, or the exception: by class and errno name for an OSError
    # with an errno, by class and message otherwise.
    try:
        return repr(thunk())
    except OSError as e:
        if e.errno is not None:
            return '%s %s' % (type(e).__name__, errno.errorcode.get(e.errno, e.errno))
        return '%s: %s' % (type(e).__name__, e)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def refused_as(thunk):
    # Only the class of what is raised, or 'made'.
    try:
        thunk().close()
        return 'made'
    except Exception as e:
        return type(e).__name__


def made(*args):
    s = _socket.socket(*args)
    try:
        return (s.family, s.type, s.proto)
    finally:
        s.close()


# --- socket() -----------------------------------------------------------

NOT_INTS = [(2.5,), ('x',), (None,), (2, 1.0), (2, 1, None), (2, b'1'),
            (2 ** 31,), (2, 2 ** 31), (-2 ** 31 - 1,)]
t('_socket.socket with each argument that is not a C int',
  lambda: [outcome(lambda a=a: made(*a)) for a in NOT_INTS])

t('an unknown family is EAFNOSUPPORT', lambda: outcome(lambda: made(999)))

t('-1 is the default family, type and proto', lambda: made(-1, -1, -1))

t('each socket with its own protocol',
  lambda: [made(2, 1, 0), made(2, 1, 6), made(2, 2, 0), made(2, 2, 17)])

t('a protocol of the other type, or of none',
  lambda: [refused_as(lambda p=p: _socket.socket(2, k, p))
           for k, p in ((1, 17), (2, 6), (1, 999), (2, 999))])

t('a type there is no socket for', lambda: refused_as(lambda: _socket.socket(2, 999)))


# --- repr and names -----------------------------------------------------

def raw_repr():
    s = _socket.socket(_socket.AF_INET, _socket.SOCK_STREAM)
    fd = s.fileno()
    opened = repr(s).replace('fd=%d,' % fd, 'fd=N,')
    s.close()
    return [opened, repr(s)]


t('repr of a _socket.socket, open and closed', raw_repr)


class Sub(_socket.socket):
    pass


def names():
    return [(_socket.socket.__name__, _socket.socket.__qualname__,
             _socket.socket.__module__),
            (socket.socket.__name__, socket.socket.__qualname__,
             socket.socket.__module__),
            (Sub.__name__, Sub.__module__ == __name__)]


t('the names of _socket.socket, socket.socket and a subclass', names)


def socket_repr():
    with socket.socket() as s:
        return repr(s).startswith('<socket.socket fd=%d, ' % s.fileno())


t('a socket.socket prints as socket.socket', socket_repr)


def pickle_each_protocol():
    with socket.socket() as s:
        return [outcome(lambda p=p: pickle.dumps(s, p))
                for p in range(pickle.HIGHEST_PROTOCOL + 1)]


t('pickling a socket, at each protocol', pickle_each_protocol)


# --- services -----------------------------------------------------------

t('getservbyname with each argument that is not a str',
  lambda: [outcome(lambda a=a: socket.getservbyname(*a))
           for a in ((b'http',), ('http', None), ('http', b'tcp'), (None,),
                     (1,))])

t('getservbyname of a number',
  lambda: [outcome(lambda n=n: socket.getservbyname(n))
           for n in ('80', ' 80', '+80', '0', '-1', '0x50')])

t('getservbyname of a name with a NUL',
  lambda: outcome(lambda: socket.getservbyname('ht\0tp')))

t('getservbyport with each port that is not one',
  lambda: [outcome(lambda a=a: socket.getservbyport(*a))
           for a in ((-1,), (65536,), (2 ** 31,), (2.5,), ('80',),
                     (80, None), (80, b'tcp'))])

t('getservbyport of a port with no service',
  lambda: outcome(lambda: socket.getservbyport(0)))


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    '-1 is the default family, type and proto': '(2, 1, 0)',
    '_socket.socket with each argument that is not a C int': '["TypeError: \'float\' object cannot be interpreted as an integer", "TypeError: \'str\' object cannot be interpreted as an integer", "TypeError: \'NoneType\' object cannot be interpreted as an integer", "TypeError: \'float\' object cannot be interpreted as an integer", "TypeError: \'NoneType\' object cannot be interpreted as an integer", "TypeError: \'bytes\' object cannot be interpreted as an integer", \'OverflowError: Python int too large to convert to C int\', \'OverflowError: Python int too large to convert to C int\', \'OverflowError: Python int too large to convert to C int\']',
    'a protocol of the other type, or of none': "['OSError', 'OSError', 'OSError', 'OSError']",
    'a socket.socket prints as socket.socket': 'True',
    'a type there is no socket for': "'OSError'",
    'an unknown family is EAFNOSUPPORT': "'OSError EAFNOSUPPORT'",
    'each socket with its own protocol': '[(2, 1, 0), (2, 1, 6), (2, 2, 0), (2, 2, 17)]',
    'getservbyname of a name with a NUL': "'ValueError: embedded null character'",
    'getservbyname of a number': "['OSError: service/proto not found', 'OSError: service/proto not found', 'OSError: service/proto not found', 'OSError: service/proto not found', 'OSError: service/proto not found', 'OSError: service/proto not found']",
    'getservbyname with each argument that is not a str': "['TypeError: getservbyname() argument 1 must be str, not bytes', 'TypeError: getservbyname() argument 2 must be str, not None', 'TypeError: getservbyname() argument 2 must be str, not bytes', 'TypeError: getservbyname() argument 1 must be str, not None', 'TypeError: getservbyname() argument 1 must be str, not int']",
    'getservbyport of a port with no service': "'OSError: port/proto not found'",
    'getservbyport with each port that is not one': '[\'OverflowError: getservbyport: port must be 0-65535.\', \'OverflowError: getservbyport: port must be 0-65535.\', \'OverflowError: signed integer is greater than maximum\', "TypeError: \'float\' object cannot be interpreted as an integer", "TypeError: \'str\' object cannot be interpreted as an integer", \'TypeError: getservbyport() argument 2 must be str, not None\', \'TypeError: getservbyport() argument 2 must be str, not bytes\']',
    'pickling a socket, at each protocol': '["TypeError: \'socket\' object cannot be interpreted as an integer", "TypeError: \'socket\' object cannot be interpreted as an integer", "TypeError: cannot pickle \'socket\' object", "TypeError: cannot pickle \'socket\' object", "TypeError: cannot pickle \'socket\' object", "TypeError: cannot pickle \'socket\' object"]',
    'repr of a _socket.socket, open and closed': "['<socket object, fd=N, family=2, type=1, proto=0>', '<socket object, fd=-1, family=2, type=1, proto=0>']",
    'the names of _socket.socket, socket.socket and a subclass': "[('socket', 'socket', '_socket'), ('socket', 'socket', 'socket'), ('Sub', True)]",
}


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

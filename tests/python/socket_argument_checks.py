"""socket's arguments are converted and refused as CPython converts and
refuses them.

Grail's _socket is a Smalltalk module over GemStone's GsSocket, and most of
these values went to GsSocket unchecked.  What GsSocket does with one it
cannot use is signal a Smalltalk error, which no Python handler catches, not
even ``except BaseException'': bind() to port 70000, listen(-1), htonl(2.5),
settimeout('spam') and a sendto() the OS refused each ended the program.  Or
it used part of the value: htonl(1 << 32) was 0, inet_aton('0.0.0.') was an
address, and sendto() sent a str.  test_socket's GeneralModuleTests check
most of these (testNtoH, testNtoHErrors, testIPv4toString,
test_getsockaddrarg, test_listen_backlog, testDefaultTimeout,
test_getnameinfo, testSendtoErrors).

The C libraries' inet_aton() and inet_pton() differ on a few corners (Darwin
wraps a value over 32 bits where glibc refuses it, and accepts a leading zero
in an inet_pton() part), so those are not pinned here; neither are errno
numbers and gaierror texts, which differ by platform.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
SocketArgumentChecksTestCase asserts is empty.
"""

import decimal
import errno
import fractions
import socket
import sys

r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


def each(thunk, values):
    # One row for several values: the answer or the error, for each.
    out = []
    for v in values:
        try:
            out.append(repr(thunk(v)))
        except Exception as e:
            out.append('%s: %s' % (type(e).__name__, e))
    return out


class Index:
    def __index__(self):
        return 7


# --- byte order ---------------------------------------------------------

BYTE_ORDER_VALUES = [0, 1, 0xffff, 0x10000, 0x7fffffff, 0xffffffff, 1 << 32,
                     1 << 34, 1 << 1000, -1, -(1 << 63), -1 << 1000, True,
                     Index(), 2.5, 'x', None]
for name in ('htonl', 'ntohl', 'htons', 'ntohs'):
    t('%s of each value' % name,
      lambda name=name: each(getattr(socket, name), BYTE_ORDER_VALUES))


def round_trips():
    # testNtoH: each is its own inverse on the low 16 or 32 bits.
    out = []
    for func, size in ((socket.htonl, 32), (socket.ntohl, 32),
                       (socket.htons, 16), (socket.ntohs, 16)):
        mask = (1 << size) - 1
        out.append(all(i & mask == func(func(i & mask)) & mask
                       for i in (0, 1, 0xffff, ~0xffff, 2, 0x01234567,
                                 0x76543210)))
    return out


t('htonl, ntohl, htons and ntohs are their own inverses', round_trips)

# --- IPv4 text ----------------------------------------------------------

ATON = ['1.2.3.4', '0.0.0.0', '255.255.255.255', '127.1', '1.2.3', '0x7f.1',
        '010.0.0.1', '01.2.3.4', '1.2.3.0377', '0xffffffff', '4294967295',
        '1.16777215', '1.2.65535', '1.2.3.4 x', '1.2.3.4\t', '1.2.3.4\n',
        '0.0.0.', '300.0.0.0', 'a.0.0.0', '1.2.3.4.5', '::1', '', ' 1.2.3.4',
        '1.2.65536', '1.16777216', '0x', '08.1.2.3', '1..2.3', '.1.2.3',
        '1.2.3.', '\u0661.2.3.4', '1.2.3.4\xa0', '1.2.3.4\x00', b'1.2.3.4',
        bytearray(b'1.2.3.4'), 7, None]
t('inet_aton of each string', lambda: each(socket.inet_aton, ATON))

PTON = ['1.2.3.4', '0.0.0.0', '255.255.255.255', '255.255.255.256', '0.0.0.',
        '1.2.3', '127.1', '1.2.3.4 ', ' 1.2.3.4', '1.2.3.4.5', 'a.0.0.0',
        '0x7f.0.0.1', '::1', '', '1.2.3.4\x00', b'1.2.3.4', None]
t('inet_pton(AF_INET) of each string',
  lambda: each(lambda a: socket.inet_pton(socket.AF_INET, a), PTON))
t('inet_pton of a family that is not an int',
  lambda: each(lambda f: socket.inet_pton(f, '1.2.3.4'), ['x', 2.0, None]))


def unknown_family_errno():
    try:
        socket.inet_pton(99, '1.2.3.4')
    except OSError as e:
        return type(e).__name__, e.errno == errno.EAFNOSUPPORT


t('inet_pton of an unknown family is EAFNOSUPPORT', unknown_family_errno)

# --- timeouts -----------------------------------------------------------

TIMEOUTS = [None, 0, 3, True, Index(), 0.1, 1 / 3, 1e-10, 2.5e-9, -0.0, 1e9,
            9223372036, 9223372037, -1, -1e-10, 1e300, -1e300,
            float('inf'), float('nan'), 2 ** 64, 'spam', 1j,
            fractions.Fraction(1, 2), decimal.Decimal('1.5')]


def settimeout_each():
    with socket.socket() as s:
        def one(v):
            s.settimeout(v)
            return s.gettimeout()
        return each(one, TIMEOUTS)


t('settimeout, then gettimeout, for each value', settimeout_each)


def default_timeout_each():
    def one(v):
        socket.setdefaulttimeout(v)
        with socket.socket() as s:
            return socket.getdefaulttimeout(), s.gettimeout()
    try:
        return each(one, TIMEOUTS)
    finally:
        socket.setdefaulttimeout(None)


t('setdefaulttimeout, then a new socket, for each value', default_timeout_each)
t('the default timeout is None again', socket.getdefaulttimeout)

# --- addresses ----------------------------------------------------------

ADDRESSES = [('127.0.0.1',), ('127.0.0.1', 1, 2), ('127.0.0.1', 'x'),
             ('127.0.0.1', 2.0), ('127.0.0.1', None), (1, 80), (None, 0),
             ('127.0.0.1', 70000), ('127.0.0.1', -1), ('127.0.0.1', 1 << 40),
             ('127.0.0.1', -(1 << 40)), ['127.0.0.1', 0], '127.0.0.1', None,
             ('127.0.0.1\x00', 0), ('127.0.0.1', 0), (b'127.0.0.1', 0),
             (bytearray(b'127.0.0.1'), 0), ('', 0)]


def bind_each():
    def one(address):
        with socket.socket() as s:
            return s.bind(address)
    return each(one, ADDRESSES)


t('bind to each address', bind_each)

ADDRESSES6 = [['::1', 0], ('::1',), ('::1', 0, 0, 0, 0), ('::1', 70000),
              ('::1', 0, 1 << 20), ('::1', 0, -1), ('::1', 'x'), (5, 0)]


def bind6_each():
    def one(address):
        with socket.socket(socket.AF_INET6) as s:
            return s.bind(address)
    return each(one, ADDRESSES6)


t('bind an AF_INET6 socket to each bad address', bind6_each)


def port_out_of_range():
    out = []
    with socket.socket() as s:
        for call in (s.connect, s.connect_ex):
            out.extend(each(call, [('127.0.0.1', 70000), ('127.0.0.1', -1),
                                   ['127.0.0.1', 80]]))
    return out


t('connect and connect_ex to a port out of range', port_out_of_range)


def address_in_use():
    with socket.socket() as a, socket.socket() as b:
        a.bind(('127.0.0.1', 0))
        a.listen()
        try:
            b.bind(a.getsockname())
        except OSError as e:
            return type(e).__name__, e.errno == errno.EADDRINUSE


t('bind to an address in use is EADDRINUSE', address_in_use)


def closed_socket():
    s = socket.socket()
    s.close()
    try:
        s.listen()
    except OSError as e:
        return type(e).__name__, e.errno == errno.EBADF, str(e)


t('a closed socket is EBADF', closed_socket)

# --- listen -------------------------------------------------------------


def listen_each():
    def one(backlog):
        with socket.socket() as s:
            s.bind(('127.0.0.1', 0))
            return s.listen() if backlog == 'none' else s.listen(backlog)
    return each(one, [0, -1, 5, 'none', Index(), 'x', 2.5, 1 << 40,
                      -(1 << 40)])


t('listen with each backlog', listen_each)

# --- sendto, send and sendall -------------------------------------------


def sendto_each():
    # testSendtoErrors, with a destination that is never sent to.
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        s.bind(('127.0.0.1', 0))
        name = s.getsockname()
        calls = [lambda: s.sendto('\u2620', name),
                 lambda: s.sendto(5j, name),
                 lambda: s.sendto(b'foo', None),
                 lambda: s.sendto('\u2620', 0, name),
                 lambda: s.sendto(5j, 0, name),
                 lambda: s.sendto(b'foo', 0, None),
                 lambda: s.sendto(b'foo', 'bar', name),
                 lambda: s.sendto(b'foo', None, None),
                 lambda: s.sendto(b'foo', 0, ['127.0.0.1', 9]),
                 lambda: s.sendto(b'foo', ('127.0.0.1', 70000)),
                 lambda: s.sendto(b'foo', ('127.0.0.1',))]
        return each(lambda call: call(), calls)


t('sendto with each bad argument', sendto_each)


def sendto_arity():
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        out = []
        for args in ((b'foo',), (b'foo', 0, ('127.0.0.1', 9), 4)):
            try:
                s.sendto(*args)
            except TypeError as e:
                out.append('(%d given)' % len(args) in str(e))
        return out


t('sendto with one or four arguments says how many', sendto_arity)


def sendto_roundtrip():
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as a, \
            socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as b:
        a.bind(('127.0.0.1', 0))
        a.settimeout(5)
        sent = [b.sendto(b'one', a.getsockname()),
                b.sendto(bytearray(b'two'), 0, a.getsockname()),
                b.sendto(memoryview(b'three'), (b'127.0.0.1', a.getsockname()[1]))]
        return sent, [a.recv(16) for _ in sent]


t('sendto bytes, a bytearray and a memoryview', sendto_roundtrip)


def sendto_refused():
    # A send the OS refuses is an OSError with its errno: a broadcast address
    # without SO_BROADCAST is EACCES on Darwin and Linux alike.
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        try:
            s.sendto(b'x', ('255.255.255.255', 9))
        except OSError as e:
            return type(e).__name__, e.errno == errno.EACCES
        return 'sent'


t('sendto that the OS refuses', sendto_refused)


def send_each():
    srv = socket.create_server(('127.0.0.1', 0))
    with srv, socket.create_connection(srv.getsockname()) as c:
        peer, _ = srv.accept()
        with peer:
            out = each(lambda d: c.send(d), ['x', 5j, None])
            out += each(lambda d: c.sendall(d), ['x', 5j, None])
            out += [c.send(bytearray(b'ab')), c.sendall(memoryview(b'cd'))]
            peer.settimeout(5)
            got = b''
            while len(got) < 4:
                got += peer.recv(16)
            return out + [got]


t('send and sendall of each data', send_each)

# --- getnameinfo --------------------------------------------------------

NUMERIC = socket.NI_NUMERICHOST | socket.NI_NUMERICSERV


def getnameinfo_each():
    def one(args):
        return socket.getnameinfo(*args)
    return each(one, [(('127.0.0.1', 80), NUMERIC),
                      (('127.0.0.1', 'x'), NUMERIC),
                      (['127.0.0.1', 80], NUMERIC),
                      (('127.0.0.1',), NUMERIC),
                      (('127.0.0.1', 80, 0, 0, 0), NUMERIC),
                      ((b'127.0.0.1', 80), NUMERIC),
                      (('127.0.0.1', 80, 0), NUMERIC),
                      (('127.0.0.1', 80, 1 << 20), NUMERIC),
                      (('127.0.0.1', 80), 'x'),
                      (('127.0.0.1', 80),)])


t('getnameinfo with each argument', getnameinfo_each)


def getnameinfo_names():
    # Only an address: AI_NUMERICHOST, so a name is gaierror, never looked up.
    out = []
    for host in ('mail.python.org', 'localhost'):
        try:
            socket.getnameinfo((host, 0), 0)
        except socket.gaierror as e:
            out.append(type(e).__name__)
    return out


t('getnameinfo of a host name', getnameinfo_names)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'a closed socket is EBADF': "('OSError', True, '[Errno 9] Bad file descriptor')",
    'bind an AF_INET6 socket to each bad address': '[\'TypeError: bind(): AF_INET6 address must be tuple, not list\', \'TypeError: AF_INET6 address must be a tuple (host, port[, flowinfo[, scopeid]])\', \'TypeError: AF_INET6 address must be a tuple (host, port[, flowinfo[, scopeid]])\', \'OverflowError: bind(): port must be 0-65535.\', \'OverflowError: bind(): flowinfo must be 0-1048575.\', \'OverflowError: bind(): flowinfo must be 0-1048575.\', "TypeError: \'str\' object cannot be interpreted as an integer", \'TypeError: str, bytes or bytearray expected, not int\']',
    'bind to an address in use is EADDRINUSE': "('OSError', True)",
    'bind to each address': '[\'TypeError: AF_INET address must be a pair (host, port)\', \'TypeError: AF_INET address must be a pair (host, port)\', "TypeError: \'str\' object cannot be interpreted as an integer", "TypeError: \'float\' object cannot be interpreted as an integer", "TypeError: \'NoneType\' object cannot be interpreted as an integer", \'TypeError: str, bytes or bytearray expected, not int\', \'TypeError: str, bytes or bytearray expected, not NoneType\', \'OverflowError: bind(): port must be 0-65535.\', \'OverflowError: bind(): port must be 0-65535.\', \'OverflowError: bind(): port must be 0-65535.\', \'OverflowError: bind(): port must be 0-65535.\', \'TypeError: bind(): AF_INET address must be tuple, not list\', \'TypeError: bind(): AF_INET address must be tuple, not str\', \'TypeError: bind(): AF_INET address must be tuple, not NoneType\', \'TypeError: host name must not contain null character\', \'None\', \'None\', \'None\', \'None\']',
    'connect and connect_ex to a port out of range': "['OverflowError: connect(): port must be 0-65535.', 'OverflowError: connect(): port must be 0-65535.', 'TypeError: connect(): AF_INET address must be tuple, not list', 'OverflowError: connect_ex(): port must be 0-65535.', 'OverflowError: connect_ex(): port must be 0-65535.', 'TypeError: connect_ex(): AF_INET address must be tuple, not list']",
    'getnameinfo of a host name': "['gaierror', 'gaierror']",
    'getnameinfo with each argument': '["(\'127.0.0.1\', \'80\')", "TypeError: \'str\' object cannot be interpreted as an integer", \'TypeError: getnameinfo() argument 1 must be a tuple\', \'TypeError: getnameinfo(): illegal sockaddr argument\', \'TypeError: getnameinfo(): illegal sockaddr argument\', \'TypeError: getnameinfo(): illegal sockaddr argument\', \'OSError: IPv4 sockaddr must be 2 tuple\', \'OverflowError: getnameinfo(): flowinfo must be 0-1048575.\', "TypeError: \'str\' object cannot be interpreted as an integer", \'TypeError: getnameinfo() takes exactly 2 arguments (1 given)\']',
    'htonl of each value': '[\'0\', \'16777216\', \'4294901760\', \'256\', \'4294967167\', \'4294967295\', \'OverflowError: Python int too large for C uint32_t\', \'OverflowError: Python int too large for C uint32_t\', \'OverflowError: Python int too large for C uint32_t\', \'ValueError: Cannot convert negative int\', \'ValueError: Cannot convert negative int\', \'ValueError: Cannot convert negative int\', \'16777216\', \'117440512\', "TypeError: \'float\' object cannot be interpreted as an integer", "TypeError: \'str\' object cannot be interpreted as an integer", "TypeError: \'NoneType\' object cannot be interpreted as an integer"]',
    'htonl, ntohl, htons and ntohs are their own inverses': '[True, True, True, True]',
    'htons of each value': '[\'0\', \'256\', \'65535\', \'OverflowError: Python int too large for C uint16_t\', \'OverflowError: Python int too large for C uint16_t\', \'OverflowError: Python int too large for C uint16_t\', \'OverflowError: Python int too large for C uint16_t\', \'OverflowError: Python int too large for C uint16_t\', \'OverflowError: Python int too large for C uint16_t\', \'ValueError: Cannot convert negative int\', \'ValueError: Cannot convert negative int\', \'ValueError: Cannot convert negative int\', \'256\', \'1792\', "TypeError: \'float\' object cannot be interpreted as an integer", "TypeError: \'str\' object cannot be interpreted as an integer", "TypeError: \'NoneType\' object cannot be interpreted as an integer"]',
    'inet_aton of each string': '["b\'\\\\x01\\\\x02\\\\x03\\\\x04\'", "b\'\\\\x00\\\\x00\\\\x00\\\\x00\'", "b\'\\\\xff\\\\xff\\\\xff\\\\xff\'", "b\'\\\\x7f\\\\x00\\\\x00\\\\x01\'", "b\'\\\\x01\\\\x02\\\\x00\\\\x03\'", "b\'\\\\x7f\\\\x00\\\\x00\\\\x01\'", "b\'\\\\x08\\\\x00\\\\x00\\\\x01\'", "b\'\\\\x01\\\\x02\\\\x03\\\\x04\'", "b\'\\\\x01\\\\x02\\\\x03\\\\xff\'", "b\'\\\\xff\\\\xff\\\\xff\\\\xff\'", "b\'\\\\xff\\\\xff\\\\xff\\\\xff\'", "b\'\\\\x01\\\\xff\\\\xff\\\\xff\'", "b\'\\\\x01\\\\x02\\\\xff\\\\xff\'", "b\'\\\\x01\\\\x02\\\\x03\\\\x04\'", "b\'\\\\x01\\\\x02\\\\x03\\\\x04\'", "b\'\\\\x01\\\\x02\\\\x03\\\\x04\'", \'OSError: illegal IP address string passed to inet_aton\', \'OSError: illegal IP address string passed to inet_aton\', \'OSError: illegal IP address string passed to inet_aton\', \'OSError: illegal IP address string passed to inet_aton\', \'OSError: illegal IP address string passed to inet_aton\', \'OSError: illegal IP address string passed to inet_aton\', \'OSError: illegal IP address string passed to inet_aton\', \'OSError: illegal IP address string passed to inet_aton\', \'OSError: illegal IP address string passed to inet_aton\', \'OSError: illegal IP address string passed to inet_aton\', \'OSError: illegal IP address string passed to inet_aton\', \'OSError: illegal IP address string passed to inet_aton\', \'OSError: illegal IP address string passed to inet_aton\', \'OSError: illegal IP address string passed to inet_aton\', \'OSError: illegal IP address string passed to inet_aton\', \'OSError: illegal IP address string passed to inet_aton\', \'ValueError: embedded null character\', \'TypeError: inet_aton() argument must be str, not bytes\', \'TypeError: inet_aton() argument must be str, not bytearray\', \'TypeError: inet_aton() argument must be str, not int\', \'TypeError: inet_aton() argument must be str, not None\']',
    'inet_pton of a family that is not an int': '["TypeError: \'str\' object cannot be interpreted as an integer", "TypeError: \'float\' object cannot be interpreted as an integer", "TypeError: \'NoneType\' object cannot be interpreted as an integer"]',
    'inet_pton of an unknown family is EAFNOSUPPORT': "('OSError', True)",
    'inet_pton(AF_INET) of each string': '["b\'\\\\x01\\\\x02\\\\x03\\\\x04\'", "b\'\\\\x00\\\\x00\\\\x00\\\\x00\'", "b\'\\\\xff\\\\xff\\\\xff\\\\xff\'", \'OSError: illegal IP address string passed to inet_pton\', \'OSError: illegal IP address string passed to inet_pton\', \'OSError: illegal IP address string passed to inet_pton\', \'OSError: illegal IP address string passed to inet_pton\', \'OSError: illegal IP address string passed to inet_pton\', \'OSError: illegal IP address string passed to inet_pton\', \'OSError: illegal IP address string passed to inet_pton\', \'OSError: illegal IP address string passed to inet_pton\', \'OSError: illegal IP address string passed to inet_pton\', \'OSError: illegal IP address string passed to inet_pton\', \'OSError: illegal IP address string passed to inet_pton\', \'ValueError: embedded null character\', \'TypeError: inet_pton() argument 2 must be str, not bytes\', \'TypeError: inet_pton() argument 2 must be str, not None\']',
    'listen with each backlog': '[\'None\', \'None\', \'None\', \'None\', \'None\', "TypeError: \'str\' object cannot be interpreted as an integer", "TypeError: \'float\' object cannot be interpreted as an integer", \'OverflowError: signed integer is greater than maximum\', \'OverflowError: signed integer is less than minimum\']',
    'ntohl of each value': '[\'0\', \'16777216\', \'4294901760\', \'256\', \'4294967167\', \'4294967295\', \'OverflowError: Python int too large for C uint32_t\', \'OverflowError: Python int too large for C uint32_t\', \'OverflowError: Python int too large for C uint32_t\', \'ValueError: Cannot convert negative int\', \'ValueError: Cannot convert negative int\', \'ValueError: Cannot convert negative int\', \'16777216\', \'117440512\', "TypeError: \'float\' object cannot be interpreted as an integer", "TypeError: \'str\' object cannot be interpreted as an integer", "TypeError: \'NoneType\' object cannot be interpreted as an integer"]',
    'ntohs of each value': '[\'0\', \'256\', \'65535\', \'OverflowError: Python int too large for C uint16_t\', \'OverflowError: Python int too large for C uint16_t\', \'OverflowError: Python int too large for C uint16_t\', \'OverflowError: Python int too large for C uint16_t\', \'OverflowError: Python int too large for C uint16_t\', \'OverflowError: Python int too large for C uint16_t\', \'ValueError: Cannot convert negative int\', \'ValueError: Cannot convert negative int\', \'ValueError: Cannot convert negative int\', \'256\', \'1792\', "TypeError: \'float\' object cannot be interpreted as an integer", "TypeError: \'str\' object cannot be interpreted as an integer", "TypeError: \'NoneType\' object cannot be interpreted as an integer"]',
    'send and sendall of each data': '["TypeError: a bytes-like object is required, not \'str\'", "TypeError: a bytes-like object is required, not \'complex\'", "TypeError: a bytes-like object is required, not \'NoneType\'", "TypeError: a bytes-like object is required, not \'str\'", "TypeError: a bytes-like object is required, not \'complex\'", "TypeError: a bytes-like object is required, not \'NoneType\'", 2, None, b\'abcd\']',
    'sendto bytes, a bytearray and a memoryview': "([3, 3, 5], [b'one', b'two', b'three'])",
    'sendto that the OS refuses': "('PermissionError', True)",
    'sendto with each bad argument': '["TypeError: a bytes-like object is required, not \'str\'", "TypeError: a bytes-like object is required, not \'complex\'", \'TypeError: sendto(): AF_INET address must be tuple, not NoneType\', "TypeError: a bytes-like object is required, not \'str\'", "TypeError: a bytes-like object is required, not \'complex\'", \'TypeError: sendto(): AF_INET address must be tuple, not NoneType\', "TypeError: \'str\' object cannot be interpreted as an integer", "TypeError: \'NoneType\' object cannot be interpreted as an integer", \'TypeError: sendto(): AF_INET address must be tuple, not list\', \'OverflowError: sendto(): port must be 0-65535.\', \'TypeError: AF_INET address must be a pair (host, port)\']',
    'sendto with one or four arguments says how many': '[True, True]',
    'setdefaulttimeout, then a new socket, for each value': '[\'(None, None)\', \'(0.0, 0.0)\', \'(3.0, 3.0)\', \'(1.0, 1.0)\', \'(7.0, 7.0)\', \'(0.1, 0.1)\', \'(0.333333334, 0.333333334)\', \'(1e-09, 1e-09)\', \'(3e-09, 3e-09)\', \'(0.0, 0.0)\', \'(1000000000.0, 1000000000.0)\', \'(9223372036.0, 9223372036.0)\', \'OverflowError: timestamp out of range for C PyTime_t\', \'ValueError: Timeout value out of range\', \'ValueError: Timeout value out of range\', \'OverflowError: timestamp out of range for C PyTime_t\', \'OverflowError: timestamp out of range for C PyTime_t\', \'OverflowError: timestamp out of range for C PyTime_t\', \'ValueError: Invalid value NaN (not a number)\', \'OverflowError: timestamp out of range for C PyTime_t\', "TypeError: \'str\' object cannot be interpreted as an integer or float", "TypeError: \'complex\' object cannot be interpreted as an integer or float", "TypeError: \'fractions.Fraction\' object cannot be interpreted as an integer or float", "TypeError: \'decimal.Decimal\' object cannot be interpreted as an integer or float"]',
    'settimeout, then gettimeout, for each value': '[\'None\', \'0.0\', \'3.0\', \'1.0\', \'7.0\', \'0.1\', \'0.333333334\', \'1e-09\', \'3e-09\', \'0.0\', \'1000000000.0\', \'9223372036.0\', \'OverflowError: timestamp out of range for C PyTime_t\', \'ValueError: Timeout value out of range\', \'ValueError: Timeout value out of range\', \'OverflowError: timestamp out of range for C PyTime_t\', \'OverflowError: timestamp out of range for C PyTime_t\', \'OverflowError: timestamp out of range for C PyTime_t\', \'ValueError: Invalid value NaN (not a number)\', \'OverflowError: timestamp out of range for C PyTime_t\', "TypeError: \'str\' object cannot be interpreted as an integer or float", "TypeError: \'complex\' object cannot be interpreted as an integer or float", "TypeError: \'fractions.Fraction\' object cannot be interpreted as an integer or float", "TypeError: \'decimal.Decimal\' object cannot be interpreted as an integer or float"]',
    'the default timeout is None again': 'None',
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

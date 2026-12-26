"""Fixture: the ``_socket'' primitive layer, over GemStone's GsSocket.

CPython splits sockets in two -- ``_socket'' (C, raw syscalls) and ``socket.py''
(pure Python on top).  Grail's older ``socket'' module collapsed both into one
Smalltalk module and covered only the TCP/IPv4 subset the werkzeug dev server
needs.  ``_socket'' restores the real split, so that CPython's own socket.py can
eventually run unmodified: its whole coupling to C is ``import _socket'' plus
``from _socket import *''.

THIS FIXTURE RUNS UNDER REAL CPYTHON TOO, which is the point -- every check
below is a claim about what CPython's _socket does, measured rather than
asserted from Grail.  So it pins only behaviour the two genuinely share.

Deliberately NOT checked here, because CPython and Grail correctly differ:

  AF_UNIX                  GsSocket has no Unix-domain sockets, so Grail's
                           _socket has none, as on a platform without them;
                           socket(1, ...) raises OSError.
  sendmsg ancillary data   GsSocket has no sendmsg() to carry it; the data
                           alone is a gather write, compared with CPython in
                           socket_sendmsg_recvmsg.py.
  inet_pton(AF_INET6, ..)  no IPv6 literal parser is exposed.
  has_ipv6                 False in Grail: GemStone carries ::1 as 127.0.0.1,
                           so IPv6 code paths would see IPv4 addresses (#2752).

Those raise a clear OSError in Grail rather than returning something wrong; the
Smalltalk test case is where that refusal is pinned, since it is Grail-specific.

``accept_fd_roundtrip'' is the subtle one.  CPython's socket.accept() is

    fd, addr = self._accept()
    sock = socket(self.family, self.type, self.proto, fileno=fd)

so an accepted connection makes a round trip through a bare integer fd.  Grail
cannot lean on GsSocket's fromFileHandle: for that -- it is documented for
descriptors inherited from a fork or made by non-GemStone C code, not for
re-adopting one GemStone itself created -- so _socket keeps a session-local
fd -> GsSocket map instead.  This check is what proves that path works.
"""

import os
import sys

import _socket


def tcp_roundtrip():
    """bind/listen/connect/_accept/sendall/recv over loopback."""
    srv = _socket.socket(_socket.AF_INET, _socket.SOCK_STREAM)
    srv.setsockopt(_socket.SOL_SOCKET, _socket.SO_REUSEADDR, 1)
    srv.bind(('127.0.0.1', 0))
    port = srv.getsockname()[1]
    srv.listen(5)

    cli = _socket.socket(_socket.AF_INET, _socket.SOCK_STREAM)
    cli.connect(('127.0.0.1', port))
    fd, addr = srv._accept()
    conn = _socket.socket(fileno=fd)

    cli.sendall(b'hello grail')
    got = conn.recv(64)
    conn.sendall(b'pong')
    back = cli.recv(64)

    out = [got.decode(), back.decode(), addr[0], cli.getpeername()[1] == port]
    for s in (conn, cli, srv):
        s.close()
    return out


def accept_fd_roundtrip():
    """The accepted fd must rebuild into a working socket."""
    srv = _socket.socket(_socket.AF_INET, _socket.SOCK_STREAM)
    srv.bind(('127.0.0.1', 0))
    port = srv.getsockname()[1]
    srv.listen(1)
    cli = _socket.socket(_socket.AF_INET, _socket.SOCK_STREAM)
    cli.connect(('127.0.0.1', port))
    fd, _addr = srv._accept()
    conn = _socket.socket(fileno=fd)
    same = conn.fileno() == fd
    cli.sendall(b'via-fd')
    got = conn.recv(16).decode()
    for s in (conn, cli, srv):
        s.close()
    return [same, got]


def recv_into_buffer():
    srv = _socket.socket(_socket.AF_INET, _socket.SOCK_STREAM)
    srv.bind(('127.0.0.1', 0))
    port = srv.getsockname()[1]
    srv.listen(1)
    cli = _socket.socket(_socket.AF_INET, _socket.SOCK_STREAM)
    cli.connect(('127.0.0.1', port))
    fd, _addr = srv._accept()
    conn = _socket.socket(fileno=fd)
    cli.sendall(b'abcdef')
    buf = bytearray(6)
    n = conn.recv_into(buf)
    for s in (conn, cli, srv):
        s.close()
    return [n, bytes(buf).decode()]


def shutdown_gives_eof():
    """SHUT_WR on one end must show up as EOF (b'') on the other."""
    srv = _socket.socket(_socket.AF_INET, _socket.SOCK_STREAM)
    srv.bind(('127.0.0.1', 0))
    port = srv.getsockname()[1]
    srv.listen(1)
    cli = _socket.socket(_socket.AF_INET, _socket.SOCK_STREAM)
    cli.connect(('127.0.0.1', port))
    fd, _addr = srv._accept()
    conn = _socket.socket(fileno=fd)
    conn.shutdown(_socket.SHUT_WR)
    eof = cli.recv(16)
    for s in (conn, cli, srv):
        s.close()
    return [eof.decode(), cli.fileno()]


def udp_roundtrip():
    """sendto/recvfrom on a datagram socket."""
    u1 = _socket.socket(_socket.AF_INET, _socket.SOCK_DGRAM)
    u1.bind(('127.0.0.1', 0))
    port = u1.getsockname()[1]
    u2 = _socket.socket(_socket.AF_INET, _socket.SOCK_DGRAM)
    u2.sendto(b'datagram!', ('127.0.0.1', port))
    data, frm = u1.recvfrom(64)
    out = [data.decode(), frm[0]]
    u1.close()
    u2.close()
    return out


def byte_order():
    """htons/htonl: network order from the host's, a swap on little-endian hosts."""
    return [_socket.htons(1), _socket.htonl(1),
            _socket.ntohs(_socket.htons(4660)) == 4660,
            _socket.ntohl(_socket.htonl(305419896)) == 305419896]


def inet_v4_conversions():
    return [list(_socket.inet_aton('127.0.0.1')),
            _socket.inet_ntoa(b'\x7f\x00\x00\x01'),
            list(_socket.inet_pton(_socket.AF_INET, '10.1.2.3')),
            _socket.inet_ntop(_socket.AF_INET, b'\n\x01\x02\x03')]


def timeout_states():
    """CPython's three states: None blocking, 0 non-blocking, n a timeout."""
    s = _socket.socket(_socket.AF_INET, _socket.SOCK_STREAM)
    out = [s.gettimeout(), s.getblocking()]
    s.settimeout(2.5)
    out += [s.gettimeout(), s.getblocking()]
    s.settimeout(0)
    out += [s.gettimeout(), s.getblocking()]
    s.settimeout(None)
    out += [s.gettimeout(), s.getblocking()]
    s.close()
    return out


def default_timeout():
    before = _socket.getdefaulttimeout()
    _socket.setdefaulttimeout(5.0)
    s = _socket.socket(_socket.AF_INET, _socket.SOCK_STREAM)
    inherited = s.gettimeout()
    s.close()
    _socket.setdefaulttimeout(None)
    return [before, inherited, _socket.getdefaulttimeout()]


def sockopt_roundtrip():
    """SO_REUSEADDR must actually reach the OS, not be swallowed."""
    s = _socket.socket(_socket.AF_INET, _socket.SOCK_STREAM)
    s.setsockopt(_socket.SOL_SOCKET, _socket.SO_REUSEADDR, 1)
    on = s.getsockopt(_socket.SOL_SOCKET, _socket.SO_REUSEADDR)
    s.close()
    return on != 0


def identity_attributes():
    """family/type/proto are DATA attributes, not callables."""
    s = _socket.socket(_socket.AF_INET, _socket.SOCK_STREAM)
    out = [s.family == _socket.AF_INET, s.type == _socket.SOCK_STREAM,
           s.proto == 0, s.fileno() > 0]
    s.close()
    out.append(s.fileno())
    return out


def closed_socket_raises():
    s = _socket.socket(_socket.AF_INET, _socket.SOCK_STREAM)
    s.close()
    try:
        s.recv(4)
        return 'no error'
    except OSError:
        return 'OSError'


def refused_connect_raises():
    """A blocking connect nothing listens for raises ConnectionRefusedError,
    with the errno connect_ex answers for the same address.

    Grail raised a bare ``OSError: connect failed: getpeername(15) failed with
    Invalid argument'' -- GemStone's wording for how it found out -- so no
    ``except ConnectionRefusedError'' could catch it, and connect and
    connect_ex disagreed about the same failure."""
    probe = _socket.socket(_socket.AF_INET, _socket.SOCK_STREAM)
    probe.bind(('127.0.0.1', 0))
    addr = probe.getsockname()
    probe.close()                       # bound and closed: nothing listens
    s = _socket.socket(_socket.AF_INET, _socket.SOCK_STREAM)
    try:
        s.connect(addr)
        return ['no error', None]
    except OSError as e:
        raised = type(e).__name__
        code = e.errno
    finally:
        s.close()
    s2 = _socket.socket(_socket.AF_INET, _socket.SOCK_STREAM)
    try:
        answered = s2.connect_ex(addr)
    finally:
        s2.close()
    return [raised, code == answered]


def bad_host_raises_gaierror():
    try:
        _socket.gethostbyname('no-such-host.invalid.example')
        return 'no error'
    except _socket.gaierror:
        return 'gaierror'
    except OSError:
        return 'OSError'


def exception_hierarchy():
    return [_socket.error is OSError,
            issubclass(_socket.gaierror, OSError),
            issubclass(_socket.herror, OSError),
            _socket.timeout is TimeoutError]


def socketpair_roundtrip():
    """socket.socketpair() is a connected stream pair, in each direction.

    CPython's is AF_UNIX on Linux and macOS.  Grail's _socket has no AF_UNIX,
    so its pair is socket.py's loopback fallback, AF_INET, as on a platform
    without Unix-domain sockets; each is the platform's default family.
    """
    import socket
    a, b = socket.socketpair()
    try:
        default = (socket.AF_UNIX if hasattr(_socket, 'AF_UNIX')
                   else socket.AF_INET)
        a.sendall(b'ping')
        got = b.recv(4)
        b.sendall(b'pong')
        back = a.recv(4)
        kind = [a.family == default, b.family == default,
                a.type == socket.SOCK_STREAM, a.proto]
        a.close()
        eof = b.recv(1)
    finally:
        a.close()
        b.close()
    return [got, back, kind, eof]


def localhost_resolves():
    return _socket.gethostbyname('localhost')


def exports_list():
    """os._get_exports_list(_socket) -- obscure, but load-bearing.

    CPython's socket.py calls it at import time
    (``__all__.extend(os._get_exports_list(_socket))'') to republish the
    primitive layer's names, so socket.py cannot be imported without it.
    _socket has no __all__, so this takes the ``every public name'' branch.
    """
    names = list(os._get_exports_list(_socket))
    return ['AF_INET' in names, 'socket' in names, 'gaierror' in names,
            all(not n.startswith('_') for n in names)]


def af_inet6_is_the_platform_value():
    """AF_INET6 is the platform's number, whatever has_ipv6 says: a socket
    reports it as its family, and code compares the two (#2752)."""
    return _socket.AF_INET6 == {'darwin': 30, 'linux': 10}.get(sys.platform)


r = {
    'tcp_roundtrip': tcp_roundtrip(),
    'accept_fd_roundtrip': accept_fd_roundtrip(),
    'recv_into_buffer': recv_into_buffer(),
    'shutdown_gives_eof': shutdown_gives_eof(),
    'udp_roundtrip': udp_roundtrip(),
    'byte_order': byte_order(),
    'inet_v4_conversions': inet_v4_conversions(),
    'timeout_states': timeout_states(),
    'default_timeout': default_timeout(),
    'sockopt_roundtrip': sockopt_roundtrip(),
    'identity_attributes': identity_attributes(),
    'closed_socket_raises': closed_socket_raises(),
    'refused_connect_raises': refused_connect_raises(),
    'bad_host_raises_gaierror': bad_host_raises_gaierror(),
    'exception_hierarchy': exception_hierarchy(),
    'socketpair_roundtrip': socketpair_roundtrip(),
    'localhost_resolves': localhost_resolves(),
    'exports_list': exports_list(),
    'af_inet6_is_the_platform_value': af_inet6_is_the_platform_value(),
}


EXPECTED = {
    'tcp_roundtrip': ['hello grail', 'pong', '127.0.0.1', True],
    'accept_fd_roundtrip': [True, 'via-fd'],
    'recv_into_buffer': [6, 'abcdef'],
    'shutdown_gives_eof': ['', -1],
    'udp_roundtrip': ['datagram!', '127.0.0.1'],
    'byte_order': [256, 16777216, True, True],
    'inet_v4_conversions': [[127, 0, 0, 1], '127.0.0.1', [10, 1, 2, 3], '10.1.2.3'],
    'timeout_states': [None, True, 2.5, True, 0.0, False, None, True],
    'default_timeout': [None, 5.0, None],
    'sockopt_roundtrip': True,
    'identity_attributes': [True, True, True, True, -1],
    'closed_socket_raises': 'OSError',
    'refused_connect_raises': ['ConnectionRefusedError', True],
    'bad_host_raises_gaierror': 'gaierror',
    'exception_hierarchy': [True, True, True, True],
    'socketpair_roundtrip': [b'ping', b'pong', [True, True, True, 0], b''],
    'localhost_resolves': '127.0.0.1',
    'exports_list': [True, True, True, True],
    'af_inet6_is_the_platform_value': True,
}


if __name__ == '__main__':
    for key, expected in EXPECTED.items():
        actual = r[key]
        print('%-5s %-26s -> %r' % ('OK' if actual == expected else 'FAIL',
                                    key, actual))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-5s %-26s is not in EXPECTED' % ('FAIL', extra))

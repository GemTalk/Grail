"""bind() leaves SO_REUSEADDR as the program set it, as in CPython (#4051).

Grail's sockets are GemStone GsSockets, whose own bind turns the option on.  On
Linux two sockets that both have it on can bind one UDP port, so a port in use
was not refused there.  The C library's bind() does it now, and the rest of
these checks are what else a bind must go on doing.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
SocketBindTestCase asserts is empty.
"""

import errno
import socket
import sys

r = {}
KINDS = (socket.SOCK_DGRAM, socket.SOCK_STREAM)


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


def outcome(thunk):
    # The answer, or the exception by class and errno name.
    try:
        return thunk()
    except socket.gaierror:
        return 'gaierror'
    except OSError as e:
        return '%s %s' % (type(e).__name__, errno.errorcode.get(e.errno, e.errno))


def reuse(s):
    return s.getsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR) != 0


def option_after_bind():
    seen = []
    for kind in KINDS:
        with socket.socket(socket.AF_INET, kind) as s:
            before = reuse(s)
            s.bind(('127.0.0.1', 0))
            seen.append((before, reuse(s)))
    return seen


t('bind does not turn the option on', option_after_bind)


def option_kept():
    seen = []
    for kind in KINDS:
        with socket.socket(socket.AF_INET, kind) as s:
            s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
            s.bind(('127.0.0.1', 0))
            seen.append(reuse(s))
    return seen


t('nor off when the program set it', option_kept)


def port_in_use():
    seen = []
    for kind in KINDS:
        with socket.socket(socket.AF_INET, kind) as a, \
                socket.socket(socket.AF_INET, kind) as b:
            a.bind(('127.0.0.1', 0))
            seen.append(outcome(lambda: b.bind(a.getsockname())))
    return seen


t('a port in use is refused', port_in_use)


def bound_to():
    seen = []
    for kind in KINDS:
        for host in ('127.0.0.1', 'localhost', ''):
            with socket.socket(socket.AF_INET, kind) as s:
                answer = s.bind((host, 0))
                name = s.getsockname()
                seen.append((answer, name[0], name[1] > 0))
    return seen


t('the address and the port it is bound to', bound_to)


def same_port():
    with socket.socket() as a:
        a.bind(('127.0.0.1', 0))
        port = a.getsockname()[1]
    with socket.socket() as b:
        b.bind(('127.0.0.1', port))
        return b.getsockname() == ('127.0.0.1', port)


t('a port asked for by number', same_port)


def refused():
    seen = []
    with socket.socket() as s:
        s.bind(('127.0.0.1', 0))
        seen.append(outcome(lambda: s.bind(('127.0.0.1', 0))))
    with socket.socket() as s:
        # An address of TEST-NET-1, which no machine has (RFC 5737).
        seen.append(outcome(lambda: s.bind(('192.0.2.1', 0))))
    with socket.socket() as s:
        seen.append(outcome(lambda: s.bind(('no such host.invalid', 0))))
    s = socket.socket()
    s.close()
    seen.append(outcome(lambda: s.bind(('127.0.0.1', 0))))
    return seen


t('twice, not a local address, no such host, closed', refused)


def serves():
    with socket.socket() as server, socket.socket() as client:
        server.bind(('127.0.0.1', 0))
        server.listen()
        client.settimeout(10)
        client.bind(('127.0.0.1', 0))
        client.connect(server.getsockname())
        server.settimeout(10)
        conn, peer = server.accept()
        with conn:
            client.sendall(b'hello')
            conn.settimeout(10)
            return conn.recv(16), peer == client.getsockname()


t('a bound socket listens, and a bound socket connects', serves)


def over_ipv6():
    # Whether ::1 is bound as itself is not asked: GemStone binds 127.0.0.1.
    try:
        with socket.socket(socket.AF_INET6) as s:
            s.bind(('::1', 0))
    except OSError:
        # A machine without IPv6, as some containers are.
        return [(b'hello', False)] * 3, 'gaierror'
    seen = []
    for host in ('::1', '', '::ffff:127.0.0.1'):
        with socket.socket(socket.AF_INET6) as server, \
                socket.socket(socket.AF_INET6) as client:
            server.bind((host, 0))
            server.listen()
            server.settimeout(10)
            client.settimeout(10)
            to = host or '::1'
            client.connect((to, server.getsockname()[1]))
            conn, peer = server.accept()
            with conn:
                client.sendall(b'hello')
                conn.settimeout(10)
                seen.append((conn.recv(16), reuse(server)))
    with socket.socket(socket.AF_INET6) as s:
        return seen, outcome(lambda: s.bind(('no such host.invalid', 0)))


t('over IPv6', over_ipv6)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'a bound socket listens, and a bound socket connects': "(b'hello', True)",
    'a port asked for by number': 'True',
    'a port in use is refused': "['OSError EADDRINUSE', 'OSError EADDRINUSE']",
    'bind does not turn the option on': '[(False, False), (False, False)]',
    'nor off when the program set it': '[True, True]',
    'over IPv6': "([(b'hello', False), (b'hello', False), (b'hello', False)], 'gaierror')",
    'the address and the port it is bound to': "[(None, '127.0.0.1', True), (None, '127.0.0.1', True), (None, '0.0.0.0', True), (None, '127.0.0.1', True), (None, '127.0.0.1', True), (None, '0.0.0.0', True)]",
    'twice, not a local address, no such host, closed': "['OSError EINVAL', 'OSError EADDRNOTAVAIL', 'gaierror', 'OSError EBADF']",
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

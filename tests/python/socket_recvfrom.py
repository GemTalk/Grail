"""socket.recvfrom and recvfrom_into answer as CPython's do, on a stream
socket and on a datagram socket (#2826).

On a TCP socket recvfrom is recv plus an address of None: at most bufsize
bytes, within the socket's timeout, b'' at EOF.  Grail's went through
GemStone's UDP primitive, which answered every byte waiting whatever bufsize
asked, waited with no timeout, and looped for good at EOF -- test_socket's
testOverFlowRecvFrom hung on Linux.  On a UDP socket a datagram longer than
bufsize is cut to bufsize and the rest discarded, which the primitive did not
do either.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
SocketRecvfromTestCase asserts is empty.
"""

import socket
import sys

MSG = b'abcdefghijklmnopqrstuvwxyz01234'
r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


def wait_readable(s):
    import select
    select.select([s], [], [], 5)


def tcp_pair():
    srv = socket.create_server(('127.0.0.1', 0))
    cli = socket.create_connection(srv.getsockname())
    conn, _ = srv.accept()
    srv.close()
    return cli, conn


# --- TCP ---------------------------------------------------------------------

def tcp_two_chunks():
    cli, conn = tcp_pair()
    try:
        cli.sendall(MSG)
        wait_readable(conn)
        first = conn.recvfrom(len(MSG) - 3)
        second = conn.recvfrom(1024)
        return first, second
    finally:
        cli.close()
        conn.close()


def tcp_eof():
    cli, conn = tcp_pair()
    try:
        cli.sendall(b'xyz')
        cli.close()
        wait_readable(conn)
        return conn.recvfrom(64), conn.recvfrom(64)
    finally:
        conn.close()


def tcp_timeout():
    cli, conn = tcp_pair()
    try:
        conn.settimeout(0.05)
        return conn.recvfrom(64)
    finally:
        cli.close()
        conn.close()


def tcp_nonblocking():
    cli, conn = tcp_pair()
    try:
        conn.setblocking(False)
        try:
            conn.recvfrom(64)
        except BlockingIOError:
            return 'BlockingIOError'
        return 'no error'
    finally:
        cli.close()
        conn.close()


def tcp_into():
    cli, conn = tcp_pair()
    try:
        cli.sendall(b'xyz')
        wait_readable(conn)
        buf = bytearray(10)
        got = conn.recvfrom_into(buf)
        return got, bytes(buf)
    finally:
        cli.close()
        conn.close()


def tcp_into_nbytes():
    cli, conn = tcp_pair()
    try:
        cli.sendall(MSG)
        wait_readable(conn)
        buf = bytearray(10)
        got = conn.recvfrom_into(buf, 4)
        return got, bytes(buf), conn.recv(64)
    finally:
        cli.close()
        conn.close()


def tcp_zero():
    cli, conn = tcp_pair()
    try:
        cli.sendall(b'xyz')
        wait_readable(conn)
        return conn.recvfrom(0), conn.recv(64)
    finally:
        cli.close()
        conn.close()


def tcp_negative():
    cli, conn = tcp_pair()
    try:
        return conn.recvfrom(-1)
    finally:
        cli.close()
        conn.close()


t('TCP recvfrom(28), then recvfrom(1024), of 31 bytes', tcp_two_chunks)
t('TCP recvfrom after the peer closed', tcp_eof)
t('TCP recvfrom under a timeout with nothing to read', tcp_timeout)
t('TCP recvfrom on a non-blocking socket with nothing to read', tcp_nonblocking)
t('TCP recvfrom_into', tcp_into)
t('TCP recvfrom_into with nbytes', tcp_into_nbytes)
t('TCP recvfrom(0)', tcp_zero)
t('TCP recvfrom(-1)', tcp_negative)


# --- UDP ---------------------------------------------------------------------

def udp_pair():
    rx = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    rx.bind(('127.0.0.1', 0))
    tx = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    tx.bind(('127.0.0.1', 0))
    return rx, tx


def udp_truncates():
    rx, tx = udp_pair()
    try:
        tx.sendto(b'abcdefghij', rx.getsockname())
        tx.sendto(b'xyz', rx.getsockname())
        wait_readable(rx)
        data, addr = rx.recvfrom(4)
        wait_readable(rx)
        nxt, _ = rx.recvfrom(64)
        return data, addr == tx.getsockname(), nxt
    finally:
        rx.close()
        tx.close()


def udp_into():
    rx, tx = udp_pair()
    try:
        tx.sendto(b'abcdefghij', rx.getsockname())
        wait_readable(rx)
        buf = bytearray(4)
        n, addr = rx.recvfrom_into(buf)
        return n, bytes(buf), addr == tx.getsockname()
    finally:
        rx.close()
        tx.close()


def udp_zero():
    rx, tx = udp_pair()
    try:
        tx.sendto(b'abcdefghij', rx.getsockname())
        tx.sendto(b'xyz', rx.getsockname())
        wait_readable(rx)
        data, addr = rx.recvfrom(0)
        wait_readable(rx)
        nxt, _ = rx.recvfrom(64)
        return data, addr == tx.getsockname(), nxt
    finally:
        rx.close()
        tx.close()


def udp_timeout():
    rx, tx = udp_pair()
    try:
        rx.settimeout(0.05)
        return rx.recvfrom(64)
    finally:
        rx.close()
        tx.close()


def udp_nonblocking():
    rx, tx = udp_pair()
    try:
        rx.setblocking(False)
        try:
            rx.recvfrom(64)
        except BlockingIOError:
            return 'BlockingIOError'
        return 'no error'
    finally:
        rx.close()
        tx.close()


def udp_negative():
    rx, tx = udp_pair()
    try:
        return rx.recvfrom(-1)
    finally:
        rx.close()
        tx.close()


t('UDP recvfrom(4) of a 10-byte datagram, then the next datagram', udp_truncates)
t('UDP recvfrom_into a 4-byte buffer', udp_into)
t('UDP recvfrom(0) consumes the datagram', udp_zero)
t('UDP recvfrom under a timeout with nothing to read', udp_timeout)
t('UDP recvfrom on a non-blocking socket with nothing to read', udp_nonblocking)
t('UDP recvfrom(-1)', udp_negative)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'TCP recvfrom after the peer closed': "((b'xyz', None), (b'', None))",
    'TCP recvfrom on a non-blocking socket with nothing to read': "'BlockingIOError'",
    'TCP recvfrom under a timeout with nothing to read': 'TimeoutError: timed out',
    'TCP recvfrom(-1)': 'ValueError: negative buffersize in recvfrom',
    'TCP recvfrom(0)': "((b'', None), b'xyz')",
    'TCP recvfrom(28), then recvfrom(1024), of 31 bytes': "((b'abcdefghijklmnopqrstuvwxyz01', None), (b'234', None))",
    'TCP recvfrom_into': "((3, None), b'xyz\\x00\\x00\\x00\\x00\\x00\\x00\\x00')",
    'TCP recvfrom_into with nbytes': "((4, None), b'abcd\\x00\\x00\\x00\\x00\\x00\\x00', b'efghijklmnopqrstuvwxyz01234')",
    'UDP recvfrom on a non-blocking socket with nothing to read': "'BlockingIOError'",
    'UDP recvfrom under a timeout with nothing to read': 'TimeoutError: timed out',
    'UDP recvfrom(-1)': 'ValueError: negative buffersize in recvfrom',
    'UDP recvfrom(0) consumes the datagram': "(b'', True, b'xyz')",
    'UDP recvfrom(4) of a 10-byte datagram, then the next datagram': "(b'abcd', True, b'xyz')",
    'UDP recvfrom_into a 4-byte buffer': "(4, b'abcd', True)",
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

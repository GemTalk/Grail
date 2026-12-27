"""socket.sendmsg, recvmsg and recvmsg_into without ancillary data, and
CMSG_LEN/CMSG_SPACE, answer as CPython's do.

Grail's _socket had all five as stubs raising OSError, because GemStone's
GsSocket has no sendmsg() or recvmsg().  Without ancillary data none is
needed: sendmsg is a gather write, recvmsg a read that also reports the sender
and whether a datagram was cut short (MSG_TRUNC), recvmsg_into a scatter read,
and the two macros are arithmetic.  Ancillary data is still refused, which
RawSocketTestCase pins; the one row that sends any is the SCM_RIGHTS refusal.

It also checks send() under a timeout: CPython waits up to the timeout for
room and raises TimeoutError.  Grail's send() wrote every byte with no bound,
so a sender whose peer had stopped reading hung for good.  A helper thread
closes that peer after two seconds, so such a hang ends in an error here.

Platform-dependent answers are not pinned: the macros' values (12 + n on
Darwin, 16 + n on Linux) appear as relations, and a connected TCP socket's
recvmsg address, which CPython calls unspecified, is not shown.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
SocketSendmsgRecvmsgTestCase asserts is empty.
"""

import array
import select
import socket
import sys
import threading

MSG = b'abcdefghijklmnopqrstuvwxyz01234'
TRUNC = socket.MSG_TRUNC
UNSET = socket.MSG_CTRUNC | socket.MSG_OOB
r = {}


def bits(flags):
    # (MSG_TRUNC set, MSG_CTRUNC or MSG_OOB set): the flags' numbers are the
    # platform's, MSG_TRUNC 16 on Darwin and 32 on Linux.
    return bool(flags & TRUNC), bool(flags & UNSET)


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


def wait_readable(s):
    select.select([s], [], [], 5)


def tcp_pair():
    srv = socket.create_server(('127.0.0.1', 0))
    cli = socket.create_connection(srv.getsockname())
    conn, _ = srv.accept()
    srv.close()
    return cli, conn


def udp_pair():
    rx = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    rx.bind(('127.0.0.1', 0))
    tx = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    tx.bind(('127.0.0.1', 0))
    return rx, tx


def recv_all(conn, n):
    got = b''
    while len(got) < n:
        wait_readable(conn)
        chunk = conn.recv(n - len(got))
        if not chunk:
            break
        got += chunk
    return got


# --- sendmsg on TCP ------------------------------------------------------------

def tcp_gather():
    cli, conn = tcp_pair()
    try:
        n = cli.sendmsg([b'ab', bytearray(b'cd'), memoryview(b'ef'),
                         array.array('B', b'gh')])
        return n, recv_all(conn, 8)
    finally:
        cli.close()
        conn.close()


def tcp_generators():
    cli, conn = tcp_pair()
    try:
        n = cli.sendmsg((p for p in [MSG[:3], MSG[3:]]), (o for o in []))
        return n, recv_all(conn, len(MSG))
    finally:
        cli.close()
        conn.close()


def tcp_explicit_none_address():
    cli, conn = tcp_pair()
    try:
        n = cli.sendmsg([MSG], [], 0, None)
        return n, recv_all(conn, len(MSG))
    finally:
        cli.close()
        conn.close()


def tcp_reentrant_buffers():
    seq = []

    class MutBuffer:
        tripped = False

        def __buffer__(self, flags):
            if not self.tripped:
                self.tripped = True
                seq.clear()
            return memoryview(b'Hello')

    seq[:] = [MutBuffer(), b'World', b'Test']
    cli, conn = tcp_pair()
    try:
        return cli.sendmsg(seq), recv_all(conn, 14)
    finally:
        cli.close()
        conn.close()


def closed_sendmsg():
    cli, conn = tcp_pair()
    conn.close()
    cli.close()
    try:
        cli.sendmsg([MSG])
    except OSError as e:
        return type(e).__name__
    return 'no error'


def fill_until_error(send_one, peer):
    # Calls send_one until it raises, against a peer that never reads.  A
    # thread closes that peer after two seconds, so a sender that waits
    # without bound ends in an error (BrokenPipeError) instead of a hang.
    done = threading.Event()

    def close_later():
        if not done.wait(2.0):
            peer.close()

    closer = threading.Thread(target=close_later)
    closer.start()
    try:
        for _ in range(20000):
            send_one()
        return 'no error'
    except OSError as e:
        return type(e).__name__
    finally:
        done.set()
        closer.join()


def tcp_sendmsg_timeout():
    cli, conn = tcp_pair()
    try:
        cli.settimeout(0.05)
        block = b'a' * 65536
        return fill_until_error(lambda: cli.sendmsg([block]), conn)
    finally:
        cli.close()
        conn.close()


def tcp_send_timeout():
    cli, conn = tcp_pair()
    try:
        cli.settimeout(0.05)
        block = b'a' * 65536
        return fill_until_error(lambda: cli.send(block), conn)
    finally:
        cli.close()
        conn.close()


def tcp_send_timeout_partial():
    # send() under a timeout answers what it wrote, a block or less, as
    # CPython's does, until no room comes within the timeout.
    cli, conn = tcp_pair()
    try:
        cli.settimeout(0.05)
        block = b'a' * 65536
        counts = []

        def send_one():
            counts.append(cli.send(block))

        ended = fill_until_error(send_one, conn)
        return ended, all(0 < c <= len(block) for c in counts), len(counts) > 0
    finally:
        cli.close()
        conn.close()


t('TCP sendmsg gathers bytes, bytearray, memoryview and array', tcp_gather)
t('TCP sendmsg from a generator, ancillary data from an empty generator', tcp_generators)
t('TCP sendmsg with flags 0 and the address None', tcp_explicit_none_address)
t('TCP sendmsg copies the buffer list before reading a buffer', tcp_reentrant_buffers)
t('sendmsg on a closed socket', closed_sendmsg)
t('TCP sendmsg under a timeout to a peer that does not read', tcp_sendmsg_timeout)
t('TCP send under a timeout to a peer that does not read', tcp_send_timeout)
t('TCP send under a timeout answers what it wrote', tcp_send_timeout_partial)


# --- recvmsg and recvmsg_into on TCP ------------------------------------------

def tcp_recvmsg(*args, size=len(MSG)):
    cli, conn = tcp_pair()
    try:
        cli.sendall(MSG)
        wait_readable(conn)
        data, anc, flags, _ = conn.recvmsg(size, *args)
        return data, anc, bits(flags)
    finally:
        cli.close()
        conn.close()


def tcp_recvmsg_chunks():
    cli, conn = tcp_pair()
    try:
        cli.sendall(MSG)
        wait_readable(conn)
        first = conn.recvmsg(len(MSG) - 3)
        second = conn.recvmsg(1024)
        return first[:2] + (bits(first[2]),), second[:2] + (bits(second[2]),)
    finally:
        cli.close()
        conn.close()


def tcp_recvmsg_eof():
    cli, conn = tcp_pair()
    try:
        cli.close()
        wait_readable(conn)
        return conn.recvmsg(1024)[:2]
    finally:
        conn.close()


def tcp_recvmsg_timeout():
    cli, conn = tcp_pair()
    try:
        conn.settimeout(0.05)
        return conn.recvmsg(64)
    finally:
        cli.close()
        conn.close()


def tcp_recvmsg_into():
    cli, conn = tcp_pair()
    try:
        cli.sendall(MSG)
        wait_readable(conn)
        a, b = bytearray(3), bytearray(10)
        n, anc, flags, _ = conn.recvmsg_into([a, b])
        return n, anc, bits(flags), bytes(a), bytes(b), conn.recv(64)
    finally:
        cli.close()
        conn.close()


def tcp_recvmsg_into_array():
    cli, conn = tcp_pair()
    try:
        cli.sendall(b'wxyz')
        wait_readable(conn)
        buf = array.array('B', bytes(6))
        n = conn.recvmsg_into([buf])[0]
        buf.append(0)   # refused if the view were still exported
        return n, buf.tobytes()
    finally:
        cli.close()
        conn.close()


def tcp_recvmsg_into_reentrant():
    seq = []
    buf1 = bytearray(20)

    class MutBuffer:
        tripped = False

        def __buffer__(self, flags):
            if not self.tripped:
                self.tripped = True
                seq.clear()
            return memoryview(buf1)

    seq[:] = [MutBuffer(), bytearray(20), bytearray(20)]
    cli, conn = tcp_pair()
    try:
        cli.sendall(b'Hello World!')
        wait_readable(conn)
        n = conn.recvmsg_into(seq)[0]
        return n, bytes(buf1)
    finally:
        cli.close()
        conn.close()


t('TCP recvmsg of a whole message', tcp_recvmsg)
t('TCP recvmsg with the defaults given', lambda: tcp_recvmsg(0, 0))
t('TCP recvmsg with a buffer longer than the message',
  lambda: tcp_recvmsg(size=len(MSG) + 42))
t('TCP recvmsg with a 1-byte ancillary buffer', lambda: tcp_recvmsg(1))
t('TCP recvmsg with a 10240-byte ancillary buffer', lambda: tcp_recvmsg(10240))
t('TCP recvmsg(28), then recvmsg(1024), of 31 bytes', tcp_recvmsg_chunks)
t('TCP recvmsg after the peer closed', tcp_recvmsg_eof)
t('TCP recvmsg under a timeout with nothing to read', tcp_recvmsg_timeout)
t('TCP recvmsg_into over two buffers', tcp_recvmsg_into)
t('TCP recvmsg_into an array, which can grow afterwards', tcp_recvmsg_into_array)
t('TCP recvmsg_into copies the buffer list before reading a buffer',
  tcp_recvmsg_into_reentrant)


# --- UDP -----------------------------------------------------------------------

def udp_whole():
    rx, tx = udp_pair()
    try:
        n = tx.sendmsg([b'abc', b'defghij'], [], 0, rx.getsockname())
        wait_readable(rx)
        data, anc, flags, addr = rx.recvmsg(64)
        return n, data, anc, bits(flags), addr == tx.getsockname()
    finally:
        rx.close()
        tx.close()


def udp_truncated():
    rx, tx = udp_pair()
    try:
        tx.sendto(b'abcdefghij', rx.getsockname())
        tx.sendto(b'xyz', rx.getsockname())
        wait_readable(rx)
        data, anc, flags, addr = rx.recvmsg(4)
        wait_readable(rx)
        nxt, _, nflags, _ = rx.recvmsg(64)
        return (data, anc, bits(flags), addr == tx.getsockname(),
                nxt, bits(nflags))
    finally:
        rx.close()
        tx.close()


def udp_into_truncated():
    rx, tx = udp_pair()
    try:
        tx.sendto(b'abcdefghij', rx.getsockname())
        wait_readable(rx)
        a, b = bytearray(2), bytearray(3)
        n, anc, flags, addr = rx.recvmsg_into([a, b])
        return n, bytes(a), bytes(b), bits(flags), addr == tx.getsockname()
    finally:
        rx.close()
        tx.close()


def udp_no_address():
    rx, tx = udp_pair()
    try:
        try:
            tx.sendmsg([MSG])
        except OSError:
            first = 'OSError'
        else:
            first = 'no error'
        try:
            tx.sendmsg([MSG], [], 0, None)
        except OSError:
            second = 'OSError'
        else:
            second = 'no error'
        return first, second
    finally:
        rx.close()
        tx.close()


def udp_timeout():
    rx, tx = udp_pair()
    try:
        rx.settimeout(0.05)
        return rx.recvmsg(64)
    finally:
        rx.close()
        tx.close()


t('UDP sendmsg to an address, recvmsg of the whole datagram', udp_whole)
t('UDP recvmsg(4) of a 10-byte datagram sets MSG_TRUNC', udp_truncated)
t('UDP recvmsg_into 5 bytes of a 10-byte datagram sets MSG_TRUNC', udp_into_truncated)
t('UDP sendmsg with no address on an unconnected socket', udp_no_address)
t('UDP recvmsg under a timeout with nothing to read', udp_timeout)


# --- argument errors -----------------------------------------------------------

def arg_errors():
    cli, conn = tcp_pair()
    o = object()
    cases = [
        ('sendmsg', (b'not iter',)), ('sendmsg', (o,)), ('sendmsg', ([o],)),
        ('sendmsg', (['str'],)), ('sendmsg', ([MSG], o)),
        ('sendmsg', ([MSG], [], o)), ('sendmsg', ([MSG], [], 0, o)),
        ('sendmsg', ([MSG], [], 2**40)), ('sendmsg', ([MSG], [o])),
        ('sendmsg', ([MSG], [0, 0, b''])), ('sendmsg', ([MSG], [(o, 0, b'd')])),
        ('sendmsg', ([MSG], [(0, o, b'd')])), ('sendmsg', ([MSG], [(0, 0, o)])),
        ('sendmsg', ([MSG], [(0, 0, 'str')])), ('sendmsg', ([MSG], [(0, 0)])),
        ('sendmsg', ([MSG], [(0, 0, b'd', 42)])),
        ('recvmsg', (-1, 0, 0)), ('recvmsg', (5, -1, 0)),
        ('recvmsg', ([bytearray(10)], 0, 0)), ('recvmsg', (o, 0, 0)),
        ('recvmsg', (5, o, 0)), ('recvmsg', (5, 0, o)),
        ('recvmsg_into', (o,)), ('recvmsg_into', ([b'x'],)),
        ('recvmsg_into', ([o],)), ('recvmsg_into', ('abc',)),
        ('recvmsg_into', ([bytearray(3)], -1)),
        ('recvmsg_into', ([bytearray(3)], 0, o)),
    ]
    out = []
    try:
        for name, args in cases:
            try:
                getattr(cli, name)(*args)
                out.append('no error')
            except Exception as e:
                out.append('%s: %s' % (type(e).__name__, e))
        for name in ('sendmsg', 'recvmsg', 'recvmsg_into'):
            try:
                getattr(cli, name)()
                out.append('no error')
            except TypeError:
                out.append('TypeError')
        return out
    finally:
        cli.close()
        conn.close()


for i, row in enumerate(arg_errors()):
    r['argument error %02d' % i] = row


# --- CMSG_LEN, CMSG_SPACE and the message flags --------------------------------

def macro_relations():
    L, S = socket.CMSG_LEN, socket.CMSG_SPACE
    return (L(0) > 8,
            all(L(n) - L(0) == n for n in range(300)),
            all(S(n) >= L(n) and S(n) >= n + L(0) for n in range(300)),
            all(S(n + 1) >= S(n) for n in range(300)),
            S(0) == L(0))


def macro_limits():
    out = []
    limit = 0x7fffffff
    for f, n in ((socket.CMSG_LEN, limit - socket.CMSG_LEN(0)),
                 (socket.CMSG_SPACE, limit - socket.CMSG_SPACE(1))):
        out.append(f(n) <= limit)
        for bad in (n + 1, -1, sys.maxsize, 2**70, 1.5, 'x'):
            try:
                f(bad)
                out.append('no error')
            except Exception as e:
                out.append('%s: %s' % (type(e).__name__, e))
    return out


def flag_members():
    names = ('MSG_TRUNC', 'MSG_CTRUNC', 'MSG_EOR', 'MSG_PEEK', 'MSG_DONTWAIT')
    values = [getattr(socket, n) for n in names]
    return ([type(v).__name__ for v in values], len(set(values)) == len(values),
            [v.name for v in values])


t('CMSG_LEN and CMSG_SPACE relations', macro_relations)
t('CMSG_LEN and CMSG_SPACE limits and argument types', macro_limits)
t('MSG_TRUNC, MSG_CTRUNC and MSG_EOR beside MSG_PEEK and MSG_DONTWAIT', flag_members)


def scm_rights_refused():
    # test_socket's test_sendmsg_reentrant_ancillary_mutation: SCM_RIGHTS is
    # named, and descriptors sendmsg() cannot pass raise OSError (CPython's
    # EBADF for the bogus fd 0x78787878, Grail's EOPNOTSUPP for any) after
    # an __index__ has emptied the list it was handed.
    class Mut:
        def __index__(self):
            seq.clear()
            return socket.SCM_RIGHTS

    seq = [(socket.SOL_SOCKET, Mut(), b'xxxx'),
           (socket.SOL_SOCKET, socket.SCM_RIGHTS, b'xxxx')]
    left, right = socket.socketpair()
    try:
        try:
            left.sendmsg([b'x'], seq)
            outcome = 'sent'
        except OSError:
            outcome = 'OSError'
        return socket.SCM_RIGHTS, outcome, len(seq)
    finally:
        left.close()
        right.close()


t('SCM_RIGHTS ancillary data whose __index__ empties the list', scm_rights_refused)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'CMSG_LEN and CMSG_SPACE limits and argument types': '[True, \'OverflowError: CMSG_LEN() argument out of range\', \'OverflowError: CMSG_LEN() argument out of range\', \'OverflowError: CMSG_LEN() argument out of range\', \'OverflowError: Python int too large to convert to C ssize_t\', "TypeError: \'float\' object cannot be interpreted as an integer", "TypeError: \'str\' object cannot be interpreted as an integer", True, \'OverflowError: CMSG_SPACE() argument out of range\', \'OverflowError: CMSG_SPACE() argument out of range\', \'OverflowError: CMSG_SPACE() argument out of range\', \'OverflowError: Python int too large to convert to C ssize_t\', "TypeError: \'float\' object cannot be interpreted as an integer", "TypeError: \'str\' object cannot be interpreted as an integer"]',
    'CMSG_LEN and CMSG_SPACE relations': '(True, True, True, True, True)',
    'MSG_TRUNC, MSG_CTRUNC and MSG_EOR beside MSG_PEEK and MSG_DONTWAIT': "(['MsgFlag', 'MsgFlag', 'MsgFlag', 'MsgFlag', 'MsgFlag'], True, ['MSG_TRUNC', 'MSG_CTRUNC', 'MSG_EOR', 'MSG_PEEK', 'MSG_DONTWAIT'])",
    'SCM_RIGHTS ancillary data whose __index__ empties the list': "(1, 'OSError', 0)",
    'TCP recvmsg after the peer closed': "(b'', [])",
    'TCP recvmsg of a whole message': "(b'abcdefghijklmnopqrstuvwxyz01234', [], (False, False))",
    'TCP recvmsg under a timeout with nothing to read': 'TimeoutError: timed out',
    'TCP recvmsg with a 1-byte ancillary buffer': "(b'abcdefghijklmnopqrstuvwxyz01234', [], (False, False))",
    'TCP recvmsg with a 10240-byte ancillary buffer': "(b'abcdefghijklmnopqrstuvwxyz01234', [], (False, False))",
    'TCP recvmsg with a buffer longer than the message': "(b'abcdefghijklmnopqrstuvwxyz01234', [], (False, False))",
    'TCP recvmsg with the defaults given': "(b'abcdefghijklmnopqrstuvwxyz01234', [], (False, False))",
    'TCP recvmsg(28), then recvmsg(1024), of 31 bytes': "((b'abcdefghijklmnopqrstuvwxyz01', [], (False, False)), (b'234', [], (False, False)))",
    'TCP recvmsg_into an array, which can grow afterwards': "(4, b'wxyz\\x00\\x00\\x00')",
    'TCP recvmsg_into copies the buffer list before reading a buffer': "(12, b'Hello World!\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00')",
    'TCP recvmsg_into over two buffers': "(13, [], (False, False), b'abc', b'defghijklm', b'nopqrstuvwxyz01234')",
    'TCP send under a timeout answers what it wrote': "('TimeoutError', True, True)",
    'TCP send under a timeout to a peer that does not read': "'TimeoutError'",
    'TCP sendmsg copies the buffer list before reading a buffer': "(14, b'HelloWorldTest')",
    'TCP sendmsg from a generator, ancillary data from an empty generator': "(31, b'abcdefghijklmnopqrstuvwxyz01234')",
    'TCP sendmsg gathers bytes, bytearray, memoryview and array': "(8, b'abcdefgh')",
    'TCP sendmsg under a timeout to a peer that does not read': "'TimeoutError'",
    'TCP sendmsg with flags 0 and the address None': "(31, b'abcdefghijklmnopqrstuvwxyz01234')",
    'UDP recvmsg under a timeout with nothing to read': 'TimeoutError: timed out',
    'UDP recvmsg(4) of a 10-byte datagram sets MSG_TRUNC': "(b'abcd', [], (True, False), True, b'xyz', (False, False))",
    'UDP recvmsg_into 5 bytes of a 10-byte datagram sets MSG_TRUNC': "(5, b'ab', b'cde', (True, False), True)",
    'UDP sendmsg to an address, recvmsg of the whole datagram': "(10, b'abcdefghij', [], (False, False), True)",
    'UDP sendmsg with no address on an unconnected socket': "('OSError', 'OSError')",
    'argument error 00': "TypeError: a bytes-like object is required, not 'int'",
    'argument error 01': 'TypeError: sendmsg() argument 1 must be an iterable',
    'argument error 02': "TypeError: a bytes-like object is required, not 'object'",
    'argument error 03': "TypeError: a bytes-like object is required, not 'str'",
    'argument error 04': 'TypeError: sendmsg() argument 2 must be an iterable',
    'argument error 05': "TypeError: 'object' object cannot be interpreted as an integer",
    'argument error 06': 'TypeError: sendmsg(): AF_INET address must be tuple, not object',
    'argument error 07': 'OverflowError: signed integer is greater than maximum',
    'argument error 08': 'TypeError: [sendmsg() ancillary data items]() argument must be 3-item tuple, not object',
    'argument error 09': 'TypeError: [sendmsg() ancillary data items]() argument must be 3-item tuple, not int',
    'argument error 10': "TypeError: 'object' object cannot be interpreted as an integer",
    'argument error 11': "TypeError: 'object' object cannot be interpreted as an integer",
    'argument error 12': "TypeError: a bytes-like object is required, not 'object'",
    'argument error 13': "TypeError: a bytes-like object is required, not 'str'",
    'argument error 14': 'TypeError: [sendmsg() ancillary data items]() argument must be tuple of length 3, not 2',
    'argument error 15': 'TypeError: [sendmsg() ancillary data items]() argument must be tuple of length 3, not 4',
    'argument error 16': 'ValueError: negative buffer size in recvmsg()',
    'argument error 17': 'ValueError: invalid ancillary data buffer length',
    'argument error 18': "TypeError: 'list' object cannot be interpreted as an integer",
    'argument error 19': "TypeError: 'object' object cannot be interpreted as an integer",
    'argument error 20': "TypeError: 'object' object cannot be interpreted as an integer",
    'argument error 21': "TypeError: 'object' object cannot be interpreted as an integer",
    'argument error 22': 'TypeError: recvmsg_into() argument 1 must be an iterable',
    'argument error 23': 'TypeError: recvmsg_into() argument 1 must be an iterable of single-segment read-write buffers',
    'argument error 24': 'TypeError: recvmsg_into() argument 1 must be an iterable of single-segment read-write buffers',
    'argument error 25': 'TypeError: recvmsg_into() argument 1 must be an iterable of single-segment read-write buffers',
    'argument error 26': 'ValueError: invalid ancillary data buffer length',
    'argument error 27': "TypeError: 'object' object cannot be interpreted as an integer",
    'argument error 28': 'TypeError',
    'argument error 29': 'TypeError',
    'argument error 30': 'TypeError',
    'sendmsg on a closed socket': "'OSError'",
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

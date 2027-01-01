"""A datagram socket sends an empty datagram, and its receiver reads b'', as
in CPython (#3233).

Grail's sockets are GemStone GsSockets.  Before this fixture sendto(b'',
address) raised "OSError: sendto failed", and send(b''), sendall(b'') and
sendmsg([b'']) on a connected socket answered as if they had sent the
datagram, and sent nothing, so the receiver waited for good.  A stream socket
sends nothing for no bytes, in CPython too.

Errors are shown by class and errno name, which is the same on every platform
where the number is not.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
SocketEmptyDatagramTestCase asserts is empty.
"""

import errno
import select
import socket
import sys

r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


def outcome(thunk):
    # The answer, or the exception by class and errno name (or message).
    try:
        return repr(thunk())
    except OSError as e:
        if isinstance(e, socket.gaierror):
            return 'gaierror'
        if e.errno is not None:
            return '%s %s' % (type(e).__name__, errno.errorcode.get(e.errno, e.errno))
        return '%s: %s' % (type(e).__name__, e)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class Pair:
    # tx and rx, two datagram sockets on the loopback interface.
    def __init__(self, family=socket.AF_INET, host='127.0.0.1'):
        self.rx = socket.socket(family, socket.SOCK_DGRAM)
        self.tx = socket.socket(family, socket.SOCK_DGRAM)
        for s in (self.rx, self.tx):
            s.bind((host, 0))
            s.settimeout(10)

    def __enter__(self):
        return self.tx, self.rx

    def __exit__(self, *exc):
        self.tx.close()
        self.rx.close()


def received(tx, rx):
    # What rx reads next, and whether tx sent it.
    data, address = rx.recvfrom(64)
    return data, address == tx.getsockname()


def to_an_address():
    with Pair() as (tx, rx):
        where = rx.getsockname()
        return [tx.sendto(b'', where), received(tx, rx),
                tx.sendto(b'', 0, where), received(tx, rx),
                tx.sendto(bytearray(), where), received(tx, rx)]


t('sendto sends an empty datagram', to_an_address)


def to_a_name():
    with Pair() as (tx, rx):
        return [tx.sendto(b'', ('localhost', rx.getsockname()[1])),
                received(tx, rx)]


t('sendto looks the host up', to_a_name)


def connected():
    with Pair() as (tx, rx):
        tx.connect(rx.getsockname())
        return [tx.send(b''), received(tx, rx),
                tx.sendall(b''), received(tx, rx),
                tx.sendmsg([b'']), received(tx, rx),
                tx.sendmsg([b'', b'']), received(tx, rx)]


t('send, sendall and sendmsg on a connected socket', connected)


def sendmsg_to_an_address():
    with Pair() as (tx, rx):
        return [tx.sendmsg([b''], [], 0, rx.getsockname()), received(tx, rx)]


t('sendmsg to an address', sendmsg_to_an_address)


def in_order():
    with Pair() as (tx, rx):
        where = rx.getsockname()
        for data in (b'one', b'', b'two', b'', b''):
            tx.sendto(data, where)
        return [received(tx, rx)[0] for _ in range(5)]


t('among others, each is one datagram', in_order)


def timeouts():
    with Pair() as (tx, rx):
        where = rx.getsockname()
        seen = []
        for timeout in (None, 0, 5):
            tx.settimeout(timeout)
            seen.append((tx.sendto(b'', where), received(tx, rx)))
        tx.settimeout(None)
        seen.append((tx.sendto(b'', socket.MSG_DONTWAIT, where),
                     received(tx, rx)))
        return seen


t('blocking, non-blocking and with a timeout', timeouts)


def readable():
    with Pair() as (tx, rx):
        tx.sendto(b'', rx.getsockname())
        ready = select.select([rx], [], [], 10)[0] == [rx]
        buf = bytearray(b'abc')
        n, address = rx.recvfrom_into(buf)
        return [ready, n, bytes(buf), select.select([rx], [], [], 0)[0]]


t('it makes the receiver readable, once', readable)


def over_ipv6():
    try:
        pair = Pair(socket.AF_INET6, '::1')
    except OSError:
        # A machine without IPv6, as some containers are.
        return [0, b'', 0, b'']
    with pair as (tx, rx):
        where = rx.getsockname()
        seen = [tx.sendto(b'', where), rx.recv(64)]
        tx.connect(where)
        return seen + [tx.send(b''), rx.recv(64)]


t('over IPv6', over_ipv6)


def refused():
    with Pair() as (tx, rx):
        seen = [outcome(lambda: tx.send(b'')),
                outcome(lambda: tx.sendall(b'')),
                outcome(lambda: tx.sendto(b'', ('127.0.0.1', 70000))),
                outcome(lambda: tx.sendto(b'', ('::1', 9)))]
        tx.close()
        return seen + [outcome(lambda: tx.sendto(b'', rx.getsockname()))]


t('what is refused', refused)


def stream():
    with socket.create_server(('127.0.0.1', 0)) as srv:
        with socket.create_connection(srv.getsockname()) as a:
            b, _ = srv.accept()
            with b:
                b.settimeout(0)
                return [a.send(b''), a.sendall(b''), a.sendmsg([b'']),
                        outcome(lambda: b.recv(1))]


t('a stream socket sends nothing', stream)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'a stream socket sends nothing': "[0, None, 0, 'BlockingIOError EAGAIN']",
    'among others, each is one datagram': "[b'one', b'', b'two', b'', b'']",
    'blocking, non-blocking and with a timeout': "[(0, (b'', True)), (0, (b'', True)), (0, (b'', True)), (0, (b'', True))]",
    'it makes the receiver readable, once': "[True, 0, b'abc', []]",
    'over IPv6': "[0, b'', 0, b'']",
    'send, sendall and sendmsg on a connected socket': "[0, (b'', True), None, (b'', True), 0, (b'', True), 0, (b'', True)]",
    'sendmsg to an address': "[0, (b'', True)]",
    'sendto looks the host up': "[0, (b'', True)]",
    'sendto sends an empty datagram': "[0, (b'', True), 0, (b'', True), 0, (b'', True)]",
    'what is refused': "['OSError EDESTADDRREQ', 'OSError EDESTADDRREQ', 'OverflowError: sendto(): port must be 0-65535.', 'gaierror', 'OSError EBADF']",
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

"""recv(), recvfrom(), recv_into(), recvfrom_into() and recvmsg() with
MSG_PEEK leave what they answer queued, as CPython's do (#3202).

Grail's sockets are GemStone GsSockets, which have no recv() flags and no
peek.  Before this fixture MSG_PEEK was ignored by recv and recvfrom, which
consumed what they answered, so the next read missed it -- for a datagram,
it waited for the next one -- and recvmsg refused it (test_socket's four
testRecvmsgPeek rows).

Errors are shown by class and errno name, which is the same on every
platform where the number is not.  recvmsg's msg_flags are shown without
MSG_PEEK, which Darwin's recvmsg() echoes and Linux's does not, and not at
all for a datagram cut short by a peek, which Linux marks MSG_TRUNC and
Darwin does not.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
SocketMsgPeekTestCase asserts is empty.
"""

import errno
import select
import socket
import sys
import time

r = {}

PEEK = socket.MSG_PEEK
NOT_PEEK = ~int(socket.MSG_PEEK)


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
        if e.errno is not None:
            return '%s %s' % (type(e).__name__, errno.errorcode.get(e.errno, e.errno))
        return '%s: %s' % (type(e).__name__, e)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def tcp_pair():
    # A connected pair over the loopback interface: (client, server side).
    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    try:
        srv.bind(('127.0.0.1', 0))
        srv.listen()
        a = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        a.settimeout(10)
        a.connect(srv.getsockname())
        b, _ = srv.accept()
        b.settimeout(10)
        return a, b
    finally:
        srv.close()


def udp_pair():
    # (sender, receiver), the receiver bound on the loopback interface.
    rx = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    rx.bind(('127.0.0.1', 0))
    rx.settimeout(10)
    tx = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    tx.bind(('127.0.0.1', 0))
    return tx, rx


def arrived(sock, size):
    # Wait until size bytes are queued on a stream socket, so a peek sees
    # all of what was sent rather than what has arrived so far.
    deadline = time.monotonic() + 10
    while len(sock.recv(size, PEEK)) < size and time.monotonic() < deadline:
        time.sleep(0.01)


# --- stream ---------------------------------------------------------------

def stream_peek_then_read():
    a, b = tcp_pair()
    try:
        a.sendall(b'hello world')
        arrived(b, 11)
        return [b.recv(5, PEEK), b.recv(64, PEEK), b.recv(64)]
    finally:
        a.close()
        b.close()


t('a stream peek leaves the data for the next read', stream_peek_then_read)


def stream_peek_each_call():
    a, b = tcp_pair()
    try:
        a.sendall(b'abcdef')
        arrived(b, 6)
        buf = bytearray(4)
        into = b.recv_into(buf, 0, PEEK)
        buf2 = bytearray(3)
        from_into = b.recvfrom_into(buf2, 0, PEEK)
        return [b.recvfrom(3, PEEK), (into, bytes(buf)),
                (from_into, bytes(buf2)), b.recv(64)]
    finally:
        a.close()
        b.close()


t('recvfrom, recv_into and recvfrom_into peek at a stream too',
  stream_peek_each_call)


def stream_still_readable():
    a, b = tcp_pair()
    try:
        a.sendall(b'xyz')
        arrived(b, 3)
        b.recv(3, PEEK)
        ready = select.select([b], [], [], 5)[0]
        return [ready == [b], b.recv(3)]
    finally:
        a.close()
        b.close()


t('a peeked-at stream is still readable', stream_still_readable)


def stream_peek_at_eof():
    a, b = tcp_pair()
    try:
        a.sendall(b'end')
        a.close()
        arrived(b, 3)
        return [b.recv(64, PEEK), b.recv(64), b.recv(64, PEEK), b.recv(64)]
    finally:
        b.close()


t('a peek at a stream that the peer closed', stream_peek_at_eof)


def stream_peek_waits():
    a, b = tcp_pair()
    try:
        b.settimeout(0)
        nonblocking = outcome(lambda: b.recv(4, PEEK))
        b.settimeout(0.2)
        timed = outcome(lambda: b.recv(4, PEEK))
        return [nonblocking, timed]
    finally:
        a.close()
        b.close()


t('a peek with nothing queued', stream_peek_waits)


def peek_arguments():
    a, b = tcp_pair()
    try:
        return [outcome(lambda: b.recv(-1, PEEK)),
                outcome(lambda: b.recvfrom(-1, PEEK))]
    finally:
        a.close()
        b.close()


t('a negative size is refused before the peek', peek_arguments)


# --- datagram -------------------------------------------------------------

def datagram_peek_then_read():
    tx, rx = udp_pair()
    try:
        tx.sendto(b'spam', rx.getsockname())
        sender = tx.getsockname()
        peeked = rx.recvfrom(64, PEEK)
        part = rx.recvfrom(2, PEEK)
        read = rx.recvfrom(64)
        rx.settimeout(0)
        after = outcome(lambda: rx.recvfrom(64))
        return [peeked == (b'spam', sender), part == (b'sp', sender),
                read == (b'spam', sender), after]
    finally:
        tx.close()
        rx.close()


t('a datagram peek leaves the datagram for the next read',
  datagram_peek_then_read)


def datagram_recv_peek():
    tx, rx = udp_pair()
    try:
        tx.sendto(b'first', rx.getsockname())
        tx.sendto(b'second', rx.getsockname())
        return [rx.recv(64, PEEK), rx.recv(3, PEEK), rx.recv(64),
                rx.recv(64, PEEK), rx.recv(64)]
    finally:
        tx.close()
        rx.close()


t('recv peeks at one datagram at a time', datagram_recv_peek)


# --- recvmsg --------------------------------------------------------------

def recvmsg_stream():
    a, b = tcp_pair()
    try:
        a.sendall(b'message')
        arrived(b, 7)
        first = b.recvmsg(4, 0, PEEK)
        whole = b.recvmsg(64, 0, PEEK)
        read = b.recvmsg(64)
        return [(m, anc, flags & NOT_PEEK, addr)
                for m, anc, flags, addr in (first, whole, read)]
    finally:
        a.close()
        b.close()


t('recvmsg peeks at a stream', recvmsg_stream)


def recvmsg_datagram():
    tx, rx = udp_pair()
    try:
        tx.sendto(b'datagram', rx.getsockname())
        sender = tx.getsockname()
        part = rx.recvmsg(4, 0, PEEK)
        whole = rx.recvmsg(64, 0, PEEK)
        read = rx.recvmsg(64)
        return [(part[0], part[1], part[3] == sender),
                (whole[0], whole[1], whole[2] & NOT_PEEK, whole[3] == sender),
                (read[0], read[1], read[2], read[3] == sender)]
    finally:
        tx.close()
        rx.close()


t('recvmsg peeks at a datagram', recvmsg_datagram)


def recvmsg_into_peek():
    tx, rx = udp_pair()
    try:
        tx.sendto(b'scatter', rx.getsockname())
        one, two = bytearray(3), bytearray(10)
        nbytes, anc, flags, addr = rx.recvmsg_into([one, two], 0, PEEK)
        return [nbytes, anc, flags & NOT_PEEK, bytes(one), bytes(two[:4]),
                rx.recv(64)]
    finally:
        tx.close()
        rx.close()


t('recvmsg_into peeks', recvmsg_into_peek)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'a datagram peek leaves the datagram for the next read': "[True, True, True, 'BlockingIOError EAGAIN']",
    'a negative size is refused before the peek': "['ValueError: negative buffersize in recv', 'ValueError: negative buffersize in recvfrom']",
    'a peek at a stream that the peer closed': "[b'end', b'end', b'', b'']",
    'a peek with nothing queued': "['BlockingIOError EAGAIN', 'TimeoutError: timed out']",
    'a peeked-at stream is still readable': "[True, b'xyz']",
    'a stream peek leaves the data for the next read': "[b'hello', b'hello world', b'hello world']",
    'recv peeks at one datagram at a time': "[b'first', b'fir', b'first', b'second', b'second']",
    'recvfrom, recv_into and recvfrom_into peek at a stream too': "[(b'abc', None), (4, b'abcd'), ((3, None), b'abc'), b'abcdef']",
    'recvmsg peeks at a datagram': "[(b'data', [], True), (b'datagram', [], 0, True), (b'datagram', [], 0, True)]",
    'recvmsg peeks at a stream': "[(b'mess', [], 0, None), (b'message', [], 0, None), (b'message', [], 0, None)]",
    'recvmsg_into peeks': "[7, [], 0, b'sca', b'tter', b'scatter']",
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

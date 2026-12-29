"""A socket's timeout bounds sendall, sendto and connect, as it bounds send.

A socket with a timeout timed out in send, but sendall and sendto on a
connected stream socket blocked for good once the peer stopped reading, and a
connect still in progress when the timeout ran out raised BlockingIOError
[Errno 35] where CPython raises TimeoutError (#3491: test_timeout's
testSendall, testSendto and testConnectTimeout).

Every check uses loopback only.  A peer that never reads fills the send
buffer; a listener with a backlog of 1 that never accepts leaves the next
connect in progress.  Every EXPECTED value was produced by running this file
under CPython 3.14 (``--emit``), not written by hand.  Times are checked
against a bound, never exactly.
"""

import errno
import socket
import sys
import threading
import time


TIMEOUT = 0.5
CHUNK = b'X' * 200000


def _pair():
    serv = socket.socket()
    serv.bind(('127.0.0.1', 0))
    serv.listen()
    c = socket.socket()
    c.connect(serv.getsockname())
    peer, _ = serv.accept()
    serv.close()
    return c, peer


def _until_timeout(write):
    # Writes until the call raises; answers the exception's name and whether
    # it came within a generous bound of the timeout.
    t0 = time.monotonic()
    try:
        for _ in range(500):
            write()
    except OSError as e:
        elapsed = time.monotonic() - t0
        return [type(e).__name__, str(e), elapsed < TIMEOUT * 20]
    return 'never raised'


def check_send_times_out():
    c, peer = _pair()
    try:
        c.settimeout(TIMEOUT)
        return _until_timeout(lambda: c.send(CHUNK))
    finally:
        c.close()
        peer.close()


def check_sendall_times_out():
    c, peer = _pair()
    try:
        c.settimeout(TIMEOUT)
        return _until_timeout(lambda: c.sendall(CHUNK))
    finally:
        c.close()
        peer.close()


def check_sendto_times_out():
    c, peer = _pair()
    try:
        c.settimeout(TIMEOUT)
        addr = c.getpeername()
        return _until_timeout(lambda: c.sendto(CHUNK, addr))
    finally:
        c.close()
        peer.close()


def _received_by_reader(send):
    c, peer = _pair()
    got = []

    def read():
        while True:
            b = peer.recv(65536)
            if not b:
                break
            got.append(b)

    t = threading.Thread(target=read)
    t.start()
    try:
        c.settimeout(5.0)
        answer = send(c)
    finally:
        c.close()
    t.join()
    peer.close()
    return answer, b''.join(got)


def check_sendall_with_a_timeout_sends_everything():
    data = bytes(range(256)) * 4000 + b'end'
    answer, got = _received_by_reader(lambda c: c.sendall(data))
    return [answer, len(got), got == data]


def check_sendto_on_a_stream_socket_sends_to_the_peer():
    data = b'to the peer' * 10
    answer, got = _received_by_reader(
        lambda c: c.sendto(data, ('127.0.0.1', 9)))
    return [answer, got == data]


def _connect_until_in_progress(connect):
    # A backlog of 1 that is never accepted: once it is full, the next
    # connect stays in progress until the client gives up.
    serv = socket.socket()
    serv.bind(('127.0.0.1', 0))
    serv.listen(1)
    made = []
    try:
        for _ in range(20):
            c = socket.socket()
            made.append(c)
            c.settimeout(TIMEOUT)
            outcome = connect(c, serv.getsockname())
            if outcome is not None:
                return outcome
        return 'every connect completed'
    finally:
        for c in made:
            c.close()
        serv.close()


def check_connect_times_out():
    def connect(c, addr):
        t0 = time.monotonic()
        try:
            c.connect(addr)
        except OSError as e:
            return [type(e).__name__, str(e),
                    time.monotonic() - t0 < TIMEOUT * 20]
        return None
    return _connect_until_in_progress(connect)


def check_connect_ex_answers_ewouldblock():
    def connect(c, addr):
        code = c.connect_ex(addr)
        if code == 0:
            return None
        return [code == errno.EWOULDBLOCK, code == errno.EAGAIN]
    return _connect_until_in_progress(connect)


CHECKS = {
    'send times out': check_send_times_out,
    'sendall times out': check_sendall_times_out,
    'sendto on a stream socket times out': check_sendto_times_out,
    'sendall with a timeout sends everything': check_sendall_with_a_timeout_sends_everything,
    'sendto on a stream socket sends to the peer': check_sendto_on_a_stream_socket_sends_to_the_peer,
    'connect times out': check_connect_times_out,
    'connect_ex answers EWOULDBLOCK': check_connect_ex_answers_ewouldblock,
}


EXPECTED = {
    'send times out': ['TimeoutError', 'timed out', True],
    'sendall times out': ['TimeoutError', 'timed out', True],
    'sendto on a stream socket times out': ['TimeoutError', 'timed out', True],
    'sendall with a timeout sends everything': [None, 1024003, True],
    'sendto on a stream socket sends to the peer': [110, True],
    'connect times out': ['TimeoutError', 'timed out', True],
    'connect_ex answers EWOULDBLOCK': [True, True],
}


def _results():
    out = {}
    for name, check in CHECKS.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


_EMIT = __name__ == '__main__' and sys.argv[1:] == ['--emit']
RESULTS = None if _EMIT else _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if _EMIT:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

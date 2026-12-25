"""socket.dup(), socket.fromfd() and the inheritable flag, as CPython's are.

Grail's sockets are GemStone GsSockets, and GsSocket has no dup().  Before
this fixture _socket.dup refused every call ("dup() is not supported"), so
socket.dup() and socket.fromfd() raised, and os.get_inheritable and
os.set_inheritable did not exist, so neither did a socket's
get_inheritable() and set_inheritable() (test_socket's testDup, testFromFd
and InheritanceTest).  os.open's descriptors were inheritable, where
CPython's never are (PEP 446).

Errors are shown by errno NAME, which is the same on every platform where
the number is not.  socketpair() is AF_UNIX in CPython and AF_INET in Grail,
so the data rows use a TCP pair over the loopback interface instead.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
SocketDupAndInheritableTestCase asserts is empty.
"""

import _socket
import errno
import os
import socket
import sys
import tempfile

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
        if e.errno is not None:
            return '%s %s' % (type(e).__name__, errno.errorcode.get(e.errno, e.errno))
        return '%s: %s' % (type(e).__name__, e)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def scratch_path():
    return os.path.join(tempfile.gettempdir(),
                        'grail_socket_dup_%d' % os.getpid())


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


# --- dup and fromfd -------------------------------------------------------

def dup_is_a_new_descriptor():
    out = []
    for kind in (socket.SOCK_STREAM, socket.SOCK_DGRAM):
        s = socket.socket(socket.AF_INET, kind)
        try:
            d = s.dup()
            try:
                out.append((d.fileno() != s.fileno(), d.family == s.family,
                            d.type == kind, type(d) is socket.socket))
            finally:
                d.close()
        finally:
            s.close()
    return out


t('dup answers a new descriptor for the same kind of socket',
  dup_is_a_new_descriptor)


def dup_keeps_the_timeout():
    out = []
    for timeout in (2.5, 0.0, None):
        s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        try:
            s.settimeout(timeout)
            d = s.dup()
            try:
                out.append(d.gettimeout())
            finally:
                d.close()
        finally:
            s.close()
    return out


t('a dup keeps the timeout', dup_keeps_the_timeout)


def dup_outlives_the_original():
    a, b = tcp_pair()
    c = a.dup()
    try:
        b.sendall(b'one')
        first = c.recv(16)
        a.close()
        b.sendall(b'two')
        second = c.recv(16)
        c.sendall(b'three')
        back = b.recv(16)
        return [first, second, back, a.fileno()]
    finally:
        c.close()
        b.close()
        a.close()


t('a dup reads what the peer sends, and outlives the original',
  dup_outlives_the_original)


def original_outlives_the_dup():
    a, b = tcp_pair()
    try:
        c = a.dup()
        c.close()
        b.sendall(b'still')
        got = a.recv(16)
        a.sendall(b'open')
        return [got, b.recv(16), c.fileno()]
    finally:
        a.close()
        b.close()


t('the original works after its dup is closed', original_outlives_the_dup)


def fromfd_duplicates():
    a, b = tcp_pair()
    f = socket.fromfd(a.fileno(), socket.AF_INET, socket.SOCK_STREAM)
    try:
        # A timeout, because a dup shares the original's file status flags,
        # O_NONBLOCK among them: CPython's blocking recv on it is EAGAIN.
        f.settimeout(10)
        distinct = f.fileno() != a.fileno()
        a.close()
        b.sendall(b'from fd')
        return [distinct, f.family == socket.AF_INET,
                f.type == socket.SOCK_STREAM, f.recv(16)]
    finally:
        f.close()
        b.close()
        a.close()


t('fromfd duplicates the descriptor', fromfd_duplicates)


DUP_ARGS = [None, 1.5, 'x', -1, 2 ** 63]


def dup_each():
    return [outcome(lambda v=v: _socket.dup(v)) for v in DUP_ARGS]


t('_socket.dup of each value that is not an open descriptor', dup_each)


def os_close_takes_back_a_dup():
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    try:
        fd = _socket.dup(s.fileno())
        return [type(fd).__name__, fd != s.fileno(),
                outcome(lambda: os.close(fd)), outcome(lambda: os.close(fd)),
                s.fileno() >= 0]
    finally:
        s.close()


t('os.close takes back a descriptor _socket.dup made',
  os_close_takes_back_a_dup)


# --- inheritable --------------------------------------------------------

def new_sockets_are_not_inheritable():
    made = []
    try:
        made.append(socket.socket(socket.AF_INET, socket.SOCK_STREAM))
        made.append(socket.socket(socket.AF_INET, socket.SOCK_DGRAM))
        srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        made.append(srv)
        srv.bind(('127.0.0.1', 0))
        srv.listen()
        client = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        made.append(client)
        client.connect(srv.getsockname())
        conn, _ = srv.accept()
        made.append(conn)
        made.append(client.dup())
        made.append(socket.fromfd(client.fileno(), socket.AF_INET,
                                  socket.SOCK_STREAM))
        made.extend(socket.socketpair())
        return [s.get_inheritable() for s in made]
    finally:
        for s in made:
            s.close()


t('new sockets are not inheritable (socket, UDP, listening, connected, '
  'accepted, dup, fromfd, socketpair)', new_sockets_are_not_inheritable)


def set_inheritable_round_trip():
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    try:
        out = [s.get_inheritable()]
        s.set_inheritable(True)
        out.append(s.get_inheritable())
        out.append(os.get_inheritable(s.fileno()))
        s.set_inheritable(True)
        out.append(s.get_inheritable())
        s.set_inheritable(False)
        out.append(s.get_inheritable())
        os.set_inheritable(s.fileno(), 1)
        out.append(s.get_inheritable())
        os.set_inheritable(s.fileno(), 0)
        out.append(os.get_inheritable(s.fileno()))
        return out
    finally:
        s.close()


t('set_inheritable sets and clears the flag', set_inheritable_round_trip)


def os_open_is_not_inheritable():
    path = scratch_path()
    fd = os.open(path, os.O_WRONLY | os.O_CREAT, 0o600)
    try:
        out = [os.get_inheritable(fd)]
        os.set_inheritable(fd, True)
        out.append(os.get_inheritable(fd))
        os.set_inheritable(fd, False)
        out.append(os.get_inheritable(fd))
        out.append(os.write(fd, b'written'))
        return out
    finally:
        os.close(fd)
        os.unlink(path)


t('an os.open descriptor is not inheritable', os_open_is_not_inheritable)


def file_is_not_inheritable():
    path = scratch_path()
    try:
        with open(path, 'wb') as f:
            return os.get_inheritable(f.fileno())
    finally:
        os.unlink(path)


t("a file's descriptor is not inheritable", file_is_not_inheritable)


def inheritable_argument_checks():
    return [outcome(lambda: os.get_inheritable(None)),
            outcome(lambda: os.get_inheritable(1.5)),
            outcome(lambda: os.get_inheritable(-1)),
            outcome(lambda: os.get_inheritable(2 ** 40)),
            outcome(lambda: os.set_inheritable(None, True)),
            outcome(lambda: os.set_inheritable(-1, 'x')),
            outcome(lambda: os.set_inheritable(-1, None)),
            outcome(lambda: os.set_inheritable(-1, True)),
            outcome(lambda: os.set_inheritable(2 ** 40, True))]


t('os.get_inheritable and os.set_inheritable argument checks',
  inheritable_argument_checks)


def closed_socket():
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.close()
    return [outcome(s.get_inheritable),
            outcome(lambda: s.set_inheritable(True)),
            outcome(s.dup)]


t('a closed socket cannot report, set or dup', closed_socket)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    '_socket.dup of each value that is not an open descriptor': '["TypeError: \'NoneType\' object cannot be interpreted as an integer", "TypeError: \'float\' object cannot be interpreted as an integer", "TypeError: \'str\' object cannot be interpreted as an integer", \'OSError EBADF\', \'OverflowError: Python int too large to convert to C long\']',
    'a closed socket cannot report, set or dup': "['OSError EBADF', 'OSError EBADF', 'OSError EBADF']",
    'a dup keeps the timeout': '[2.5, 0.0, None]',
    'a dup reads what the peer sends, and outlives the original': "[b'one', b'two', b'three', -1]",
    "a file's descriptor is not inheritable": 'False',
    'an os.open descriptor is not inheritable': '[False, True, False, 7]',
    'dup answers a new descriptor for the same kind of socket': '[(True, True, True, True), (True, True, True, True)]',
    'fromfd duplicates the descriptor': "[True, True, True, b'from fd']",
    'new sockets are not inheritable (socket, UDP, listening, connected, accepted, dup, fromfd, socketpair)': '[False, False, False, False, False, False, False, False, False]',
    'os.close takes back a descriptor _socket.dup made': "['int', True, 'None', 'OSError EBADF', True]",
    'os.get_inheritable and os.set_inheritable argument checks': '["TypeError: \'NoneType\' object cannot be interpreted as an integer", "TypeError: \'float\' object cannot be interpreted as an integer", \'OSError EBADF\', \'OverflowError: Python int too large to convert to C int\', "TypeError: \'NoneType\' object cannot be interpreted as an integer", "TypeError: \'str\' object cannot be interpreted as an integer", "TypeError: \'NoneType\' object cannot be interpreted as an integer", \'OSError EBADF\', \'OverflowError: Python int too large to convert to C int\']',
    'set_inheritable sets and clears the flag': '[False, True, True, True, False, True, False]',
    'the original works after its dup is closed': "[b'still', b'open', -1]",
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

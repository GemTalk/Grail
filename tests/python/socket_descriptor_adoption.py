"""socket(fileno=fd) adopts a descriptor, and socket.close(fd) closes one,
as CPython's do.

Grail's sockets are GemStone GsSockets, and a socket object over a
descriptor that is already some other object's shares that object's
GsSocket.  Before this fixture: socket(fileno=42.5) and socket(fileno=-1)
were "Bad file descriptor" with no errno; a closed file's descriptor, or one
os.close had closed under a socket, was adopted as a socket; an adopted UDP
descriptor said SOCK_STREAM; and once one of two objects over a descriptor
closed it, every call on the other was a Smalltalk error no Python handler
caught, not even ``except BaseException'' (test_socket's
test_socket_fileno*, test_setblocking_invalidfd, testCloseException,
test_socket_close).

Errors are shown by errno NAME, which is the same on every platform where
the number is not.  A socket adopted with no protocol reports 0 on Darwin and
the real one on Linux, so proto is not shown.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
SocketDescriptorAdoptionTestCase asserts is empty.
"""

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
                        'grail_socket_fd_%d' % os.getpid())


# --- socket(fileno=...) -------------------------------------------------

NOT_DESCRIPTORS = [42.5, 'foo', b'3', -1, -42, 2 ** 31, 2 ** 32 - 1,
                   2 ** 63, -2 ** 63 - 1]


def fileno_each():
    return [outcome(lambda v=v: socket.socket(socket.AF_INET,
                                              socket.SOCK_STREAM, fileno=v))
            for v in NOT_DESCRIPTORS]


t('socket(fileno=) of each value that is not a descriptor', fileno_each)


def fileno_not_open():
    path = scratch_path()
    f = open(path, 'wb')
    fd = f.fileno()
    f.close()
    os.unlink(path)
    return [outcome(lambda: socket.socket(fileno=fd)),
            outcome(lambda: socket.socket(socket.AF_INET, socket.SOCK_STREAM,
                                          fileno=fd))]


t('socket(fileno=) of a descriptor that is not open', fileno_not_open)


def fileno_of_a_file():
    path = scratch_path()
    f = open(path, 'wb')
    try:
        return [outcome(lambda: socket.socket(fileno=f.fileno())),
                outcome(lambda: socket.socket(socket.AF_INET,
                                              socket.SOCK_STREAM,
                                              fileno=f.fileno()))]
    finally:
        f.close()
        os.unlink(path)


t("socket(fileno=) of a file's descriptor", fileno_of_a_file)


def fileno_of_a_closed_socket():
    s = socket.socket()
    fd = s.fileno()
    s.close()
    return outcome(lambda: socket.socket(fileno=fd))


t("socket(fileno=) of a closed socket's descriptor", fileno_of_a_closed_socket)


def adopted_family_and_type():
    out = []
    for kind in (socket.SOCK_STREAM, socket.SOCK_DGRAM):
        s = socket.socket(socket.AF_INET, kind)
        s.bind(('127.0.0.1', 0))
        fd = s.fileno()
        s2 = socket.socket(fileno=fd)
        s.detach()
        out.append((int(s2.family), int(s2.type), s2.fileno() == fd))
        s2.close()
    return out


t('an adopted descriptor keeps its family and type', adopted_family_and_type)


def adopted_with_a_type():
    u = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM, 0, u.fileno())
    try:
        return int(s.type)
    finally:
        s.detach()
        u.close()


t('a type given with the descriptor is taken as given', adopted_with_a_type)


def adopted_then_used():
    srv = socket.socket()
    srv.bind(('127.0.0.1', 0))
    srv.listen(1)
    c = socket.socket()
    c.connect(srv.getsockname())
    conn, _ = srv.accept()
    c2 = socket.socket(fileno=c.detach())
    try:
        c2.sendall(b'over the adopted descriptor')
        return conn.recv(100)
    finally:
        c2.close()
        conn.close()
        srv.close()


t('an adopted descriptor sends', adopted_then_used)


# --- a descriptor closed under its socket -------------------------------

def closed_by_the_other_object():
    sock0 = socket.socket(socket.AF_INET, socket.SOCK_STREAM, 0)
    sock = socket.socket(socket.AF_INET, socket.SOCK_STREAM, 0, sock0.fileno())
    sock0.close()
    return [outcome(lambda: sock.setblocking(False)),
            outcome(sock.gettimeout),
            outcome(lambda: sock.settimeout(1)),
            outcome(sock.gettimeout),
            outcome(sock.getsockname),
            outcome(lambda: sock.bind(('127.0.0.1', 0))),
            outcome(sock.close),
            outcome(sock.close),
            outcome(sock.fileno)]


t('a socket whose descriptor another object closed', closed_by_the_other_object)


def closing_a_shared_descriptor():
    sock = socket.socket()
    sock.bind(('127.0.0.1', 0))
    socket.socket(fileno=sock.fileno()).close()
    return [outcome(sock.close), outcome(sock.close)]


t('closing a descriptor another object already closed',
  closing_a_shared_descriptor)


def module_close_under_a_socket():
    sock = socket.socket()
    sock.bind(('127.0.0.1', 0))
    socket.close(sock.fileno())
    return [outcome(lambda: sock.listen(1)), outcome(sock.close),
            outcome(sock.close)]


t('socket.close(fd) closes the descriptor under its socket',
  module_close_under_a_socket)


def module_close_each():
    return [outcome(lambda v=v: socket.close(v))
            for v in (None, 2.5, 'x', -1, 2 ** 63)]


t('socket.close of each value that is not an open descriptor',
  module_close_each)


def module_close_of_a_file():
    path = scratch_path()
    fd = os.open(path, os.O_WRONLY | os.O_CREAT, 0o600)
    try:
        return [outcome(lambda: socket.close(fd)),
                outcome(lambda: os.write(fd, b'x'))]
    finally:
        os.unlink(path)


t("socket.close of a file's descriptor closes it", module_close_of_a_file)


def os_close_under_a_socket():
    # The descriptor's number may be reused by the file: either way it is
    # not a socket any more.
    s = socket.socket()
    os.close(s.fileno())
    path = scratch_path()
    f = open(path, 'wb')
    try:
        return outcome(lambda: socket.socket(fileno=f.fileno()))
    finally:
        s.detach()
        f.close()
        os.unlink(path)


t('a descriptor os.close closed under a socket, then a file',
  os_close_under_a_socket)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'a descriptor os.close closed under a socket, then a file': "'OSError ENOTSOCK'",
    'a socket whose descriptor another object closed': "['OSError EBADF', '0.0', 'OSError EBADF', '1.0', 'OSError EBADF', 'OSError EBADF', 'OSError EBADF', 'None', '-1']",
    'a type given with the descriptor is taken as given': '1',
    'an adopted descriptor keeps its family and type': '[(2, 1, True), (2, 2, True)]',
    'an adopted descriptor sends': "b'over the adopted descriptor'",
    'closing a descriptor another object already closed': "['OSError EBADF', 'None']",
    "socket(fileno=) of a closed socket's descriptor": "'OSError EBADF'",
    'socket(fileno=) of a descriptor that is not open': "['OSError EBADF', 'OSError EBADF']",
    "socket(fileno=) of a file's descriptor": "['OSError ENOTSOCK', 'OSError ENOTSOCK']",
    'socket(fileno=) of each value that is not a descriptor': '["TypeError: \'float\' object cannot be interpreted as an integer", "TypeError: \'str\' object cannot be interpreted as an integer", "TypeError: \'bytes\' object cannot be interpreted as an integer", \'ValueError: negative file descriptor\', \'ValueError: negative file descriptor\', \'ValueError: negative file descriptor\', \'ValueError: negative file descriptor\', \'OverflowError: Python int too large to convert to C long\', \'OverflowError: Python int too large to convert to C long\']',
    "socket.close of a file's descriptor closes it": "['None', 'OSError EBADF']",
    'socket.close of each value that is not an open descriptor': '["TypeError: \'NoneType\' object cannot be interpreted as an integer", "TypeError: \'float\' object cannot be interpreted as an integer", "TypeError: \'str\' object cannot be interpreted as an integer", \'OSError EBADF\', \'OverflowError: Python int too large to convert to C long\']',
    'socket.close(fd) closes the descriptor under its socket': "['OSError EBADF', 'OSError EBADF', 'None']",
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

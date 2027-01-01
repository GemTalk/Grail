"""os.sendfile and os.waitid (#3615), and what now uses them: socket.sendfile,
and on Linux shutil.copyfile.
"""

import errno
import os
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import threading

MAC = sys.platform == 'darwin'


def attempt(f, *args, **kwargs):
    try:
        return f(*args, **kwargs)
    except OSError as e:
        return type(e).__name__, errno.errorcode[e.errno]
    except (TypeError, ValueError, OverflowError) as e:
        return type(e).__name__, str(e)


r = {}
DATA = bytes(range(256)) * 1200


def received(server, out):
    connection, _ = server.accept()
    with connection:
        while chunk := connection.recv(65536):
            out.append(chunk)


def over_a_socket(send):
    """What send(client) sends, as the other end receives it."""
    out = []
    with socket.create_server(('127.0.0.1', 0)) as server:
        t = threading.Thread(target=received, args=(server, out))
        t.start()
        with socket.create_connection(server.getsockname()) as client:
            answer = send(client)
        t.join()
    return answer, b''.join(out)


def send_all(client, fd, offset, count):
    sent = 0
    while sent < count:
        try:
            n = os.sendfile(client.fileno(), fd, offset + sent, count - sent)
        except BlockingIOError:
            continue
        if n == 0:
            break
        sent += n
    return sent


with tempfile.TemporaryDirectory() as directory:
    path = os.path.join(directory, 'data')
    with open(path, 'wb') as f:
        f.write(DATA)
    with open(path, 'rb') as f:
        fd = f.fileno()
        answer, got = over_a_socket(lambda c: send_all(c, fd, 0, len(DATA)))
        r['sendfile'] = answer, got == DATA
        answer, got = over_a_socket(lambda c: send_all(c, fd, 1000, 5000))
        r['sendfile of a part'] = answer, got == DATA[1000:6000]
        answer, got = over_a_socket(lambda c: send_all(c, fd, len(DATA) - 10, 5000))
        r['sendfile past the end'] = answer, got == DATA[-10:]
        r['sendfile by keyword'] = over_a_socket(
            lambda c: os.sendfile(out_fd=c.fileno(), in_fd=fd, offset=1, count=4))
        r['sendfile leaves the position'] = f.tell(), os.lseek(fd, 0, os.SEEK_CUR)
        if MAC:
            r['sendfile headers'] = over_a_socket(
                lambda c: os.sendfile(c.fileno(), fd, 0, 3, [b'he', bytearray(b'ad')], [b'tail']))
            r['sendfile trailers alone'] = over_a_socket(
                lambda c: os.sendfile(c.fileno(), fd, 0, 3, trailers=(b'x', b'y'), flags=0))
            r['sendfile refuses headers'] = (
                attempt(os.sendfile, 1, fd, 0, 3, 5), attempt(os.sendfile, 1, fd, 0, 3, (), 5))
            r['sendfile None'] = attempt(os.sendfile, 1, fd, None, 3)
        else:
            def positions(c):
                os.lseek(fd, 5, os.SEEK_SET)
                return os.sendfile(c.fileno(), fd, None, 3), os.lseek(fd, 0, os.SEEK_CUR)
            r['sendfile headers'] = r['sendfile trailers alone'] = 'macOS only'
            r['sendfile refuses headers'] = 'macOS only'
            r['sendfile None'] = over_a_socket(positions)
        r['sendfile refuses'] = (attempt(os.sendfile, 99999, fd, 0, 1),
                                 attempt(os.sendfile, 'x', fd, 0, 1),
                                 attempt(os.sendfile, 1, fd, 0),
                                 attempt(os.sendfile, 1, fd, 'x', 1))
        f.seek(0)
        answer, got = over_a_socket(lambda c: c.sendfile(f))
        r['socket.sendfile'] = answer, got == DATA, f.tell()
        answer, got = over_a_socket(lambda c: c.sendfile(f, offset=100, count=70000))
        r['socket.sendfile of a part'] = answer, got == DATA[100:70100], f.tell()

        def with_timeout(c):
            c.settimeout(5)
            return c.sendfile(f, 0)
        answer, got = over_a_socket(with_timeout)
        r['socket.sendfile with a timeout'] = answer, got == DATA
    shutil.copyfile(path, path + '2')
    with open(path + '2', 'rb') as f:
        r['copyfile'] = f.read() == DATA


def child(code):
    return subprocess.Popen(code, shell=True)


def fields(result, pid):
    if result is None:
        return None
    return (type(result).__name__, result.si_pid == pid, result.si_signo == signal.SIGCHLD,
            result.si_status, result.si_code, len(result))


p = child('exit 3')
r['waitid'] = [fields(os.waitid(os.P_PID, p.pid, os.WEXITED | os.WNOWAIT), p.pid),
               fields(os.waitid(os.P_PID, p.pid, os.WEXITED), p.pid),
               attempt(os.waitid, os.P_PID, p.pid, os.WEXITED)]
p.returncode = 3
p = child('exec sleep 30')
r['waitid while it runs'] = [os.waitid(os.P_PID, p.pid, os.WEXITED | os.WNOHANG)]
p.kill()
r['waitid of a killed child'] = [fields(os.waitid(os.P_ALL, 0, os.WEXITED), p.pid),
                                 attempt(os.waitid, os.P_ALL, 0, os.WEXITED)]
p.returncode = -9
p = child('exit 0')
r['waitid leaves it for Popen'] = [
    fields(os.waitid(os.P_PGID, os.getpgrp(), os.WEXITED | os.WNOWAIT), p.pid), p.wait()]
r['waitid refuses'] = [attempt(os.waitid, os.P_PID, os.getpid(), os.WEXITED),
                       attempt(os.waitid, os.P_ALL, 0, 0), attempt(os.waitid, os.P_ALL, 0)[0],
                       attempt(os.waitid, 'x', 0, 0), attempt(os.waitid, 99, 0, os.WEXITED)]
r['waitid_result'] = (os.waitid_result.__name__, os.waitid_result.__module__,
                      os.waitid_result.n_fields, os.waitid_result.__match_args__,
                      repr(os.waitid_result((1, 2, 3, 4, 5))))

EXPECTED = {
    'sendfile': (307200, True),
    'sendfile of a part': (5000, True),
    'sendfile past the end': (10, True),
    'sendfile by keyword': (4, b'\x01\x02\x03\x04'),
    'sendfile leaves the position': (0, 0),
    'sendfile refuses': (('OSError', 'EBADF'), ('TypeError', "'str' object cannot be interpreted as an integer"), ('TypeError', "sendfile() missing required argument 'count' (pos 4)"), ('TypeError', "'str' object cannot be interpreted as an integer")),
    'socket.sendfile': (307200, True, 307200),
    'socket.sendfile of a part': (70000, True, 70100),
    'socket.sendfile with a timeout': (307200, True),
    'copyfile': True,
    'waitid': [('waitid_result', True, True, 3, 1, 5), ('waitid_result', True, True, 3, 1, 5), ('ChildProcessError', 'ECHILD')],
    'waitid while it runs': [None],
    'waitid of a killed child': [('waitid_result', True, True, 9, 2, 5), ('ChildProcessError', 'ECHILD')],
    'waitid leaves it for Popen': [('waitid_result', True, True, 0, 1, 5), 0],
    'waitid_result': ('waitid_result', 'posix', 5, ('si_pid', 'si_uid', 'si_signo', 'si_status', 'si_code'), 'posix.waitid_result(si_pid=1, si_uid=2, si_signo=3, si_status=4, si_code=5)'),
}
EXPECTED.update({
    'sendfile headers': (11, b'head\x00\x01\x02tail'),
    'sendfile trailers alone': (5, b'\x00\x01\x02xy'),
    'sendfile refuses headers': (('TypeError', 'sendfile() headers must be a sequence'), ('TypeError', 'sendfile() trailers must be a sequence')),
    'sendfile None': ('TypeError', "'NoneType' object cannot be interpreted as an integer"),
    'waitid refuses': [('ChildProcessError', 'ECHILD'), ('OSError', 'EINVAL'), 'TypeError', ('TypeError', "'str' object cannot be interpreted as an integer"), ('ChildProcessError', 'ECHILD')],
} if MAC else {
    'sendfile headers': 'macOS only',
    'sendfile trailers alone': 'macOS only',
    'sendfile refuses headers': 'macOS only',
    'sendfile None': ((3, 8), b'\x05\x06\x07'),
    'waitid refuses': [('ChildProcessError', 'ECHILD'), ('OSError', 'EINVAL'), 'TypeError', ('TypeError', "'str' object cannot be interpreted as an integer"), ('OSError', 'EINVAL')],
})


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

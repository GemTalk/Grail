"""The os functions only Linux has (#3615): the file calls, extended
attributes, eventfd, and what the scheduler and the user ids answer.

On macOS CPython has none of them, and neither has Grail.
"""

import errno
import os
import sys
import tempfile
import threading
import time

LINUX = sys.platform == 'linux'
NAMES = ('copy_file_range', 'eventfd', 'eventfd_read', 'eventfd_write', 'fdatasync',
         'getrandom', 'getresgid', 'getresuid', 'getxattr', 'listxattr',
         'memfd_create', 'pidfd_open', 'pipe2', 'posix_fadvise', 'posix_fallocate',
         'removexattr', 'sched_getaffinity', 'sched_getscheduler',
         'sched_rr_get_interval', 'setxattr', 'splice')


def attempt(f, *args, **kwargs):
    try:
        return f(*args, **kwargs)
    except OSError as e:
        return type(e).__name__, errno.errorcode[e.errno], e.filename is not None
    except (TypeError, ValueError, OverflowError) as e:
        return type(e).__name__, str(e)


r = {'names': sorted(n for n in NAMES if hasattr(os, n))}


def close(*fds):
    for fd in fds:
        os.close(fd)


def file_calls(directory):
    path = os.path.join(directory, 'source')
    with open(path, 'wb') as f:
        f.write(b'0123456789' * 10)
    source = os.open(path, os.O_RDWR)
    target = os.open(os.path.join(directory, 'target'), os.O_RDWR | os.O_CREAT)
    r['copy_file_range'] = [
        os.copy_file_range(source, target, 5),
        os.copy_file_range(source, target, 5, offset_src=93),
        os.copy_file_range(src=source, dst=target, count=1000, offset_src=97, offset_dst=20),
        os.lseek(source, 0, os.SEEK_CUR), os.lseek(target, 0, os.SEEK_CUR),
        os.pread(target, 100, 0),
        os.copy_file_range(source, target, 5, 1000),
        os.copy_file_range(source, target, 0),
    ]
    r['copy_file_range refuses'] = [
        attempt(os.copy_file_range, source, target, -1),
        attempt(os.copy_file_range, source, target),
        attempt(os.copy_file_range, source, target, 'x'),
        attempt(os.copy_file_range, source, 99999, 1),
        attempt(os.copy_file_range, source, target, 1, 'x'),
    ]
    read, write = os.pipe()
    os.lseek(source, 0, os.SEEK_SET)
    r['splice'] = [
        os.splice(source, write, 10), os.read(read, 100),
        os.splice(source, write, 4, offset_src=95), os.read(read, 100),
        os.write(write, b'abc'), os.splice(read, target, 100, offset_dst=1),
        os.pread(target, 6, 0), os.lseek(source, 0, os.SEEK_CUR),
        attempt(os.splice, source, target, 5), attempt(os.splice, source, write, -5),
        attempt(os.splice, read, target, 5, None, None, os.SPLICE_F_NONBLOCK),
    ]
    def later():
        time.sleep(0.05)
        os.write(write, b'late')
    t = threading.Thread(target=later)
    t.start()
    r['splice waits for a thread'] = os.splice(read, target, 10, offset_dst=0), os.pread(target, 4, 0)
    t.join()
    close(read, write)
    r['posix_fallocate'] = [
        os.posix_fallocate(target, 0, 4096), os.fstat(target).st_size,
        attempt(os.posix_fallocate, target, 0, 0), attempt(os.posix_fallocate, target, -1, 5),
        attempt(os.posix_fallocate, 99999, 0, 1), attempt(os.posix_fallocate, target, 0)[0],
    ]
    r['posix_fadvise'] = [
        os.posix_fadvise(source, 0, 0, os.POSIX_FADV_SEQUENTIAL),
        attempt(os.posix_fadvise, source, 0, 0, 99),
        attempt(os.posix_fadvise, 99999, 0, 0, os.POSIX_FADV_NORMAL),
    ]
    with open(path) as f:
        r['fdatasync'] = [os.fdatasync(source), os.fdatasync(f), os.fdatasync(fd=source),
                          attempt(os.fdatasync, 99999), attempt(os.fdatasync, 'x')]
    close(source, target)


def descriptors():
    fd = os.memfd_create('name')
    r['memfd_create'] = [
        os.get_inheritable(fd), os.write(fd, b'memory'), os.pread(fd, 10, 0),
        os.fstat(fd).st_size, os.readlink('/proc/self/fd/%d' % fd)]
    close(fd)
    fds = [os.memfd_create(b'b\xff', 0), os.memfd_create('k', flags=os.MFD_CLOEXEC)]
    r['memfd_create inheritable'] = [os.get_inheritable(fd) for fd in fds]
    close(*fds)
    r['memfd_create refuses'] = [
        attempt(os.memfd_create, 'n' * 300), attempt(os.memfd_create, 'n', 1 << 20),
        attempt(os.memfd_create, 'a\0b'), attempt(os.memfd_create, 3)]
    fds = os.pipe2(os.O_CLOEXEC | os.O_NONBLOCK) + os.pipe2(0)
    r['pipe2'] = [
        [os.get_inheritable(fd) for fd in fds], [os.get_blocking(fd) for fd in fds],
        attempt(os.read, fds[0], 1), os.write(fds[3], b'xy'), os.read(fds[2], 9),
        attempt(os.pipe2, 1), attempt(os.pipe2)[0]]
    close(*fds)
    fd = os.eventfd(3)
    r['eventfd'] = [
        os.get_inheritable(fd), os.eventfd_read(fd), os.eventfd_write(fd, 2),
        os.eventfd_write(fd, 5), os.eventfd_read(fd=fd), os.write(fd, (9).to_bytes(8, sys.byteorder)),
        int.from_bytes(os.read(fd, 8), sys.byteorder)]
    t = threading.Thread(target=lambda: (time.sleep(0.05), os.eventfd_write(fd, 11)))
    t.start()
    r['eventfd_read waits for a thread'] = os.eventfd_read(fd)
    t.join()
    close(fd)
    fd = os.eventfd(2, os.EFD_NONBLOCK | os.EFD_SEMAPHORE)
    r['eventfd semaphore'] = [os.eventfd_read(fd), os.eventfd_read(fd),
                              attempt(os.eventfd_read, fd), os.get_inheritable(fd)]
    r['eventfd refuses'] = [
        attempt(os.eventfd, -1), attempt(os.eventfd, 1 << 40), attempt(os.eventfd, 0, 1 << 25),
        attempt(os.eventfd_write, fd, -1), attempt(os.eventfd_write, fd, 1 << 64),
        attempt(os.eventfd_write, fd, (1 << 64) - 1), attempt(os.eventfd_read, 99999)]
    close(fd)
    fd = os.pidfd_open(os.getpid())
    r['pidfd_open'] = [os.get_inheritable(fd), attempt(os.pidfd_open, -1),
                       attempt(os.pidfd_open, os.getpid(), 1)]
    close(fd)


def machine():
    r['getrandom'] = [
        len(os.getrandom(16)), type(os.getrandom(3, flags=os.GRND_NONBLOCK)).__name__,
        os.getrandom(0), os.getrandom(32) != os.getrandom(32),
        attempt(os.getrandom, -1), attempt(os.getrandom, 1, 1 << 20), attempt(os.getrandom, 'x')]
    r['ids'] = [os.getresuid()[:2] == (os.getuid(), os.geteuid()), len(os.getresuid()),
                os.getresgid()[:2] == (os.getgid(), os.getegid()), len(os.getresgid())]
    cpus = os.sched_getaffinity(0)
    r['sched_getaffinity'] = [
        type(cpus).__name__, len(cpus) == os.process_cpu_count(),
        all(0 <= n < (os.cpu_count() or 1) * 64 for n in cpus),
        os.sched_getaffinity(os.getpid()) == cpus, attempt(os.sched_getaffinity, -1)]
    r['sched_getscheduler'] = [
        os.sched_getscheduler(0) == os.sched_getscheduler(os.getpid()),
        attempt(os.sched_getscheduler, -1)]
    interval = os.sched_rr_get_interval(0)
    r['sched_rr_get_interval'] = [type(interval).__name__, 0 <= interval < 1.0,
                                  attempt(os.sched_rr_get_interval, -1)]


def extended_attributes(directory):
    """False where the file system has no user attributes."""
    path = os.path.join(directory, 'attributes')
    link = os.path.join(directory, 'link')
    with open(path, 'wb'):
        pass
    os.symlink(path, link)
    try:
        os.setxattr(path, 'user.one', b'1')
    except OSError as e:
        if e.errno != errno.ENOTSUP:
            raise
        return False
    fd = os.open(path, os.O_RDWR)
    r['xattr'] = [
        os.getxattr(path, 'user.one'), os.getxattr(path.encode(), b'user.one'),
        os.setxattr(fd, 'user.two', bytearray(b'\0\xff')), os.getxattr(fd, 'user.two'),
        os.getxattr(link, 'user.two'), os.setxattr(path, 'user.empty', b''),
        os.getxattr(path, 'user.empty'),
        sorted(n for n in os.listxattr(path) if n.startswith('user.')),
        sorted(n for n in os.listxattr(fd) if n.startswith('user.')),
        [n for n in os.listxattr(link, follow_symlinks=False) if n.startswith('user.')],
        os.removexattr(path, 'user.two'), os.removexattr(fd, 'user.empty'),
        os.setxattr(path, 'user.long', b'x' * 1000), len(os.getxattr(path, 'user.long')),
    ]
    here = os.getcwd()
    os.chdir(directory)
    r['listxattr of nothing'] = [type(os.listxattr()).__name__, type(os.listxattr(None)).__name__]
    os.chdir(here)
    r['xattr refuses'] = [
        attempt(os.getxattr, path, 'user.none'), attempt(os.getxattr, path + 'x', 'user.one'),
        attempt(os.removexattr, path, 'user.none'), attempt(os.listxattr, path + 'x'),
        attempt(os.setxattr, path, 'user.one', b'2', os.XATTR_CREATE),
        attempt(os.setxattr, path, 'user.new', b'2', flags=os.XATTR_REPLACE),
        attempt(os.setxattr, path, 'user.one', 'text'),
        attempt(os.getxattr, fd, 'user.one', follow_symlinks=False),
        attempt(os.listxattr, fd, follow_symlinks=False),
        attempt(os.getxattr, link, 'user.one', follow_symlinks=False)[0],
        attempt(os.getxattr, 1.5, 'user.one'), attempt(os.getxattr, path, 3),
        attempt(os.getxattr, path)]
    close(fd)
    return True


HAS_ATTRIBUTES = False
if LINUX:
    with tempfile.TemporaryDirectory() as directory:
        file_calls(directory)
        HAS_ATTRIBUTES = extended_attributes(directory)
    descriptors()
    machine()
    r['supports_fd'] = [f in os.supports_fd for f in (os.getxattr, os.listxattr, os.setxattr)]
    r['supports_follow_symlinks'] = [f in os.supports_follow_symlinks
                                     for f in (os.getxattr, os.listxattr, os.setxattr)]

EXPECTED = {
    'names': ['copy_file_range', 'eventfd', 'eventfd_read', 'eventfd_write', 'fdatasync', 'getrandom', 'getresgid', 'getresuid', 'getxattr', 'listxattr', 'memfd_create', 'pidfd_open', 'pipe2', 'posix_fadvise', 'posix_fallocate', 'removexattr', 'sched_getaffinity', 'sched_getscheduler', 'sched_rr_get_interval', 'setxattr', 'splice'],
    'copy_file_range': [5, 5, 3, 5, 10, b'0123434567\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00789', 0, 0],
    'copy_file_range refuses': [('ValueError', "negative value for 'count' not allowed"), ('TypeError', "copy_file_range() missing required argument 'count' (pos 3)"), ('TypeError', "'str' object cannot be interpreted as an integer"), ('OSError', 'EBADF', False), ('TypeError', "'str' object cannot be interpreted as an integer")],
    'splice': [10, b'0123456789', 4, b'5678', 3, 3, b'0abc43', 10, ('OSError', 'EINVAL', False), ('ValueError', "negative value for 'count' not allowed"), ('BlockingIOError', 'EAGAIN', False)],
    'splice waits for a thread': (4, b'late'),
    'posix_fallocate': [None, 4096, ('OSError', 'EINVAL', False), ('OSError', 'EINVAL', False), ('OSError', 'EBADF', False), 'TypeError'],
    'posix_fadvise': [None, ('OSError', 'EINVAL', False), ('OSError', 'EBADF', False)],
    'fdatasync': [None, None, None, ('OSError', 'EBADF', False), ('TypeError', 'argument must be an int, or have a fileno() method.')],
    'xattr': [b'1', b'1', None, b'\x00\xff', b'\x00\xff', None, b'', ['user.empty', 'user.one', 'user.two'], ['user.empty', 'user.one', 'user.two'], [], None, None, None, 1000],
    'listxattr of nothing': ['list', 'list'],
    'xattr refuses': [('OSError', 'ENODATA', True), ('FileNotFoundError', 'ENOENT', True), ('OSError', 'ENODATA', True), ('FileNotFoundError', 'ENOENT', True), ('FileExistsError', 'EEXIST', True), ('OSError', 'ENODATA', True), ('TypeError', "a bytes-like object is required, not 'str'"), ('ValueError', 'getxattr: cannot use fd and follow_symlinks together'), ('ValueError', 'listxattr: cannot use fd and follow_symlinks together'), 'OSError', ('TypeError', 'getxattr: path should be string, bytes, os.PathLike or integer, not float'), ('TypeError', 'getxattr: attribute should be string, bytes or os.PathLike, not int'), ('TypeError', "getxattr() missing required argument 'attribute' (pos 2)")],
    'memfd_create': [False, 6, b'memory', 6, '/memfd:name (deleted)'],
    'memfd_create inheritable': [True, False],
    'memfd_create refuses': [('OSError', 'EINVAL', False), ('OSError', 'EINVAL', False), ('ValueError', 'embedded null byte'), ('TypeError', 'expected str, bytes or os.PathLike object, not int')],
    'pipe2': [[False, False, True, True], [False, False, True, True], ('BlockingIOError', 'EAGAIN', False), 2, b'xy', ('OSError', 'EINVAL', False), 'TypeError'],
    'eventfd': [False, 3, None, None, 7, 8, 9],
    'eventfd_read waits for a thread': 11,
    'eventfd semaphore': [1, 1, ('BlockingIOError', 'EAGAIN', False), True],
    'eventfd refuses': [('ValueError', 'Cannot convert negative int'), ('OverflowError', 'Python int too large for C unsigned int'), ('OSError', 'EINVAL', False), ('ValueError', 'Cannot convert negative int'), ('OverflowError', 'Python int too large for C unsigned long long'), ('OSError', 'EINVAL', False), ('OSError', 'EBADF', False)],
    'pidfd_open': [False, ('OSError', 'EINVAL', False), ('OSError', 'EINVAL', False)],
    'getrandom': [16, 'bytes', b'', True, ('OSError', 'EINVAL', False), ('OSError', 'EINVAL', False), ('TypeError', "'str' object cannot be interpreted as an integer")],
    'ids': [True, 3, True, 3],
    'sched_getaffinity': ['set', True, True, True, ('ProcessLookupError', 'ESRCH', False)],
    'sched_getscheduler': [True, ('OSError', 'EINVAL', False)],
    'sched_rr_get_interval': ['float', True, ('OSError', 'EINVAL', False)],
    'supports_fd': [False, False, False],
    'supports_follow_symlinks': [False, False, False],
}
# A row that cannot run here says why, so that every system has as many.
if not LINUX:
    for key in EXPECTED:
        EXPECTED[key] = r[key] = 'Linux only'
    EXPECTED['names'] = []
    r['names'] = sorted(n for n in NAMES if hasattr(os, n))
elif not HAS_ATTRIBUTES:
    for key in EXPECTED:
        if 'xattr' in key:
            EXPECTED[key] = r[key] = 'no user attributes on this file system'


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

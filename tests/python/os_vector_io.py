"""os functions that read and write at an offset or over several buffers, and
that tell about the machine and the user (#3615): pread, pwrite, readv, writev,
preadv, pwritev, getloadavg, getgroups, getgrouplist, getlogin, getpriority,
sched_get_priority_min and _max, sched_yield and tcgetpgrp.
"""

import array
import os
import sys
import tempfile
import threading
import time

MAC = sys.platform == 'darwin'


def t(f, *args, **kwargs):
    """What a call answers, or how it fails."""
    try:
        return f(*args, **kwargs)
    except OSError as e:
        return ' '.join([type(e).__name__, str(e.strerror)])
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def buffers(*sizes):
    return [bytearray(n) for n in sizes]


def at_an_offset(fd, path):
    position = lambda: os.lseek(fd, 0, os.SEEK_CUR)
    ro = os.open(path, os.O_RDONLY)
    try:
        return {
            'pread': (t(os.pread, fd, 3, 2), position()),
            'past the end': t(os.pread, fd, 5, 100),
            'short': t(os.pread, fd, 100, 7),
            'none': t(os.pread, fd, 0, 0),
            'negative': t(os.pread, fd, -1, 0),
            'negative offset': t(os.pread, fd, 1, -1),
            'closed': t(os.pread, 9999, 1, 0),
            'str': t(os.pread, fd, 'a', 0),
            'big': t(os.pread, fd, 1, 2 ** 64),
            'pwrite': (t(os.pwrite, fd, b'AB', 1), t(os.pread, fd, 10, 0), position()),
            'pwrite memoryview': (t(os.pwrite, fd, memoryview(b'xCDx')[1:3], 1),
                                  t(os.pread, fd, 10, 0)),
            'pwrite nothing': t(os.pwrite, fd, b'', 1),
            'pwrite str': t(os.pwrite, fd, 'AB', 1),
            'pwrite int': t(os.pwrite, fd, 5, 1),
            'pwrite to a reader': t(os.pwrite, ro, b'x', 0),
            'pwrite past the end': (t(os.pwrite, fd, b'z', 12), t(os.pread, fd, 20, 0)),
        }
    finally:
        os.close(ro)


def vectors(fd, path):
    r = {}
    b = buffers(3, 0, 4, 9)
    r['readv'] = (t(os.readv, fd, b), b)
    r['readv at the end'] = t(os.readv, fd, b)
    r['readv closed'] = t(os.readv, 9999, b)
    os.lseek(fd, 0, os.SEEK_SET)
    a, m = array.array('b', [0, 0]), bytearray(6)
    r['kinds'] = (t(os.readv, fd, (a, memoryview(m)[2:4])), a.tolist(), m)
    r['same twice'] = (t(os.preadv, fd, [m, m], 0), m)
    r['preadv'] = (t(os.preadv, fd, b, 1), b, os.lseek(fd, 0, os.SEEK_CUR))
    r['preadv flags kind'] = t(os.preadv, fd, b, 1, 'a')
    os.lseek(fd, 0, os.SEEK_SET)
    r['writev'] = (t(os.writev, fd, [b'xy', bytearray(b'z'), memoryview(b'w')]),
                   os.pread(fd, 20, 0), os.lseek(fd, 0, os.SEEK_CUR))
    r['writev tuple'] = t(os.writev, fd, (b'a',))
    r['writev nothing'] = t(os.writev, fd, [b'', b''])
    r['pwritev'] = (t(os.pwritev, fd, [b'12', b'34'], 3), os.pread(fd, 20, 0),
                    os.lseek(fd, 0, os.SEEK_CUR))
    r['writev closed'] = t(os.writev, 9999, [b'a'])
    r['too many'] = (t(os.writev, fd, [b'a'] * 1025), t(os.readv, fd, buffers(1) * 1025))
    r['read only'] = t(os.readv, fd, [b'abc'])
    r['elements'] = [t(f, fd, [x]) for f in (os.readv, os.writev) for x in (1, 'a')]
    r['not a sequence'] = [t(f, fd, x) for f in (os.readv, os.writev)
                           for x in (5, iter([]), {}, None)]
    # 3.14.11 says preadv() here, where 3.14.8 says preadv2().
    r['not a sequence, offset'] = [t(f, fd, 5, 0).replace('preadv2', 'preadv')
                                   for f in (os.preadv, os.pwritev)]
    # What the systems answer differently.
    r['empty'] = [t(f, fd, []) for f in (os.readv, os.writev)]
    r['flags'] = [t(os.preadv, fd, buffers(2), 0, 1) if MAC else
                  t(os.preadv, fd, buffers(2), 0, os.RWF_HIPRI) in (2, 'OSError Operation not supported'),
                  t(os.pwritev, fd, [b'q'], 0, 1 if MAC else os.RWF_DSYNC)]
    os.lseek(fd, 2, os.SEEK_SET)
    r['offset -1'] = (t(os.preadv, fd, buffers(2), -1), t(os.pwritev, fd, [b'!'], -1),
                      os.lseek(fd, 0, os.SEEK_CUR))
    return r


def pipes(fd, path):
    """readv waits for a pipe's data and lets the other threads run."""
    a, b = os.pipe()
    try:
        def write():
            time.sleep(0.05)
            os.writev(b, [b'he', b'llo'])
        writer = threading.Thread(target=write)
        writer.start()
        got = buffers(2, 8)
        n = os.readv(a, got)
        writer.join()
        return {'readv': (n, got), 'pread': t(os.pread, a, 1, 0)}
    finally:
        os.close(a)
        os.close(b)


def machine(fd, path):
    gid = os.getgid()
    loads = os.getloadavg()
    login = t(os.getlogin)
    low, high = (os.sched_get_priority_min(os.SCHED_FIFO),
                 os.sched_get_priority_max(os.SCHED_FIFO))
    return {
        'load': (type(loads).__name__, len(loads), all(type(x) is float and 0 <= x < 10000 for x in loads)),
        'groups': (type(os.getgroups()).__name__, all(type(g) is int for g in os.getgroups())),
        'root': (type(os.getgrouplist('root', 0)).__name__, 0 in os.getgrouplist('root', 0)),
        'given group': 4321 in os.getgrouplist('root', 4321),
        'nobody': os.getgrouplist('no such user', 5)[0],
        'user kind': [t(os.getgrouplist, x, 0) for x in (b'root', None, 'a\0b')],
        'login': type(login).__name__,
        'priority': (os.getpriority(os.PRIO_PROCESS, 0) ==
                     os.getpriority(os.PRIO_PROCESS, os.getpid()) ==
                     os.getpriority(who=0, which=os.PRIO_PROCESS)),
        'priority kinds': [t(os.getpriority, 99, 0), t(os.getpriority, os.PRIO_PROCESS, 99999999),
                           t(os.getpriority, 'a', 0), t(os.getpriority, 0)],
        'policy': (low < high, os.sched_get_priority_max(policy=os.SCHED_FIFO) == high),
        'policy kinds': [t(os.sched_get_priority_min), t(os.sched_get_priority_max, 'a')],
        'no policy': t(os.sched_get_priority_max, 99) if not MAC else 'not checked',
        'yield': os.sched_yield(),
        'terminal group': [t(os.tcgetpgrp, fd), t(os.tcgetpgrp, 9999)],
    }


GROUPS = (at_an_offset, vectors, pipes, machine)


def results():
    r = {}
    for group in GROUPS:
        fd, path = tempfile.mkstemp()
        try:
            os.write(fd, b'0123456789')
            os.lseek(fd, 0, os.SEEK_SET)
            for name, value in group(fd, path).items():
                r['%s: %s' % (group.__name__, name)] = value
        finally:
            os.close(fd)
            os.remove(path)
    return r


r = results()

EXPECTED = {
    'vectors: not a sequence, offset': ['TypeError: preadv() arg 2 must be a sequence', 'TypeError: pwritev() arg 2 must be a sequence'],
    'at_an_offset: pread': (b'234', 0),
    'at_an_offset: past the end': b'',
    'at_an_offset: short': b'789',
    'at_an_offset: none': b'',
    'at_an_offset: negative': 'OSError Invalid argument',
    'at_an_offset: negative offset': 'OSError Invalid argument',
    'at_an_offset: closed': 'OSError Bad file descriptor',
    'at_an_offset: str': "TypeError: 'str' object cannot be interpreted as an integer",
    'at_an_offset: big': 'OverflowError: Python int too large to convert to C long',
    'at_an_offset: pwrite': (2, b'0AB3456789', 0),
    'at_an_offset: pwrite memoryview': (2, b'0CD3456789'),
    'at_an_offset: pwrite nothing': 0,
    'at_an_offset: pwrite str': "TypeError: a bytes-like object is required, not 'str'",
    'at_an_offset: pwrite int': "TypeError: a bytes-like object is required, not 'int'",
    'at_an_offset: pwrite to a reader': 'OSError Bad file descriptor',
    'at_an_offset: pwrite past the end': (1, b'0CD3456789\x00\x00z'),
    'vectors: readv': (10, [bytearray(b'123'), bytearray(b''), bytearray(b'4567'), bytearray(b'899\x00\x00\x00\x00\x00\x00')]),
    'vectors: readv at the end': 0,
    'vectors: readv closed': 'OSError Bad file descriptor',
    'vectors: kinds': (4, [48, 49], bytearray(b'678945')),
    'vectors: same twice': (10, bytearray(b'678945')),
    'vectors: preadv': (9, [bytearray(b'123'), bytearray(b''), bytearray(b'4567'), bytearray(b'899\x00\x00\x00\x00\x00\x00')], 4),
    'vectors: preadv flags kind': "TypeError: 'str' object cannot be interpreted as an integer",
    'vectors: writev': (4, b'xyzw456789', 4),
    'vectors: writev tuple': 1,
    'vectors: writev nothing': 0,
    'vectors: pwritev': (4, b'xyz1234789', 5),
    'vectors: writev closed': 'OSError Bad file descriptor',
    'vectors: too many': ('OSError Invalid argument', 'OSError Invalid argument'),
    'vectors: read only': 'BufferError: Object is not writable.',
    'vectors: elements': ["TypeError: a bytes-like object is required, not 'int'", "TypeError: a bytes-like object is required, not 'str'", "TypeError: a bytes-like object is required, not 'int'", "TypeError: a bytes-like object is required, not 'str'"],
    'vectors: not a sequence': ['TypeError: readv() arg 2 must be a sequence', 'TypeError: readv() arg 2 must be a sequence', 'TypeError: readv() arg 2 must be a sequence', 'TypeError: readv() arg 2 must be a sequence', 'TypeError: writev() arg 2 must be a sequence', 'TypeError: writev() arg 2 must be a sequence', 'TypeError: writev() arg 2 must be a sequence', 'TypeError: writev() arg 2 must be a sequence'],
    'pipes: readv': (5, [bytearray(b'he'), bytearray(b'llo\x00\x00\x00\x00\x00')]),
    'pipes: pread': 'OSError Illegal seek',
    'machine: load': ('tuple', 3, True),
    'machine: groups': ('list', True),
    'machine: root': ('list', True),
    'machine: given group': True,
    'machine: nobody': 5,
    'machine: user kind': ['TypeError: getgrouplist() argument 1 must be str, not bytes', 'TypeError: getgrouplist() argument 1 must be str, not None', 'ValueError: embedded null character'],
    'machine: login': 'str',
    'machine: priority': True,
    'machine: priority kinds': ['OSError Invalid argument', 'ProcessLookupError No such process', "TypeError: 'str' object cannot be interpreted as an integer", "TypeError: getpriority() missing required argument 'who' (pos 2)"],
    'machine: policy': (True, True),
    'machine: policy kinds': ["TypeError: sched_get_priority_min() missing required argument 'policy' (pos 1)", "TypeError: 'str' object cannot be interpreted as an integer"],
    'machine: yield': None,
    'machine: terminal group': ['OSError Inappropriate ioctl for device', 'OSError Bad file descriptor'],
}
EXPECTED.update({
    'vectors: empty': ['OSError Invalid argument', 'OSError Invalid argument'],
    'vectors: flags': ['NotImplementedError: preadv2: flags unavailable on this platform', 'NotImplementedError: pwritev2: flags unavailable on this platform'],
    'vectors: offset -1': ('OSError Invalid argument', 'OSError Invalid argument', 2),
    'machine: no policy': 'not checked',
} if MAC else {
    'vectors: empty': [0, 0],
    'vectors: flags': [True, 1],
    'vectors: offset -1': (2, 1, 5),
    'machine: no policy': 'OSError Invalid argument',
})


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

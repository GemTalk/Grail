"""The resource module, and os.abort(): neither existed.

The rows that change a limit do it in a child, which subprocess starts with the
limits of this process, or put it back: a session outlives a test.

EXPECTED is CPython 3.14's answers, the same on macOS and Linux.  Run this file to
compare, or with --emit to print them.
"""

import copy
import os
import pickle
import resource
import signal
import subprocess
import sys
import tempfile

r = {}


def outcome(f, *args, **kwargs):
    try:
        return f(*args, **kwargs)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class Index:
    def __init__(self, n):
        self.n = n

    def __index__(self):
        return self.n


core = resource.RLIMIT_CORE
linux = sys.platform == 'linux'

# ---- reading
limits = resource.getrlimit(resource.RLIMIT_NOFILE)
r['getrlimit'] = [type(limits) is tuple, len(limits), all(type(n) is int for n in limits),
                  limits[0] > 2, resource.getrlimit(Index(resource.RLIMIT_NOFILE)) == limits]
r['ulimit agrees'] = subprocess.run(['/bin/sh', '-c', 'ulimit -n'], capture_output=True,
                                    text=True).stdout.strip() == str(limits[0])
r['infinity'] = resource.RLIM_INFINITY == (-1 if linux else 2 ** 63 - 1)
r['error is OSError'] = resource.error is OSError
r['getpagesize'] = [resource.getpagesize() == os.sysconf('SC_PAGESIZE'), type(resource.getpagesize()) is int]
r['constants'] = [[n for n in ('CPU', 'FSIZE', 'DATA', 'STACK', 'CORE', 'NOFILE', 'AS', 'RSS', 'NPROC', 'MEMLOCK')
                   if not isinstance(getattr(resource, 'RLIMIT_' + n, None), int)],
                  all(hasattr(resource, n) == linux for n in ('RLIMIT_NICE', 'RLIMIT_OFILE', 'RUSAGE_THREAD', 'prlimit'))]

# ---- what is refused
r['getrlimit refuses'] = [outcome(resource.getrlimit, *a) for a in
                          ((99,), (-1,), ('0',), (1.0,), (2 ** 1000,), (-2 ** 1000,), (), (1, 2))]
r['getrlimit by keyword'] = outcome(resource.getrlimit, resource=1)
r['setrlimit refuses'] = [outcome(resource.setrlimit, *a) for a in
                          ((core,), (core, 42), (core, (1,)), (core, (1, 2, 3)), (core, (-5, 1)), (core, (1, -2)),
                           (core, (2 ** 64, 1)), (core, ('4', 1)), (core, (10, 5)), (99, (1, 2)), ('0', (1, 2)))]
r['getrusage refuses'] = [outcome(resource.getrusage, *a) for a in ((77,), (), (1, 2), ('0',))]
r['getpagesize refuses'] = outcome(resource.getpagesize, 1)

# ---- setting
soft, hard = resource.getrlimit(core)
try:
    r['setrlimit'] = [resource.setrlimit(core, [0, hard]), resource.getrlimit(core) == (0, hard),
                      resource.setrlimit(core, iter((Index(0), hard))),
                      resource.getrlimit(core) == (0, hard)]
    r['a child gets it'] = subprocess.run(['/bin/sh', '-c', 'ulimit -c'], capture_output=True, text=True).stdout
finally:
    resource.setrlimit(core, (soft, hard))

# A write past RLIMIT_FSIZE raises: CPython ignores the signal it sends.
fsize, hardest = resource.getrlimit(resource.RLIMIT_FSIZE)
with tempfile.TemporaryFile(buffering=0) as f:
    try:
        resource.setrlimit(resource.RLIMIT_FSIZE, (1024, hardest))
        r['a file too large'] = [f.write(b'x' * 1024), outcome(f.write, b'y')]
    finally:
        resource.setrlimit(resource.RLIMIT_FSIZE, (fsize, hardest))
r['put back'] = resource.getrlimit(core) == (soft, hard)
r['prlimit'] = not linux or [
    resource.prlimit(0, core) == (soft, hard), resource.prlimit(0, core, (soft, hard)) == (soft, hard),
    outcome(resource.prlimit, 0), outcome(resource.prlimit, 0, 99), outcome(resource.prlimit, 'a', 1),
    resource.getrlimit(core) == (soft, hard)] == [
    True, True, 'TypeError: prlimit expected at least 2 arguments, got 1',
    'ValueError: invalid resource specified', "TypeError: 'str' object cannot be interpreted as an integer", True]

# ---- getrusage
used = resource.getrusage(resource.RUSAGE_SELF)
for i in range(200000):
    pass
later = resource.getrusage(resource.RUSAGE_SELF)
r['getrusage'] = [type(used) is resource.struct_rusage, isinstance(used, tuple), len(used),
                  [type(each).__name__ for each in used], used.ru_maxrss == used[2] > 0,
                  used.ru_utime > 0, later.ru_utime > used.ru_utime, later.ru_minflt >= used.ru_minflt]
times = os.times()
r['as os.times()'] = [abs(resource.getrusage(resource.RUSAGE_SELF).ru_utime - times.user) < 1]
children = resource.getrusage(resource.RUSAGE_CHILDREN)
subprocess.run(['/bin/sh', '-c', 'i=0; while [ $i -lt 20000 ]; do i=$((i+1)); done'])
r['a child counts'] = resource.getrusage(resource.RUSAGE_CHILDREN).ru_utime > children.ru_utime
r['struct_rusage'] = [resource.struct_rusage.__name__, resource.struct_rusage.__module__,
                      resource.struct_rusage.__match_args__, resource.struct_rusage.n_fields,
                      repr(resource.struct_rusage(range(16))),
                      pickle.loads(pickle.dumps(used)) == used, copy.copy(used) == used]

# ---- os.abort
r['abort is a function'] = [callable(os.abort), outcome(os.abort, 1)[:9]]

EXPECTED = {
    'getrlimit': [True, 2, True, True, True],
    'ulimit agrees': True,
    'infinity': True,
    'error is OSError': True,
    'getpagesize': [True, True],
    'constants': [[], True],
    'getrlimit refuses': ['ValueError: invalid resource specified', 'ValueError: invalid resource specified', "TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer", 'OverflowError: Python int too large to convert to C int', 'OverflowError: Python int too large to convert to C int', 'TypeError: resource.getrlimit() takes exactly one argument (0 given)', 'TypeError: resource.getrlimit() takes exactly one argument (2 given)'],
    'getrlimit by keyword': 'TypeError: resource.getrlimit() takes no keyword arguments',
    'setrlimit refuses': ['TypeError: setrlimit expected 2 arguments, got 1', "TypeError: 'int' object is not iterable", 'ValueError: expected a tuple of 2 integers', 'ValueError: expected a tuple of 2 integers', 'ValueError: Cannot convert negative int', 'ValueError: Cannot convert negative int', 'OverflowError: Python int too large to convert to C rlim_t', "TypeError: 'str' object cannot be interpreted as an integer", 'ValueError: current limit exceeds maximum limit', 'ValueError: invalid resource specified', "TypeError: 'str' object cannot be interpreted as an integer"],
    'getrusage refuses': ['ValueError: invalid who parameter', 'TypeError: resource.getrusage() takes exactly one argument (0 given)', 'TypeError: resource.getrusage() takes exactly one argument (2 given)', "TypeError: 'str' object cannot be interpreted as an integer"],
    'getpagesize refuses': 'TypeError: resource.getpagesize() takes no arguments (1 given)',
    'setrlimit': [None, True, None, True],
    'a child gets it': '0\n',
    'a file too large': [1024, 'OSError: [Errno 27] File too large'],
    'put back': True,
    'prlimit': True,
    'getrusage': [True, True, 16, ['float', 'float', 'int', 'int', 'int', 'int', 'int', 'int', 'int', 'int', 'int', 'int', 'int', 'int', 'int', 'int'], True, True, True, True],
    'as os.times()': [True],
    'a child counts': True,
    'struct_rusage': ['struct_rusage', 'resource', ('ru_utime', 'ru_stime', 'ru_maxrss', 'ru_ixrss', 'ru_idrss', 'ru_isrss', 'ru_minflt', 'ru_majflt', 'ru_nswap', 'ru_inblock', 'ru_oublock', 'ru_msgsnd', 'ru_msgrcv', 'ru_nsignals', 'ru_nvcsw', 'ru_nivcsw'), 16, 'resource.struct_rusage(ru_utime=0, ru_stime=1, ru_maxrss=2, ru_ixrss=3, ru_idrss=4, ru_isrss=5, ru_minflt=6, ru_majflt=7, ru_nswap=8, ru_inblock=9, ru_oublock=10, ru_msgsnd=11, ru_msgrcv=12, ru_nsignals=13, ru_nvcsw=14, ru_nivcsw=15)', True, True],
    'abort is a function': [True, 'TypeError'],
}

RESULTS = {name: name in r and r[name] == EXPECTED[name] for name in EXPECTED}
RESULTS.update({name: False for name in r if name not in EXPECTED})


def mismatches():
    return ['%s: got %r, not %r' % (name, r.get(name), EXPECTED.get(name))
            for name, passed in RESULTS.items() if not passed]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        print('EXPECTED = {')
        for name in r:
            print('    %r:\n        %r,' % (name, r[name]))
        print('}')
        sys.exit()
    for name, passed in RESULTS.items():
        print(('OK   ' if passed else 'FAIL ') + name
              + ('' if passed else '\n     got      %r\n     expected %r'
                 % (r.get(name), EXPECTED.get(name))))

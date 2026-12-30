"""os.kill, killpg, wait, waitpid, getppid, getpgid, getpgrp and getsid, and
the functions that read a wait status (#3615).

EXPECTED is CPython 3.14's output, with the rows <sys/wait.h> makes different
kept by platform: run this file with --emit to print this platform's.
OsChildProcessesTestCase compares every row.
"""

import gc
import os
import signal
import subprocess
import sys
import tempfile
import threading
import time

r = {}


def check(label, fn):
    r[label] = outcome(fn)


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return [type(e).__name__, str(e)]


def sh(command, **kw):
    return subprocess.Popen(['/bin/sh', '-c', command], **kw)


def sleeper():
    return subprocess.Popen(['/bin/sleep', '30'])


NO_SUCH_PID = 99999999

# Exit codes, signals, core dumps, stops, continues and what no process reports.
STATUSES = (0, 256, 768, 65280, 9, 15, 134, 137, 127, 255, 4479, 4991, 5247, 1407,
            65535, 65536, 131071, -1, -2, -300, -2**31, 2**31 - 1)


def macros(name):
    return lambda: [getattr(os, name)(s) for s in STATUSES]


BY_PLATFORM = ('WIFSTOPPED', 'WSTOPSIG', 'WIFCONTINUED', 'numbers', 'exit codes',
               'a stopped child', 'killpg of a negative group')
for name in ('WIFEXITED', 'WEXITSTATUS', 'WIFSIGNALED', 'WTERMSIG', 'WCOREDUMP',
             'WIFSTOPPED', 'WSTOPSIG', 'WIFCONTINUED'):
    check(name, macros(name))
check('exit codes', lambda: [outcome(lambda: os.waitstatus_to_exitcode(s)) for s in STATUSES])
check('numbers', lambda: [os.WNOHANG, os.WUNTRACED, os.WCONTINUED, os.WNOWAIT, os.WEXITED, os.WSTOPPED])
check('by keyword', lambda: [os.WIFEXITED(status=0), os.waitstatus_to_exitcode(status=256),
                             os.getpgid(pid=0) == os.getpgrp()])
for label, value in (('a float', 0.0), ('a str', 'a'), ('a big int', 2**40)):
    check('exit code of ' + label, lambda: os.waitstatus_to_exitcode(value))
    check('WIFEXITED of ' + label, lambda: os.WIFEXITED(value))
    check('kill of ' + label, lambda: os.kill(value, 0))
    check('getsid of ' + label, lambda: os.getsid(value))
    check('waitpid of ' + label, lambda: os.waitpid(value, 0))
check('exit code of nothing', lambda: os.waitstatus_to_exitcode())
check('a signal that is a str', lambda: os.kill(os.getpid(), 'a'))
check('a signal past ssize_t', lambda: os.kill(os.getpid(), 2**70))
check('a signal past int', lambda: os.kill(os.getpid(), 2**32))
check('killpg signal past int', lambda: os.killpg(NO_SUCH_PID, 2**40))


def ids():
    pid = os.getpid()
    return [os.getppid() > 0, os.getppid() != pid, os.getpgid(0) == os.getpgid(pid) == os.getpgrp(),
            os.getsid(0) == os.getsid(pid), type(os.getppid()).__name__]


check('ids', ids)


def child_ids():
    p = sleeper()
    try:
        return [os.getpgid(p.pid) == os.getpgrp(), os.getsid(p.pid) == os.getsid(0)]
    finally:
        p.kill()
        p.wait()


check('ids of a child', child_ids)


def ppid_in_the_child():
    out = subprocess.run(['/bin/sh', '-c', 'echo $PPID'], stdout=subprocess.PIPE).stdout
    return int(out) == os.getpid()


check("the child's parent", ppid_in_the_child)
check('getpgid of nobody', lambda: os.getpgid(NO_SUCH_PID))
check('getsid of nobody', lambda: os.getsid(NO_SUCH_PID))
check('kill of nobody', lambda: os.kill(NO_SUCH_PID, 0))
check('killpg of nobody', lambda: os.killpg(NO_SUCH_PID, 0))
check('killpg of a negative group', lambda: os.killpg(-5, 0))
check('signal 0 to itself', lambda: [os.kill(os.getpid(), 0), os.killpg(os.getpgrp(), 0), os.kill(0, 0)])
check('no such signal', lambda: os.kill(os.getpid(), 999))


def to_itself():
    got = []
    old = signal.signal(signal.SIGUSR1, lambda n, f: got.append([n == signal.SIGUSR1, f.f_code.co_name]))
    try:
        got.append(os.kill(os.getpid(), signal.SIGUSR1))
    finally:
        signal.signal(signal.SIGUSR1, old)
    return got


def to_itself_raising():
    def handler(n, f):
        raise KeyError('from the handler')
    old = signal.signal(signal.SIGUSR1, handler)
    try:
        os.kill(os.getpid(), signal.SIGUSR1)
    finally:
        signal.signal(signal.SIGUSR1, old)


check('a signal to itself', to_itself)
check('a handler that raises', to_itself_raising)

check('wait with no child', lambda: os.wait())
check('waitpid(-1) with no child', lambda: os.waitpid(-1, os.WNOHANG))
check('waitpid(0) with no child', lambda: os.waitpid(0, os.WNOHANG))
check('waitpid of nobody', lambda: os.waitpid(1, 0))
check('waitpid with no such option', lambda: os.waitpid(-1, 4))


def exits():
    p = sh('exit 3')
    pid, status = got = os.waitpid(p.pid, 0)
    return [type(got).__name__, pid == p.pid, status, os.waitstatus_to_exitcode(status),
            outcome(lambda: os.waitpid(p.pid, 0))]


def after_wait():
    p = sh('exit 3')
    return [p.wait(), outcome(lambda: os.waitpid(p.pid, 0))]


def without_waiting():
    p = sleeper()
    first = os.waitpid(p.pid, os.WNOHANG)
    sent = os.kill(p.pid, signal.SIGKILL)
    return [first, sent, os.waitpid(p.pid, 0)[1]]


def the_next_to_end():
    a, b = sh('exit 4'), sh('exit 4')
    got = {os.wait(), os.wait()}
    return [got == {(a.pid, 1024), (b.pid, 1024)}, outcome(os.wait)]


def by_group():
    p = sh('exit 5')
    first = os.waitpid(-os.getpgrp(), 0) == (p.pid, 1280)
    p = sh('exit 6')
    return [first, os.waitpid(0, 0) == (p.pid, 1536)]


def another_group():
    p = sh('exit 0')
    try:
        return outcome(lambda: os.waitpid(-NO_SUCH_PID, 0))
    finally:
        p.wait()


def stops_itself():
    return sh('kill -STOP $$; exec /bin/sleep 30')


def stopped():
    p = stops_itself()
    out = [os.waitpid(p.pid, os.WUNTRACED)[1], os.waitpid(p.pid, os.WUNTRACED | os.WNOHANG)]
    os.kill(p.pid, signal.SIGCONT)
    out.append(os.waitpid(p.pid, os.WCONTINUED)[1])
    p.kill()
    return out + [p.wait()]


def stopped_is_not_ended():
    p = stops_itself()
    time.sleep(0.2)
    out = [p.poll(), p.returncode]
    try:
        p.wait(timeout=0.05)
    except subprocess.TimeoutExpired:
        out.append('timed out')
    out.append(os.waitpid(p.pid, os.WUNTRACED)[0] == p.pid)
    p.kill()
    return out + [p.wait()]


def ended_but_not_waited_for():
    p = sh('exit 0')
    time.sleep(0.2)
    return [os.kill(p.pid, 0), os.kill(p.pid, signal.SIGTERM), p.wait(),
            p.send_signal(signal.SIGTERM), outcome(lambda: os.kill(p.pid, 0))]


def other_threads_run():
    p = sh('read x; exit 7', stdin=subprocess.PIPE)
    out = []
    t = threading.Thread(target=lambda: out.append(os.waitpid(p.pid, 0)[1]))
    t.start()
    time.sleep(0.05)
    out.append('meanwhile')
    p.stdin.close()
    t.join()
    return out


def dropped():
    """A Popen nobody keeps does not end its child."""
    name = tempfile.mktemp()
    sh('sleep 0.5; echo done > %s' % name)
    gc.collect()
    end = time.time() + 20
    while not (os.path.exists(name) and os.path.getsize(name)) and time.time() < end:
        time.sleep(0.05)
    with open(name) as f:
        text = f.read()
    os.remove(name)
    return text


for label, fn in (('a child that exits', exits), ('waitpid after wait', after_wait),
                  ('WNOHANG, then kill', without_waiting), ('wait takes either child', the_next_to_end),
                  ('waiting for a group', by_group), ('a group with no child', another_group),
                  ('a stopped child', stopped), ('stopped is not ended', stopped_is_not_ended),
                  ('ended but not waited for', ended_but_not_waited_for),
                  ('other threads run', other_threads_run), ('a dropped Popen', dropped)):
    check(label, fn)


EXPECTED = {
    'WIFEXITED': [True, True, True, True, False, False, False, False, False, False, False, False, False, False, False, True, False, False, False, False, True, False],
    'WEXITSTATUS': [0, 1, 3, 255, 0, 0, 0, 0, 0, 0, 17, 19, 20, 5, 255, 0, 255, 255, 255, 254, 0, 255],
    'WIFSIGNALED': [False, False, False, False, True, True, True, True, False, False, False, False, False, False, False, False, False, False, True, True, False, False],
    'WTERMSIG': [0, 0, 0, 0, 9, 15, 6, 9, 127, 127, 127, 127, 127, 127, 127, 0, 127, 127, 126, 84, 0, 127],
    'WCOREDUMP': [False, False, False, False, False, False, True, True, False, True, False, False, False, False, True, False, True, True, True, True, False, True],
    'by keyword': [True, 1, True],
    'exit code of a float': ['TypeError', "'float' object cannot be interpreted as an integer"],
    'WIFEXITED of a float': ['TypeError', "'float' object cannot be interpreted as an integer"],
    'kill of a float': ['TypeError', "'float' object cannot be interpreted as an integer"],
    'getsid of a float': ['TypeError', "'float' object cannot be interpreted as an integer"],
    'waitpid of a float': ['TypeError', "'float' object cannot be interpreted as an integer"],
    'exit code of a str': ['TypeError', "'str' object cannot be interpreted as an integer"],
    'WIFEXITED of a str': ['TypeError', "'str' object cannot be interpreted as an integer"],
    'kill of a str': ['TypeError', "'str' object cannot be interpreted as an integer"],
    'getsid of a str': ['TypeError', "'str' object cannot be interpreted as an integer"],
    'waitpid of a str': ['TypeError', "'str' object cannot be interpreted as an integer"],
    'exit code of a big int': ['OverflowError', 'Python int too large to convert to C int'],
    'WIFEXITED of a big int': ['OverflowError', 'Python int too large to convert to C int'],
    'kill of a big int': ['OverflowError', 'Python int too large to convert to C int'],
    'getsid of a big int': ['OverflowError', 'Python int too large to convert to C int'],
    'waitpid of a big int': ['OverflowError', 'Python int too large to convert to C int'],
    'exit code of nothing': ['TypeError', "waitstatus_to_exitcode() missing required argument 'status' (pos 1)"],
    'a signal that is a str': ['TypeError', "'str' object cannot be interpreted as an integer"],
    'a signal past ssize_t': ['OverflowError', 'Python int too large to convert to C ssize_t'],
    'a signal past int': None,
    'killpg signal past int': ['OverflowError', 'Python int too large to convert to C int'],
    'ids': [True, True, True, True, 'int'],
    'ids of a child': [True, True],
    "the child's parent": True,
    'getpgid of nobody': ['ProcessLookupError', '[Errno 3] No such process'],
    'getsid of nobody': ['ProcessLookupError', '[Errno 3] No such process'],
    'kill of nobody': ['ProcessLookupError', '[Errno 3] No such process'],
    'killpg of nobody': ['ProcessLookupError', '[Errno 3] No such process'],
    'signal 0 to itself': [None, None, None],
    'no such signal': ['OSError', '[Errno 22] Invalid argument'],
    'a signal to itself': [[True, 'to_itself'], None],
    'a handler that raises': ['KeyError', "'from the handler'"],
    'wait with no child': ['ChildProcessError', '[Errno 10] No child processes'],
    'waitpid(-1) with no child': ['ChildProcessError', '[Errno 10] No child processes'],
    'waitpid(0) with no child': ['ChildProcessError', '[Errno 10] No child processes'],
    'waitpid of nobody': ['ChildProcessError', '[Errno 10] No child processes'],
    'waitpid with no such option': ['OSError', '[Errno 22] Invalid argument'],
    'a child that exits': ['tuple', True, 768, 3, ['ChildProcessError', '[Errno 10] No child processes']],
    'waitpid after wait': [3, ['ChildProcessError', '[Errno 10] No child processes']],
    'WNOHANG, then kill': [(0, 0), None, 9],
    'wait takes either child': [True, ['ChildProcessError', '[Errno 10] No child processes']],
    'waiting for a group': [True, True],
    'a group with no child': ['ChildProcessError', '[Errno 10] No child processes'],
    'stopped is not ended': [None, None, 'timed out', True, -9],
    'ended but not waited for': [None, None, 0, None, ['ProcessLookupError', '[Errno 3] No such process']],
    'other threads run': ['meanwhile', 1792],
    'a dropped Popen': 'done\n',
}
EXPECTED.update({
    'WIFSTOPPED': [False, False, False, False, False, False, False, False, True, True, True, False, True, True, True, False, True, True, False, False, False, True],
    'WSTOPSIG': [0, 1, 3, 255, 0, 0, 0, 0, 0, 0, 17, 19, 20, 5, 255, 256, 511, -1, -1, -2, -8388608, 8388607],
    'WIFCONTINUED': [False, False, False, False, False, False, False, False, False, False, False, True, False, False, False, False, False, False, False, False, False, False],
    'exit codes': [0, 1, 3, 255, -9, -15, -6, -9, ['ValueError', 'process stopped by delivery of signal 0'], ['ValueError', 'process stopped by delivery of signal 0'], ['ValueError', 'process stopped by delivery of signal 17'], ['ValueError', 'invalid wait status: 4991'], ['ValueError', 'process stopped by delivery of signal 20'], ['ValueError', 'process stopped by delivery of signal 5'], ['ValueError', 'process stopped by delivery of signal 255'], 0, ['ValueError', 'process stopped by delivery of signal 511'], ['ValueError', 'process stopped by delivery of signal -1'], -126, -84, 0, ['ValueError', 'process stopped by delivery of signal 8388607']],
    'numbers': [1, 2, 16, 32, 4, 8],
    'killpg of a negative group': ['ProcessLookupError', '[Errno 3] No such process'],
    'a stopped child': [4479, (0, 0), 4991, -9],
} if sys.platform == 'darwin' else {
    'WIFSTOPPED': [False, False, False, False, False, False, False, False, True, False, True, True, True, True, False, False, False, False, False, False, False, False],
    'WSTOPSIG': [0, 1, 3, 255, 0, 0, 0, 0, 0, 0, 17, 19, 20, 5, 255, 0, 255, 255, 255, 254, 0, 255],
    'WIFCONTINUED': [False, False, False, False, False, False, False, False, False, False, False, False, False, False, True, False, False, False, False, False, False, False],
    'exit codes': [0, 1, 3, 255, -9, -15, -6, -9, ['ValueError', 'process stopped by delivery of signal 0'], ['ValueError', 'invalid wait status: 255'], ['ValueError', 'process stopped by delivery of signal 17'], ['ValueError', 'process stopped by delivery of signal 19'], ['ValueError', 'process stopped by delivery of signal 20'], ['ValueError', 'process stopped by delivery of signal 5'], ['ValueError', 'invalid wait status: 65535'], 0, ['ValueError', 'invalid wait status: 131071'], ['ValueError', 'invalid wait status: -1'], -126, -84, 0, ['ValueError', 'invalid wait status: 2147483647']],
    'numbers': [1, 2, 8, 16777216, 4, 2],
    'killpg of a negative group': ['OSError', '[Errno 22] Invalid argument'],
    'a stopped child': [4991, (0, 0), 65535, -9],
})


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in EXPECTED:
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in [k for k in r if k not in EXPECTED]:
            print('FAIL %s is not in EXPECTED' % extra)

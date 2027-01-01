"""What a child of subprocess and os.system starts with: its descriptors, session,
group, signals, directory and mask (#3635, #3900, #3904, #4091, #4092).

That it also gets the program's own standard streams needs a program of its own:
tests/scripts/test_grail_launcher.sh.

EXPECTED is CPython 3.14's output, printed by ``--emit``, and the same on macOS and
Linux; mismatches() is what SubprocessChildSetupTestCase asserts is empty.
"""

import os
import signal
import subprocess
import sys
import tempfile
from subprocess import DEVNULL, PIPE, STDOUT

r = {}


def check(label, fn):
    try:
        r[label] = fn()
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


def sh(command, **kw):
    return subprocess.run(['/bin/sh', '-c', command], **kw)


def out(command, **kw):
    return sh(command, stdout=PIPE, **kw).stdout


# ---- os.system

def decoded(status):
    return [os.WIFEXITED(status) and os.WEXITSTATUS(status),
            os.WIFSIGNALED(status) and os.WTERMSIG(status)]


check('system', lambda: [os.system('exit 0'), os.system('exit 3'), decoded(os.system('kill -9 $$'))])
check('system by keyword', lambda: os.system(command=b'exit 2'))
check('system of no such program', lambda: os.system('no_such_program_xyz 2>/dev/null') >> 8)
check('system of a NUL', lambda: os.system('a\0b'))
check('system of an int', lambda: os.system(3))
check('system leaves no child', lambda: os.waitpid(-1, os.WNOHANG))


# ---- the session and the group

def place(**kw):
    p = subprocess.Popen(['/bin/sleep', '60'], **kw)
    try:
        return [os.getsid(p.pid) == p.pid, os.getsid(p.pid) == os.getsid(0),
                os.getpgid(p.pid) == p.pid, os.getpgid(p.pid) == os.getpgrp()]
    finally:
        p.kill()
        p.wait()


check('a child', place)
check('start_new_session', lambda: place(start_new_session=True))
check('process_group', lambda: place(process_group=0))


# ---- descriptors

def written(inheritable, **kw):
    a, b = os.pipe()
    try:
        os.set_inheritable(b, inheritable)
        if kw.pop('passed', False):
            kw['pass_fds'] = (b,)
        # Not >&N: dash takes one digit there.
        code = sh('echo hi >/dev/fd/%d' % b, stderr=DEVNULL, **kw).returncode
        kept = os.get_inheritable(b)
        os.close(b)
        b = None
        return [code == 0, os.read(a, 10), kept]
    finally:
        os.close(a)
        if b is not None:
            os.close(b)


check('pass_fds', lambda: written(False, passed=True))
check('an inheritable descriptor', lambda: written(True))
check('close_fds=False', lambda: written(True, close_fds=False))
check('close_fds=False, not inheritable', lambda: written(False, close_fds=False))


def files():
    with tempfile.TemporaryFile() as f, tempfile.TemporaryFile() as g:
        f.write(b'input\n')
        f.seek(0)
        sh('cat; echo error >&2', stdin=f, stdout=g, stderr=STDOUT)
        g.seek(0)
        return g.read()


def descriptors():
    a, b = os.pipe()
    sh('echo one; echo two >&2', stdout=b, stderr=b)
    os.close(b)
    with open(a, 'rb') as f:
        return f.read()


check('files', files)
check('a descriptor', descriptors)


def not_open():
    try:
        sh('echo', stdout=987)
    except OSError as e:
        return e.errno


check('a descriptor that is not open', not_open)
check('an end of input', lambda: sh('read x; echo "$?"', stdin=DEVNULL, stdout=PIPE).stdout)


def closed_output():
    """A child that closes its output ends the read, though it goes on."""
    p = subprocess.Popen(['/bin/sh', '-c', 'echo x; exec >/dev/null; sleep 60'], stdout=PIPE)
    try:
        return [p.stdout.read(), p.poll()]
    finally:
        p.kill()
        p.wait()
        p.stdout.close()


check('output closed by the child', closed_output)


# ---- signals

def sent(name, **kw):
    return sh('kill -%s $$; echo alive' % name, stdout=PIPE, **kw).stdout


check('signals end a child', lambda: [sent(n) for n in
      ('INT', 'TERM', 'HUP', 'QUIT', 'USR1', 'USR2', 'ALRM', 'VTALRM', 'PIPE', 'XFSZ')])
check('restore_signals=False', lambda: [sent(n, restore_signals=False) for n in ('INT', 'PIPE', 'XFSZ')])


def with_handlers():
    before = [signal.signal(signal.SIGUSR1, lambda *a: None), signal.signal(signal.SIGUSR2, signal.SIG_IGN)]
    try:
        pid = os.posix_spawn('/bin/sh', ['sh', '-c', 'kill -USR2 $$; kill -USR1 $$'], os.environ)
        return [sent('USR1'), sent('USR2'), os.WTERMSIG(os.waitpid(pid, 0)[1]) == signal.SIGUSR1]
    finally:
        signal.signal(signal.SIGUSR1, before[0])
        signal.signal(signal.SIGUSR2, before[1])


check('handled and ignored', with_handlers)


# ---- the directory and the mask

def restored(fn):
    here = os.getcwd()
    mask = os.umask(0o22)
    try:
        got = fn()
        return [got, os.getcwd() == here, oct(os.umask(0o22))]
    finally:
        os.umask(mask)


check('cwd', lambda: restored(lambda: out('pwd', cwd='/')))
check('cwd and a relative program', lambda: restored(
    lambda: subprocess.run(['bin/echo', 'here'], cwd='/', stdout=PIPE).stdout))
check('no such cwd', lambda: restored(lambda: out('pwd', cwd='/no/such')))
check('a cwd that is a file', lambda: out('pwd', cwd='/etc/hosts'))
check('umask', lambda: restored(lambda: int(out('umask', umask=0o27), 8)))


# ---- a program that does not start

def refused(args, **kw):
    try:
        subprocess.Popen(args, **kw)
    except OSError as e:
        return [type(e).__name__, e.errno, e.filename]


check('not started', lambda: [refused(['no_such_program_xyz']), refused(['/no/such']), refused(['/etc/hosts']),
                              refused(['/']), refused('exit', cwd='/no/such', shell=True)])
check('and nothing is left', lambda: os.waitpid(-1, os.WNOHANG))


def waited_by_id():
    pid = os.posix_spawn('/bin/sh', ['sh', '-c', 'exit 7'], os.environ)
    got = os.waitid(os.P_PID, pid, os.WEXITED)
    try:
        os.waitpid(pid, 0)
    except ChildProcessError:
        return [got.si_pid == pid, got.si_status, 'reaped']


check('waitid', waited_by_id)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'system': [0, 768, [False, 9]],
    'system by keyword': 512,
    'system of no such program': 127,
    'system of a NUL': 'ValueError: embedded null byte',
    'system of an int': 'TypeError: expected str, bytes or os.PathLike object, not int',
    'system leaves no child': 'ChildProcessError: [Errno 10] No child processes',
    'a child': [False, True, False, True],
    'start_new_session': [True, False, True, False],
    'process_group': [False, True, True, False],
    'pass_fds': [True, b'hi\n', False],
    'an inheritable descriptor': [False, b'', True],
    'close_fds=False': [True, b'hi\n', True],
    'close_fds=False, not inheritable': [False, b'', False],
    'files': b'input\nerror\n',
    'a descriptor': b'one\ntwo\n',
    'a descriptor that is not open': 9,
    'an end of input': b'1\n',
    'output closed by the child': [b'x\n', None],
    'signals end a child': [b'', b'', b'', b'', b'', b'', b'', b'', b'', b''],
    'restore_signals=False': [b'', b'alive\n', b'alive\n'],
    'handled and ignored': [b'', b'alive\n', True],
    'cwd': [b'/\n', True, '0o22'],
    'cwd and a relative program': [b'here\n', True, '0o22'],
    'no such cwd': "FileNotFoundError: [Errno 2] No such file or directory: '/no/such'",
    'a cwd that is a file': "NotADirectoryError: [Errno 20] Not a directory: '/etc/hosts'",
    'umask': [23, True, '0o22'],
    'not started': [['FileNotFoundError', 2, 'no_such_program_xyz'], ['FileNotFoundError', 2, '/no/such'], ['PermissionError', 13, '/etc/hosts'], ['PermissionError', 13, '/'], ['FileNotFoundError', 2, '/no/such']],
    'and nothing is left': 'ChildProcessError: [Errno 10] No child processes',
    'waitid': [True, 7, 'reaped'],
}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in EXPECTED:
            print('%-4s %s: %r' % ('OK' if r.get(k) == EXPECTED[k] else 'FAIL', k, r.get(k)))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)

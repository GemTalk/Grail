"""os.posix_spawn, os.posix_spawnp and os.spawn* start programs (#3615).

posix_spawn hands the program, its arguments, its environment, a list of things
to do to its descriptors and a few attributes to the C library in one call.  The
os.spawn* functions are Python: CPython's fork and exec, and Grail's call
posix_spawn, since a database session cannot fork itself.  A program that cannot
be started is an error from posix_spawn, and a child that exits with 127 from
os.spawn*.

The rows also check that a child gets only the descriptors it should: CPython
opens every descriptor so that a child does not inherit it, and a database
session has some of its own.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import os
import signal
import sys
import tempfile
import threading
import time

r = {}
K = 'GRAIL_POSIX_SPAWN'
SH = '/bin/sh'
HERE = tempfile.mkdtemp()
OUT = os.path.join(HERE, 'out')
WRITE = os.O_WRONLY | os.O_CREAT | os.O_TRUNC


def attempt(f, *args, **kw):
    try:
        return f(*args, **kw)
    except Exception as e:
        return [type(e).__name__, str(e).replace('[1; 64]', '[1; 31]').replace(HERE, 'HERE')]


def row(name, f):
    r[name] = attempt(f)


def ended(pid):
    """The exit code of a child, or its signal negated."""
    got, status = os.waitpid(pid, 0)
    assert got == pid
    return os.waitstatus_to_exitcode(status)


def output(argv, env=None, actions=(), spawn=os.posix_spawn, path=None, **kw):
    """What a program writes, and its exit code."""
    pid = spawn(path or argv[0], argv, env,
                file_actions=[(os.POSIX_SPAWN_OPEN, 1, OUT, WRITE, 0o600), *actions], **kw)
    code = ended(pid)
    with open(OUT, 'rb') as f:
        return [f.read(), code]


def environment():
    os.environ[K] = 'inherited'
    try:
        show = [SH, '-c', 'printf %s "${' + K + '-unset}"']
        return [output(show), output(show, os.environ), output(show, {}),
                output(show, {K: 'caf\u00e9'}), output(show, {K.encode(): b'\xff'}),
                output(show, {K: '\udcff'})]
    finally:
        del os.environ[K]


def descriptors():
    other = os.path.join(HERE, 'other')
    a = output([SH, '-c', 'echo out; echo err >&2'], actions=[(os.POSIX_SPAWN_DUP2, 1, 2)])
    b = output([SH, '-c', 'echo out; echo err >&2'],
               actions=[(os.POSIX_SPAWN_OPEN, 2, other, WRITE, 0o640)])
    with open(other, 'rb') as f:
        b.append(f.read())
    b.append(oct(os.stat(other).st_mode & 0o777))
    c = output(['/bin/cat'], actions=[(os.POSIX_SPAWN_OPEN, 0, other, os.O_RDONLY, 0)])
    d = output([SH, '-c', '(echo x >&2) 2>/dev/null || echo closed'],
               actions=[(os.POSIX_SPAWN_CLOSE, 2)])
    return [a, b, c, d]


def numbers(argv=('/bin/ls', '/dev/fd')):
    return {int(n) for n in output(list(argv))[0].split()}


def given():
    """The descriptors above 2 that this process has open and a child inherits."""
    found = set()
    for n in range(3, 256):
        try:
            if os.get_inheritable(n):
                found.add(n)
        except OSError:
            pass
    return found


GIVEN = given()


def what_a_child_holds():
    # /bin/ls has the directory it is reading open too.  CPython also hands on
    # what the program that started it left open, as CI's runner does.  Grail (it
    # has no os.fork) must hand on nothing: what it finds open is the gem's.
    plain = numbers()
    if hasattr(os, 'fork'):
        plain -= GIVEN
    path = os.path.join(HERE, 'held')
    a, b = os.pipe()
    with open(path, 'w+') as f, open(path) as g:
        n, m = f.fileno(), g.fileno()
        kept = {a, b, n, m} & numbers()
        os.set_inheritable(a, True)
        os.set_inheritable(n, True)
        # A high number, which the program is not likely to open itself.
        high = os.dup2(b, 200)
        shared = {a, b, n, high} & numbers()
        os.set_inheritable(n, False)
        again = {n, high} & numbers()
        f.write('text')
        f.flush()
        os.set_inheritable(m, True)
        # Not ``cat <&N'': dash takes only one digit there.
        text = output(['/bin/cat', '/dev/fd/%d' % m])
        os.close(high)
    os.close(a)
    os.close(b)
    return [len(plain) <= 5, len(kept) < 4, {a, n, 200} <= shared, 200 in again, text]


def groups():
    show = [SH, '-c', 'ps -o pgid= -p $$; echo $$']

    def leads(**kw):
        out, code = output(show, **kw)
        group, pid = out.split()
        return [group == pid, int(group) == os.getpgrp(), code]
    return [leads(), leads(setpgroup=0), leads(setpgroup=os.getpgrp()), leads(setsid=True),
            leads(resetids=True)]


def signalled(number, **kw):
    """Send a signal to a cat this starts, then end its input."""
    a, b = os.pipe()
    pid = os.posix_spawn('/bin/cat', ['cat'], None,
                         file_actions=[(os.POSIX_SPAWN_DUP2, a, 0)], **kw)
    os.close(a)
    os.kill(pid, number)
    os.close(b)
    code = ended(pid)
    return signal.Signals(-code).name if code < 0 else code


def waited():
    seen = []
    pid = os.posix_spawn(SH, [SH, '-c', 'exit 5'], None)
    seen.append(os.wait() == (pid, 5 << 8))
    pid = os.posix_spawn(SH, [SH, '-c', 'exit 6'], None)
    seen.append(os.waitpid(-1, 0) == (pid, 6 << 8))
    seen.append(attempt(os.waitpid, pid, 0))
    a, b = os.pipe()
    pid = os.posix_spawn('/bin/cat', ['cat'], None,
                         file_actions=[(os.POSIX_SPAWN_DUP2, a, 0)])
    os.close(a)
    seen.append(os.waitpid(pid, os.WNOHANG))
    os.close(b)
    seen.append(ended(pid))
    return seen


def program(name, text, mode=0o700):
    path = os.path.join(HERE, name)
    with open(path, 'w') as f:
        f.write(text)
    os.chmod(path, mode)
    return path


def along_the_path():
    program('grail-spawn-me', '#!/bin/sh\nprintf "%s " "$@"\nexit 4\n')
    argv = ['grail-spawn-me', 'a b', "it's", '', '$HOME', '\u00e9']
    saved = os.environ['PATH']
    try:
        seen = [attempt(output, argv), attempt(output, argv, spawn=os.posix_spawnp)]
        os.environ['PATH'] = saved + os.pathsep + HERE
        seen += [attempt(output, argv), output(argv, spawn=os.posix_spawnp),
                 output(argv, path=os.path.join(HERE, argv[0])),
                 output(argv, path=os.fsencode(os.path.join(HERE, argv[0])))]
        # These write where this program does, so they run one that is silent.
        program('grail-spawn-me', '#!/bin/sh\nexit $#\n')
        seen += [os.spawnvp(os.P_WAIT, argv[0], argv), os.spawnlp(os.P_WAIT, argv[0], argv[0]),
                 os.spawnvpe(os.P_WAIT, argv[0], argv, {'PATH': HERE + ':/bin'}),
                 os.spawnlpe(os.P_WAIT, argv[0], argv[0], {'PATH': '/bin'}),
                 os.spawnv(os.P_WAIT, argv[0], argv)]
        return seen
    finally:
        os.environ['PATH'] = saved


def not_started():
    text = program('plain', 'exit 3\n', 0o600)
    return [attempt(os.posix_spawn, p, ['x'], None) for p in
            (os.path.join(HERE, 'missing'), text, HERE, os.path.join(text, 'x'), '')] + [
        attempt(os.posix_spawn, SH, [SH], None,
                file_actions=[(os.POSIX_SPAWN_OPEN, 0, '/nonexistent/x', os.O_RDONLY, 0)])[0]]


def spawn_functions():
    code = [SH, '-c', 'exit ${' + K + '-9}']
    seen = [os.spawnv(os.P_WAIT, SH, code), os.spawnve(os.P_WAIT, SH, code, {K: '7'}),
            os.spawnl(os.P_WAIT, SH, *code), os.spawnle(os.P_WAIT, SH, *code, {K: '8'}),
            os.spawnv(os.P_WAIT, os.path.join(HERE, 'missing'), ['x']),
            os.spawnve(os.P_WAIT, SH, code, {K: 7}),
            os.spawnv(os.P_WAIT, SH, (SH, 7))]
    pid = os.spawnv(os.P_NOWAIT, SH, code)
    seen.append(os.waitpid(pid, 0) == (pid, 9 << 8))
    pid = os.spawnv(os.P_NOWAIT, os.path.join(HERE, 'missing'), ['x'])
    seen.append(os.waitpid(pid, 0) == (pid, 127 << 8))
    return seen


def other_threads_run():
    # os.spawn* with P_WAIT waits for the program and not for the interpreter.
    path = os.path.join(HERE, 'go')

    def make():
        time.sleep(0.05)
        open(path, 'w').close()
    t = threading.Thread(target=make)
    t.start()
    code = os.spawnv(os.P_WAIT, SH, [
        SH, '-c', 'n=0; while [ ! -e "$0" ]; do sleep 0.02; n=$((n+1)); [ $n -gt 500 ] && exit 1; '
        'done; exit 0', path])
    t.join()
    return code


def refused(*args, **kw):
    return attempt(os.posix_spawn, *args, **kw)


def schedulers():
    """The scheduler option, which macOS does not have.  A priority of 1 is not
    one of SCHED_OTHER's, so the error shows that the system got it."""
    param = getattr(os, 'sched_param', int)
    ok = ['cat', '/proc/self/stat']
    answers = []
    for scheduler in ((0, param(0)), (None, param(0)), (0, param(1)), (None, param(1)), (), (0,),
                      (0, param(0), 1), (0, 0), (None, None), ('x', param(0)), (2 ** 40, param(0)),
                      (99, param(0)), (0, param('x')), (0, param(2 ** 40)), (0, param(2 ** 70))):
        got = attempt(output, ok, path='/bin/cat', scheduler=scheduler)
        # The fields after the name: the 40th is the priority, the 41st the policy.
        answers.append(got if isinstance(got[0], str)
                       else got[0].rpartition(b')')[2].split()[37:39])
    return answers


NONE = '/nonexistent/x'

row('arguments and exit code', lambda: output(
    [SH, '-c', 'printf "<%s>" "$@"; exit 3', 'x', 'a b', '', "it's", '"$HOME"', '\u00e9\n']))
row('environment', environment)
row('file actions', descriptors)
row('what a child holds', what_a_child_holds)
row('groups and sessions', groups)
row('signals', lambda: [
    signalled(signal.SIGTERM), signalled(signal.SIGTERM, setsigmask=[signal.SIGTERM]),
    signalled(signal.SIGTERM, setsigmask=[]), signalled(signal.SIGUSR1, setsigdef=[signal.SIGUSR1]),
    signalled(signal.SIGUSR2, setsigmask={signal.SIGUSR1}, setsigdef=())])
row('waiting', waited)
row('along $PATH', along_the_path)
row('not started', not_started)
row('os.spawn*', spawn_functions)
row('other threads run', other_threads_run)
row('spawn refusals', lambda: [
    attempt(os.spawnv, os.P_WAIT, SH, 'x'), attempt(os.spawnv, os.P_WAIT, SH, []),
    attempt(os.spawnv, os.P_WAIT, SH, ['']), attempt(os.spawnve, os.P_NOWAIT, SH, (), {}),
    attempt(os.spawnvp, os.P_WAIT, SH, None), attempt(os.spawnvpe, os.P_WAIT, SH, {}, {})])
row('argument refusals', lambda: [
    refused(), refused(SH, [SH]), refused(1, 2, 3, 4), attempt(os.posix_spawnp, 1, 2),
    refused(SH, [SH], {}, foo=1), refused(1, ['x'], {}), refused('a\0b', ['x'], {}),
    attempt(os.posix_spawnp, 1, ['x'], {}),
    refused(SH, 'x', {}), refused(SH, [], {}), refused(SH, (), {}), refused(SH, [3], {}),
    refused(SH, [''], {}), refused(SH, ['x\0'], {}), refused(SH, ['', 3], {})])
row('environment refusals', lambda: [
    refused(SH, ['x'], 3), refused(SH, ['x'], [3]), refused(SH, ['x'], {'a': 1}),
    refused(SH, ['x'], {1: 'a'}), refused(SH, ['x'], {'a=': 'b'}), refused(SH, ['x'], {'': 'b'}),
    refused(SH, ['x'], {'a': 'b\0'}), refused(NONE, ['x'], {'=a': 'b'})])
row('file action refusals', lambda: [
    refused(NONE, ['x'], {}, file_actions=actions) for actions in (
        None, 3, [3], [()], ['ab'], [[1, 2]], [(9, 1)], [('x', 1)], [(0, 1)],
        [(0, 1, 3, 4, 5)], [(0, 1, 'a\0', 0, 0)], [(0, 1, 'x', 2 ** 40, 3)], [(1,)], [(1, 'x')],
        [(1, -1)], [(1, 2 ** 40)], [(1, -2 ** 40)], [(2, 1)], [(2, 1, 'x')], [(2, 1, -1)])])
row('attribute refusals', lambda: [
    refused(NONE, ['x'], {}, **kw) for kw in (
        dict(setpgroup='x'), dict(setpgroup=2 ** 40), dict(resetids='x'), dict(setsid=[1]),
        dict(setsigmask=3), dict(setsigmask=None), dict(setsigmask=['a']), dict(setsigmask=[0]),
        dict(setsigmask=[99]), dict(setsigmask=[1.5]), dict(setsigmask=[2 ** 70]),
        dict(setsigmask=[True]), dict(setsigdef=[-1]), dict(setsigdef=3), dict(scheduler=3))])
if sys.platform == 'linux':
    row('scheduler', schedulers)
else:
    row('scheduler', lambda: [
        refused(NONE, ['x'], {}, scheduler=scheduler) for scheduler in ((), (0, 0), (None, 1))])

for name in os.listdir(HERE):
    os.unlink(os.path.join(HERE, name))
os.rmdir(HERE)

EXPECTED = {
    'arguments and exit code':
        [b'<a b><><it\'s><"$HOME"><\xc3\xa9\n>', 3],
    'environment':
        [[b'inherited', 0], [b'inherited', 0], [b'unset', 0], [b'caf\xc3\xa9', 0], [b'\xff', 0], [b'\xff', 0]],
    'file actions':
        [[b'out\nerr\n', 0], [b'out\n', 0, b'err\n', '0o640'], [b'err\n', 0], [b'', 0]],
    'what a child holds':
        [True, True, True, True, [b'text', 0]],
    'groups and sessions':
        [[False, True, 0], [True, False, 0], [False, True, 0], [True, False, 0], [False, True, 0]],
    'signals':
        ['SIGTERM', 0, 'SIGTERM', 'SIGUSR1', 'SIGUSR2'],
    'waiting':
        [True, True, ['ChildProcessError', '[Errno 10] No child processes'], (0, 0), 0],
    'along $PATH':
        [['FileNotFoundError', "[Errno 2] No such file or directory: 'grail-spawn-me'"], ['FileNotFoundError', "[Errno 2] No such file or directory: 'grail-spawn-me'"], ['FileNotFoundError', "[Errno 2] No such file or directory: 'grail-spawn-me'"], [b"a b it's  $HOME \xc3\xa9 ", 4], [b"a b it's  $HOME \xc3\xa9 ", 4], [b"a b it's  $HOME \xc3\xa9 ", 4], 5, 0, 5, 127, 127],
    'not started':
        [['FileNotFoundError', "[Errno 2] No such file or directory: 'HERE/missing'"], ['PermissionError', "[Errno 13] Permission denied: 'HERE/plain'"], ['PermissionError', "[Errno 13] Permission denied: 'HERE'"], ['NotADirectoryError', "[Errno 20] Not a directory: 'HERE/plain/x'"], ['FileNotFoundError', "[Errno 2] No such file or directory: ''"], 'FileNotFoundError'],
    'os.spawn*':
        [9, 7, 9, 8, 127, 127, 127, True, True],
    'other threads run':
        0,
    'spawn refusals':
        [['TypeError', 'argv must be a tuple or a list'], ['ValueError', 'argv first element cannot be empty'], ['ValueError', 'argv first element cannot be empty'], ['ValueError', 'argv first element cannot be empty'], ['TypeError', 'argv must be a tuple or a list'], ['TypeError', 'argv must be a tuple or a list']],
    'argument refusals':
        [['TypeError', 'posix_spawn() takes exactly 3 positional arguments (0 given)'], ['TypeError', 'posix_spawn() takes exactly 3 positional arguments (2 given)'], ['TypeError', 'posix_spawn() takes exactly 3 positional arguments (4 given)'], ['TypeError', 'posix_spawnp() takes exactly 3 positional arguments (2 given)'], ['TypeError', "posix_spawn() got an unexpected keyword argument 'foo'"], ['TypeError', 'posix_spawn: path should be string, bytes or os.PathLike, not int'], ['ValueError', 'posix_spawn: embedded null character in path'], ['TypeError', 'posix_spawnp: path should be string, bytes or os.PathLike, not int'], ['TypeError', 'posix_spawn: argv must be a tuple or list'], ['ValueError', 'posix_spawn: argv must not be empty'], ['ValueError', 'posix_spawn: argv must not be empty'], ['TypeError', 'expected str, bytes or os.PathLike object, not int'], ['ValueError', 'posix_spawn: argv first element cannot be empty'], ['ValueError', 'embedded null byte'], ['TypeError', 'expected str, bytes or os.PathLike object, not int']],
    'environment refusals':
        [['TypeError', 'posix_spawn: environment must be a mapping object or None'], ['AttributeError', "'list' object has no attribute 'keys'"], ['TypeError', 'expected str, bytes or os.PathLike object, not int'], ['TypeError', 'expected str, bytes or os.PathLike object, not int'], ['ValueError', 'illegal environment variable name'], ['ValueError', 'illegal environment variable name'], ['ValueError', 'embedded null byte'], ['FileNotFoundError', "[Errno 2] No such file or directory: '/nonexistent/x'"]],
    'file action refusals':
        [['FileNotFoundError', "[Errno 2] No such file or directory: '/nonexistent/x'"], ['TypeError', 'file_actions must be a sequence or None'], ['TypeError', 'Each file_actions element must be a non-empty tuple'], ['TypeError', 'Each file_actions element must be a non-empty tuple'], ['TypeError', 'Each file_actions element must be a non-empty tuple'], ['TypeError', 'Each file_actions element must be a non-empty tuple'], ['TypeError', 'Unknown file_actions identifier'], ['TypeError', "'str' object cannot be interpreted as an integer"], ['TypeError', 'A open file_action tuple must have 5 elements'], ['TypeError', 'expected str, bytes or os.PathLike object, not int'], ['ValueError', 'embedded null byte'], ['OverflowError', 'signed integer is greater than maximum'], ['TypeError', 'A close file_action tuple must have 2 elements'], ['TypeError', "'str' object cannot be interpreted as an integer"], ['OSError', '[Errno 9] Bad file descriptor'], ['OverflowError', 'signed integer is greater than maximum'], ['OverflowError', 'signed integer is less than minimum'], ['TypeError', 'A dup2 file_action tuple must have 3 elements'], ['TypeError', "'str' object cannot be interpreted as an integer"], ['OSError', '[Errno 9] Bad file descriptor']],
    'attribute refusals':
        [['TypeError', "'str' object cannot be interpreted as an integer"], ['OverflowError', 'Python int too large to convert to C int'], ['FileNotFoundError', "[Errno 2] No such file or directory: '/nonexistent/x'"], ['FileNotFoundError', "[Errno 2] No such file or directory: '/nonexistent/x'"], ['TypeError', "'int' object is not iterable"], ['TypeError', "'NoneType' object is not iterable"], ['TypeError', "'str' object cannot be interpreted as an integer"], ['ValueError', 'signal number 0 out of range [1; 31]'], ['ValueError', 'signal number 99 out of range [1; 31]'], ['TypeError', "'float' object cannot be interpreted as an integer"], ['ValueError', 'signal number -1 out of range [1; 31]'], ['FileNotFoundError', "[Errno 2] No such file or directory: '/nonexistent/x'"], ['ValueError', 'signal number -1 out of range [1; 31]'], ['TypeError', "'int' object is not iterable"], ['TypeError', 'posix_spawn: scheduler must be a tuple or None']],
}
if sys.platform == 'linux':
    EXPECTED['scheduler'] = [[b'0', b'0'], [b'0', b'0'], ['OSError', "[Errno 22] Invalid argument: '/bin/cat'"], ['OSError', "[Errno 22] Invalid argument: '/bin/cat'"], ['TypeError', 'A scheduler tuple must have two elements'], ['TypeError', 'A scheduler tuple must have two elements'], ['TypeError', 'A scheduler tuple must have two elements'], ['TypeError', 'must have a sched_param object'], ['TypeError', 'must have a sched_param object'], ['TypeError', "'str' object cannot be interpreted as an integer"], ['OverflowError', 'Python int too large to convert to C int'], ['OSError', '[Errno 22] Invalid argument'], ['TypeError', "'str' object cannot be interpreted as an integer"], ['OverflowError', 'sched_priority out of range'], ['OverflowError', 'Python int too large to convert to C long']]
else:
    EXPECTED['scheduler'] = 3 * [
        ['NotImplementedError', 'The scheduler option is not supported in this system.']]

RESULTS = {name: r.get(name) == EXPECTED[name] for name in EXPECTED}
RESULTS['every row has an expected value'] = set(r) == set(EXPECTED)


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

"""Popen's pipes are streams that wait for the child, and communicate() reads
them to their end (#3648); stderr=STDOUT keeps the order the child wrote in;
Popen(list, shell=True) passes the rest of the list to the shell (#3637).

EXPECTED is CPython 3.14's output: run this file with --emit to print it.
PopenPipesTestCase compares every row.
"""

import gc
import io
import os
import subprocess
import sys
import tempfile
import threading
import time

PIPE, STDOUT = subprocess.PIPE, subprocess.STDOUT
r = {}


def check(label, fn):
    r[label] = outcome(fn)


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return [type(e).__name__, str(e)]


def sh(command, **kw):
    kw.setdefault('stdout', PIPE)
    return subprocess.Popen(command, shell=True, **kw)


def using(command, fn, **kw):
    # fn of the child, which has then ended and closed its streams.
    with sh(command, **kw) as p:
        return fn(p)


LATE = 'sleep 0.1; echo one; sleep 0.1; echo two'

check('read', lambda: using(LATE, lambda p: p.stdout.read()))
check('read some', lambda: using(LATE, lambda p: [p.stdout.read(2), p.stdout.read(5), p.stdout.read(9), p.stdout.read()]))
check('readline', lambda: using(LATE, lambda p: [p.stdout.readline(), p.stdout.readline(), p.stdout.readline()]))
check('readlines', lambda: using(LATE, lambda p: p.stdout.readlines()))
check('lines', lambda: using(LATE, lambda p: list(p.stdout)))
check('text lines', lambda: using(LATE, lambda p: list(p.stdout), text=True))
check('stderr', lambda: using('sleep 0.1; echo oops >&2', lambda p: [p.stderr.read(), p.stdout.read()], stderr=PIPE))
check('read before the end', lambda: using('echo one; sleep 5', lambda p: [p.stdout.readline(), p.poll(), p.kill()]))
check('a read after wait', lambda: using('echo one', lambda p: [p.wait(), p.stdout.read(), p.stdout.read()]))
check('newlines', lambda: using(r"printf 'a\r\nb\rc\n'", lambda p: p.stdout.read(), text=True))
check('newlines of communicate', lambda: using(r"printf 'a\r\nb\rc\n'; printf 'x\r\n' >&2",
                                               lambda p: p.communicate(), text=True, stderr=PIPE))
check('encoding', lambda: using(r"printf '\351'", lambda p: p.stdout.read(), encoding='latin-1'))
check('errors', lambda: using(r"printf 'a\377'", lambda p: p.stdout.read(), encoding='ascii', errors='replace'))
check('a decoding error', lambda: using(r"printf '\377'", lambda p: p.stdout.read(), encoding='utf-8'))


def types(**kw):
    kw = {'stdin': PIPE, 'stderr': PIPE, **kw}
    return lambda: using(':', lambda p: [
        type(s).__name__ for s in (p.stdin, p.stdout, p.stderr)], **kw)


check('stream types', types())
check('unbuffered types', types(bufsize=0))
check('text types', types(text=True))
check('no pipes', lambda: using(':', lambda p: [p.stdin, p.stdout, p.stderr], stdout=subprocess.DEVNULL))
check('modes', lambda: using(':', lambda p: [p.stdin.mode, p.stdin.writable(), p.stdin.readable(),
                                             p.stdout.mode, p.stdout.readable(), p.stdout.seekable()], stdin=PIPE))
check('fileno', lambda: using('echo hi', lambda p: [p.stdout.fileno() > 2, os.read(p.stdout.fileno(), 9)]))
check('a bufsize that is not an int', lambda: sh(':', bufsize='1'))
check('the stream outlives the Popen', lambda: sh('sleep 0.1; echo hi').stdout.read())
check('closed after with', lambda: [s.closed for s in using(':', lambda p: (p.stdin, p.stdout), stdin=PIPE)])
# The type only: CPython's C and Python io word this differently.
check('read of a closed stream', lambda: outcome(using(':', lambda p: p.stdout).read)[0])


def talk(p):
    said = []
    for word in ('one', 'two'):
        p.stdin.write(word + '\n')
        p.stdin.flush()
        said.append(p.stdout.readline())
    p.stdin.close()
    return said + [p.stdout.read(), p.wait()]


check('a conversation', lambda: using('while read x; do echo got $x; done; echo end', talk, stdin=PIPE, text=True))
check('line buffered', lambda: using('read x; echo got $x', lambda p: [p.stdin.write('hi\n'), p.stdout.readline()],
                                     stdin=PIPE, text=True, bufsize=1))
check('stdin waits for a flush', lambda: using('read x; echo got $x', lambda p: [
    p.stdin.write(b'hi\n'), p.stdin.flush(), p.stdout.read()], stdin=PIPE))
check('str to a binary stdin', lambda: using('cat', lambda p: p.stdin.write('x'), stdin=PIPE))
check('closing stdin ends the input', lambda: using('cat; echo end', lambda p: [p.stdin.close(), p.stdout.read()], stdin=PIPE))
check('writing to a child that has ended', lambda: using('exit 3', lambda p: [
    p.wait(), outcome(lambda: (p.stdin.write(b'x' * 10), p.stdin.flush())), outcome(p.stdin.close)], stdin=PIPE))

BIG = b'0123456789abcde\n' * 20000
check('communicate', lambda: using(LATE, lambda p: [p.communicate(), p.returncode, p.stdout.closed]))
check('communicate both', lambda: using('echo a; echo b >&2; exit 4', lambda p: [p.communicate(), p.returncode], stderr=PIPE))
check('communicate a big input', lambda: using('cat', lambda p: p.communicate(BIG)[0] == BIG, stdin=PIPE, stderr=PIPE))
check('big output on both', lambda: using(
    'i=0; while [ $i -lt 3000 ]; do echo 0123456789012345678901234567890123456789; '
    'echo 0123456789012345678901234567890123456789 >&2; i=$((i+1)); done',
    lambda p: [len(s) for s in p.communicate()], stderr=PIPE))
check('communicate only input', lambda: using('cat >/dev/null; exit 5', lambda p: [p.communicate(b'x'), p.returncode],
                                              stdin=PIPE, stdout=None))
check('communicate reads what a line left', lambda: using(LATE, lambda p: [p.stdout.readline(), p.communicate()]))
check('input to a child that does not read', lambda: using('echo hi', lambda p: p.communicate(BIG), stdin=PIPE))
check('communicate after a write', lambda: using('cat', lambda p: [p.stdin.write(b'a'), p.communicate(b'b')], stdin=PIPE))
check('communicate after closing stdin', lambda: using('cat', lambda p: [
    p.stdin.write(b'a'), p.stdin.close(), p.communicate()], stdin=PIPE))
check('input after closing stdin', lambda: using('cat', lambda p: [p.stdin.close(), p.communicate(b'b')], stdin=PIPE))
check('text communicate', lambda: using('cat', lambda p: p.communicate('h\u00e9\n'), stdin=PIPE, encoding='utf-8'))
check('communicate twice', lambda: using('echo hi', lambda p: [p.communicate(), outcome(p.communicate)[0]]))
check('communicate twice, both', lambda: using('echo hi', lambda p: [p.communicate(), outcome(p.communicate)], stderr=PIPE))
check('input after a timeout', lambda: using('sleep 0.3', lambda p: [
    outcome(lambda: p.communicate(timeout=0.05)), outcome(lambda: p.communicate(b'x'))], stdin=PIPE))
check('a grandchild holds the pipe', lambda: using('(sleep 0.3; echo late) & echo now', lambda p: p.communicate(), stderr=PIPE))


def timed_out(p):
    try:
        p.communicate(timeout=0.3)
    except subprocess.TimeoutExpired as e:
        return [e.output, e.stderr, e.timeout, p.communicate()]


check('a timeout keeps the output', lambda: using('echo one; sleep 0.6; echo two', timed_out))
check('a timeout, in text mode', lambda: using('echo one; sleep 0.6; echo two', timed_out, text=True))


def timed_run():
    try:
        subprocess.run('echo one; exec sleep 5', shell=True, capture_output=True, timeout=0.3)
    except subprocess.TimeoutExpired as e:
        return [e.output, e.stderr, e.stdout, str(e)]


check('run with a timeout', timed_run)

MIXED = 'echo 1; echo 2 >&2; echo 3; echo 4 >&2'
check('stderr=STDOUT', lambda: using(MIXED, lambda p: [p.stderr, p.communicate()], stderr=STDOUT))
check('stderr=STDOUT, read', lambda: using(MIXED, lambda p: p.stdout.read(), stderr=STDOUT, text=True))
check('stderr=STDOUT, cwd and env', lambda: using('pwd; echo $A >&2; pwd', lambda p: p.stdout.read(), stderr=STDOUT,
                                                  cwd='/', env={'A': 'b c'}))
check('stderr=STDOUT, a list', lambda: subprocess.run(
    ['/bin/sh', '-c', 'echo "$1" >&2; echo "$2"', 'x', 'a  b', "it's"], stdout=PIPE, stderr=STDOUT).stdout)
check('stderr=STDOUT, no such program', lambda: subprocess.Popen(['/no/such'], stdout=PIPE, stderr=STDOUT))
check('getoutput', lambda: subprocess.getstatusoutput(MIXED))

check('shell with a list', lambda: subprocess.run(['echo $0 $1', 'a', 'b c'], shell=True, stdout=PIPE).stdout)
check('shell with a list of one', lambda: subprocess.run(['echo hi'], shell=True, stdout=PIPE).stdout)
check('shell with a tuple', lambda: subprocess.run(('exit $1', 'x', '7'), shell=True).returncode)


def others_run():
    # A thread that reads must not stop the one that feeds it.
    got = []
    with sh('cat', stdin=PIPE) as p:
        reader = threading.Thread(target=lambda: got.append(p.stdout.read()))
        reader.start()
        time.sleep(0.05)
        p.stdin.write(b'fed')
        p.stdin.close()
        reader.join()
    return got


check('other threads run', others_run)


def dropped():
    # Its streams stay open while the child runs, so it can still write.
    with tempfile.TemporaryDirectory() as d:
        path = os.path.join(d, 'f')
        p = subprocess.Popen('sleep 0.2; echo x && echo done >' + path, shell=True, stdin=PIPE, stdout=PIPE)
        del p
        for _ in range(100):
            gc.collect()
            if os.path.exists(path) and os.path.getsize(path):
                break
            time.sleep(0.02)
        with open(path) as f:
            return f.read()


check('a dropped Popen keeps its streams', dropped)


def text_over_stdin(p):
    f = io.TextIOWrapper(p.stdin, encoding='utf-8')
    return [f.write('h\u00e9'), f.close(), p.stdin.closed, p.stdout.read()]


check('TextIOWrapper over stdin', lambda: using('cat', text_over_stdin, stdin=PIPE))
check('a timeout of a list', lambda: str(subprocess.TimeoutExpired(['a', 'b'], 1)))

EXPECTED = {
    'read': b'one\ntwo\n',
    'read some': [b'on', b'e\ntwo', b'\n', b''],
    'readline': [b'one\n', b'two\n', b''],
    'readlines': [b'one\n', b'two\n'],
    'lines': [b'one\n', b'two\n'],
    'text lines': ['one\n', 'two\n'],
    'stderr': [b'oops\n', b''],
    'read before the end': [b'one\n', None, None],
    'a read after wait': [0, b'one\n', b''],
    'newlines': 'a\nb\nc\n',
    'newlines of communicate': ('a\nb\nc\n', 'x\n'),
    'encoding': 'é',
    'errors': 'a�',
    'a decoding error': ['UnicodeDecodeError', "'utf-8' codec can't decode byte 0xff in position 0: invalid start byte"],
    'stream types': ['BufferedWriter', 'BufferedReader', 'BufferedReader'],
    'unbuffered types': ['FileIO', 'FileIO', 'FileIO'],
    'text types': ['TextIOWrapper', 'TextIOWrapper', 'TextIOWrapper'],
    'no pipes': [None, None, None],
    'modes': ['wb', True, False, 'rb', True, False],
    'fileno': [True, b'hi\n'],
    'a bufsize that is not an int': ['TypeError', 'bufsize must be an integer'],
    'the stream outlives the Popen': b'hi\n',
    'closed after with': [True, True],
    'read of a closed stream': 'ValueError',
    'a conversation': ['got one\n', 'got two\n', 'end\n', 0],
    'line buffered': [3, 'got hi\n'],
    'stdin waits for a flush': [3, None, b'got hi\n'],
    'str to a binary stdin': ['TypeError', "a bytes-like object is required, not 'str'"],
    'closing stdin ends the input': [None, b'end\n'],
    'writing to a child that has ended': [3, ['BrokenPipeError', '[Errno 32] Broken pipe'], ['BrokenPipeError', '[Errno 32] Broken pipe']],
    'communicate': [(b'one\ntwo\n', None), 0, True],
    'communicate both': [(b'a\n', b'b\n'), 4],
    'communicate a big input': True,
    'big output on both': [123000, 123000],
    'communicate only input': [(None, None), 5],
    'communicate reads what a line left': [b'one\n', (b'two\n', None)],
    'input to a child that does not read': (b'hi\n', None),
    'communicate after a write': [1, (b'ab', None)],
    'communicate after closing stdin': [1, None, (b'a', None)],
    'input after closing stdin': [None, (b'', None)],
    'text communicate': ('hé\n', None),
    'communicate twice': [(b'hi\n', None), 'ValueError'],
    'communicate twice, both': [(b'hi\n', b''), (b'hi\n', b'')],
    'input after a timeout': [['TimeoutExpired', "Command 'sleep 0.3' timed out after 0.05 seconds"], ['ValueError', 'Cannot send input after starting communication']],
    'a grandchild holds the pipe': (b'now\nlate\n', b''),
    'a timeout keeps the output': [b'one\n', None, 0.3, (b'one\ntwo\n', None)],
    'a timeout, in text mode': [b'one\n', None, 0.3, ('one\ntwo\n', None)],
    'run with a timeout': [b'one\n', None, b'one\n', "Command 'echo one; exec sleep 5' timed out after 0.3 seconds"],
    'stderr=STDOUT': [None, (b'1\n2\n3\n4\n', None)],
    'stderr=STDOUT, read': '1\n2\n3\n4\n',
    'stderr=STDOUT, cwd and env': b'/\nb c\n/\n',
    'stderr=STDOUT, a list': b"a  b\nit's\n",
    'stderr=STDOUT, no such program': ['FileNotFoundError', "[Errno 2] No such file or directory: '/no/such'"],
    'getoutput': (0, '1\n2\n3\n4'),
    'shell with a list': b'a b c\n',
    'shell with a list of one': b'hi\n',
    'shell with a tuple': 7,
    'other threads run': [b'fed'],
    'a dropped Popen keeps its streams': 'done\n',
    'TextIOWrapper over stdin': [2, None, True, b'h\xc3\xa9'],
    'a timeout of a list': "Command '['a', 'b']' timed out after 1 seconds",
}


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

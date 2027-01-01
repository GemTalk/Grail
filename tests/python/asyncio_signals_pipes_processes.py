"""asyncio's signal handlers, pipes and subprocesses (#4052).

They are CPython's unix_events.py and base_subprocess.py, over Grail's signal,
os and subprocess.  A signal here is one that the program sends itself with
os.kill, or sends to a child that it started.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
AsyncioSignalsPipesProcessesTestCase asserts is empty.
"""

import asyncio
import os
import signal
import sys
from asyncio.subprocess import DEVNULL, PIPE, STDOUT

r = {}
LIMIT = 60


def t(label, coroutine_function):
    async def limited():
        async with asyncio.timeout(LIMIT):
            return await coroutine_function()
    try:
        r[label] = repr(asyncio.run(limited()))
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


def refusal(thunk):
    try:
        return thunk()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def myself(signum):
    os.kill(os.getpid(), signum)


# ---- signals

async def a_handler_runs_in_the_loop():
    loop = asyncio.get_running_loop()
    got = asyncio.Queue()
    loop.add_signal_handler(signal.SIGUSR1, got.put_nowait, 'first')
    loop.add_signal_handler(signal.SIGUSR2, lambda: got.put_nowait(asyncio.get_running_loop() is loop))
    loop.call_later(0.01, myself, signal.SIGUSR1)
    answers = [await got.get()]
    myself(signal.SIGUSR2)
    answers.append(got.empty())
    answers.append(await got.get())
    loop.add_signal_handler(signal.SIGUSR1, got.put_nowait, 'second')
    myself(signal.SIGUSR1)
    myself(signal.SIGUSR1)
    return answers + [await got.get(), await got.get()]


async def removing_a_handler():
    loop = asyncio.get_running_loop()
    loop.add_signal_handler(signal.SIGUSR1, print)
    loop.add_signal_handler(signal.SIGINT, print)
    return [
        signal.getsignal(signal.SIGUSR1) is signal.SIG_DFL,
        loop.remove_signal_handler(signal.SIGUSR1),
        loop.remove_signal_handler(signal.SIGUSR1),
        signal.getsignal(signal.SIGUSR1) is signal.SIG_DFL,
        loop.remove_signal_handler(signal.SIGINT),
        signal.getsignal(signal.SIGINT) is signal.default_int_handler]


async def a_handler_that_raises():
    loop = asyncio.get_running_loop()
    seen = loop.create_future()
    loop.set_exception_handler(
        lambda loop, context: seen.set_result(repr(context['exception'])))
    loop.add_signal_handler(signal.SIGUSR1, lambda: 1 / 0)
    myself(signal.SIGUSR1)
    return await seen


async def refused_handlers():
    loop = asyncio.get_running_loop()

    async def coroutine():
        pass
    return [
        refusal(lambda: loop.add_signal_handler(signal.SIGUSR1, coroutine)),
        refusal(lambda: loop.add_signal_handler('SIGUSR1', print)),
        refusal(lambda: loop.add_signal_handler(1000, print)),
        refusal(lambda: loop.add_signal_handler(signal.SIGKILL, print)),
        refusal(lambda: loop.remove_signal_handler(signal.SIGKILL))]


t('a handler runs in the loop', a_handler_runs_in_the_loop)
t('removing a handler', removing_a_handler)
t('a handler that raises', a_handler_that_raises)
t('refused handlers', refused_handlers)


async def a_handler_is_left():
    asyncio.get_running_loop().add_signal_handler(signal.SIGUSR1, print)


t('a handler is left', a_handler_is_left)
r['closing the loop removes it'] = repr(signal.getsignal(signal.SIGUSR1) is signal.SIG_DFL)


# ---- pipes

async def a_pair():
    loop = asyncio.get_running_loop()
    a, b = os.pipe()
    reader = asyncio.StreamReader()
    reading, _ = await loop.connect_read_pipe(
        lambda: asyncio.StreamReaderProtocol(reader), open(a, 'rb', 0))
    writing, protocol = await loop.connect_write_pipe(
        lambda: asyncio.StreamReaderProtocol(asyncio.StreamReader()), open(b, 'wb', 0))
    return reader, reading, writing, protocol


async def through_a_pipe():
    reader, reading, writing, protocol = await a_pair()
    writing.write(b'one\ntwo\n')
    answers = [await reader.readline(), await reader.readline()]
    writer = asyncio.StreamWriter(writing, protocol, None, asyncio.get_running_loop())
    big = bytes(range(256)) * 2000
    writer.write(big)
    size = writing.get_write_buffer_size()
    got = await reader.readexactly(len(big))
    await writer.drain()
    writing.write_eof()
    return answers + [size > 0, got == big, await reader.read(), reading.is_closing()]


async def a_reader_that_goes():
    reader, reading, writing, protocol = await a_pair()
    reading.close()
    for _ in range(100):
        if writing.is_closing():
            break
        await asyncio.sleep(0.01)
    return [writing.is_closing(), writing.can_write_eof()]


async def not_a_pipe():
    loop = asyncio.get_running_loop()
    with open(__file__, 'rb', 0) as f:
        try:
            await loop.connect_read_pipe(asyncio.Protocol, f)
        except ValueError as e:
            return str(e)


t('through a pipe', through_a_pipe)
t('a reader that goes', a_reader_that_goes)
t('not a pipe', not_a_pipe)


# ---- subprocesses

async def communicate():
    p = await asyncio.create_subprocess_exec('/bin/cat', stdin=PIPE, stdout=PIPE)
    big = b'0123456789' * 20000
    out, err = await p.communicate(big)
    return [out == big, err, p.returncode, await p.wait()]


async def shell():
    p = await asyncio.create_subprocess_shell(
        'echo out; echo err >&2; exit 3', stdout=PIPE, stderr=PIPE)
    both = await asyncio.create_subprocess_shell(
        'echo out; echo err >&2', stdout=PIPE, stderr=STDOUT)
    none = await asyncio.create_subprocess_shell('cat; echo out', stdin=DEVNULL, stdout=DEVNULL)
    return [await p.communicate(), p.returncode, await both.communicate(),
            await none.wait(), none.stdout]


async def a_conversation():
    p = await asyncio.create_subprocess_exec(
        '/bin/sh', '-c', 'while read line; do echo "got $line"; done', stdin=PIPE, stdout=PIPE)
    answers = []
    for word in (b'one', b'two'):
        p.stdin.write(word + b'\n')
        await p.stdin.drain()
        answers.append(await p.stdout.readline())
    p.stdin.close()
    await p.stdin.wait_closed()
    return answers + [await p.stdout.read(), await p.wait()]


async def ended_by_a_signal():
    answers = []
    for end in (lambda p: p.terminate(), lambda p: p.kill(),
                # Not SIGINT: a child of Grail's ignores it (#3635).
                lambda p: p.send_signal(signal.SIGUSR1)):
        p = await asyncio.create_subprocess_exec('/bin/sleep', '60')
        answers.append(p.returncode)
        end(p)
        answers.append(signal.Signals(-await p.wait()).name)
    answers.append(refusal(p.terminate))
    return answers


async def a_time_limit():
    p = await asyncio.create_subprocess_exec('/bin/sleep', '60', stdout=PIPE)
    try:
        await asyncio.wait_for(p.communicate(), 0.1)
    except TimeoutError:
        p.kill()
        return ['out of time', await p.wait()]


async def many_at_once():
    async def one(n):
        p = await asyncio.create_subprocess_exec('/bin/sh', '-c', 'sleep 0.2; exit %d' % n)
        return await p.wait()
    return await asyncio.gather(*map(one, range(6)))


async def environment_and_directory():
    p = await asyncio.create_subprocess_exec(
        '/bin/sh', '-c', 'echo "$WORD"; pwd', stdout=PIPE, env={'WORD': 'mine'}, cwd='/')
    return await p.communicate()


async def refused():
    answers = []
    for make in (lambda: asyncio.create_subprocess_exec('/no/such/program'),
                 lambda: asyncio.create_subprocess_exec('/bin/cat', text=True),
                 lambda: asyncio.create_subprocess_shell(['/bin/cat']),
                 lambda: asyncio.create_subprocess_exec('/bin/cat', bufsize=1)):
        try:
            await make()
        except Exception as e:
            answers.append('%s: %s' % (type(e).__name__, e))
    return answers


async def protocol_events():
    loop = asyncio.get_running_loop()
    events = []

    class Protocol(asyncio.SubprocessProtocol):
        def __init__(self):
            self.done = loop.create_future()

        def connection_made(self, transport):
            events.append('made')

        def pipe_data_received(self, fd, data):
            events.append((fd, data))

        def pipe_connection_lost(self, fd, exc):
            events.append(('lost', fd, exc))

        def process_exited(self):
            events.append('exited')

        def connection_lost(self, exc):
            self.done.set_result(exc)

    transport, protocol = await loop.subprocess_exec(
        Protocol, '/bin/sh', '-c', 'echo hi', stdin=None, stderr=None)
    answers = [transport.get_pid() > 0, transport.get_pipe_transport(0)]
    answers += [await protocol.done, events[0], sorted(map(repr, events[1:])),
                transport.get_returncode()]
    return answers


t('communicate', communicate)
t('a shell command', shell)
t('a conversation', a_conversation)
t('ended by a signal', ended_by_a_signal)
t('a time limit', a_time_limit)
t('many at once', many_at_once)
t('environment and directory', environment_and_directory)
t('refused subprocesses', refused)
t('the protocol events', protocol_events)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'a conversation': "[b'got one\\n', b'got two\\n', b'', 0]",
    'a handler is left': 'None',
    'a handler runs in the loop': "['first', True, True, 'second', 'second']",
    'a handler that raises': '"ZeroDivisionError(\'division by zero\')"',
    'a reader that goes': '[True, True]',
    'a shell command': "[(b'out\\n', b'err\\n'), 3, (b'out\\nerr\\n', None), 0, None]",
    'a time limit': "['out of time', -9]",
    'closing the loop removes it': 'True',
    'communicate': '[True, None, 0, 0]',
    'ended by a signal': "[None, 'SIGTERM', None, 'SIGKILL', None, 'SIGUSR1', 'ProcessLookupError: ']",
    'environment and directory': "(b'mine\\n/\\n', None)",
    'many at once': '[0, 1, 2, 3, 4, 5]',
    'not a pipe': "'Pipe transport is for pipes/sockets only.'",
    'refused handlers': '[\'TypeError: coroutines cannot be used with add_signal_handler()\', "TypeError: sig must be an int, not \'SIGUSR1\'", \'ValueError: invalid signal number 1000\', \'RuntimeError: sig 9 cannot be caught\', False]',
    'refused subprocesses': '["FileNotFoundError: [Errno 2] No such file or directory: \'/no/such/program\'", \'ValueError: text must be False\', \'ValueError: cmd must be a string\', \'ValueError: bufsize must be 0\']',
    'removing a handler': '[False, True, False, True, True, True]',
    'the protocol events': '[True, None, None, \'made\', ["\'exited\'", "(\'lost\', 1, None)", "(1, b\'hi\\\\n\')"], 0]',
    'through a pipe': "[b'one\\n', b'two\\n', True, True, b'', True]",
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

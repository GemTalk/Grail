"""asyncio's servers, connections and transports over real sockets (#3926).

The loop, its transports and its Server are CPython's own base_events.py and
selector_events.py.  This runs them on the loopback interface: streams, protocols,
flow control, datagrams, sendfile and TLS, and what the loop does with a callback
that raises or a call from another thread.

EXPECTED is CPython 3.14's answers.  Run this file to compare, or with --emit to
print them.
"""

import asyncio
import logging
import os
import selectors
import socket
import ssl
import sys
import tempfile
import threading
import warnings
import weakref

r = {}
HOST = '127.0.0.1'
LIMIT = 20


def attempt(make):
    """What the coroutine make() returns, or the exception it raises."""
    try:
        return asyncio.run(asyncio.wait_for(make(), LIMIT))
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def port_of(server):
    return server.sockets[0].getsockname()[1]


async def echo(reader, writer):
    while line := await reader.readline():
        writer.write(line.upper())
        await writer.drain()
    writer.write(b'bye')
    writer.close()
    await writer.wait_closed()


# --- streams ---

async def streams():
    async with await asyncio.start_server(echo, HOST, 0) as server:
        reader, writer = await asyncio.open_connection(HOST, port_of(server))
        out = [server.is_serving(), len(server.sockets), type(server).__name__]
        writer.write(b'one\n')
        out.append(await reader.readline())
        writer.writelines([b'two\n', b'', b'three\n'])
        out.append(await reader.readexactly(10))
        out.append(writer.can_write_eof())
        writer.write_eof()
        out.append(await reader.read())
        out.append(reader.at_eof())
        out.append(writer.get_extra_info('peername') == server.sockets[0].getsockname())
        writer.close()
        await writer.wait_closed()
    return out + [server.is_serving(), server.sockets]


async def many_clients():
    async def client(n, port):
        reader, writer = await asyncio.open_connection(HOST, port)
        writer.write(b'client %d\n' % n)
        line = await reader.readline()
        writer.close()
        await writer.wait_closed()
        return line
    async with await asyncio.start_server(echo, HOST, 0) as server:
        return await asyncio.gather(*[client(n, port_of(server)) for n in range(12)])


async def reading():
    async def serve(reader, writer):
        writer.write(b'a,b;c' + b'x' * 50)
        writer.close()
    async with await asyncio.start_server(serve, HOST, 0) as server:
        reader, writer = await asyncio.open_connection(HOST, port_of(server), limit=20)
        out = [await reader.readuntil(b','), await reader.readuntil((b';', b'z'))]
        for call in (lambda: reader.readuntil(b'?'), lambda: reader.readexactly(100)):
            try:
                out.append(await call())
            except Exception as e:
                out.append('%s: %s' % (type(e).__name__, e))
        writer.close()
        return out


r['streams'] = attempt(streams)
r['twelve clients'] = attempt(many_clients)
r['readuntil and readexactly'] = attempt(reading)


# --- protocols and transports ---

class Log(asyncio.Protocol):
    """Notes what the transport calls."""

    def __init__(self, keep_open=False):
        self.calls = []
        self.data = b''
        self.keep_open = keep_open
        self.lost = asyncio.get_running_loop().create_future()
        self.got = asyncio.Event()

    def connection_made(self, transport):
        self.transport = transport
        self.calls.append('made')

    def data_received(self, data):
        self.data += data
        self.got.set()

    def eof_received(self):
        self.calls.append('eof')
        return self.keep_open

    def connection_lost(self, exc):
        self.calls.append('lost %r' % (exc,))
        self.lost.set_result(None)


async def pair(**kw):
    """A server with one client: (server, its protocol, the client's)."""
    loop = asyncio.get_running_loop()
    made = []

    def factory():
        made.append(Log(**kw))
        return made[-1]
    server = await loop.create_server(factory, HOST, 0)
    transport, client = await loop.create_connection(Log, HOST, port_of(server))
    while not made or not made[0].calls:
        await asyncio.sleep(0)
    return server, made[0], client


async def protocol_calls():
    server, served, client = await pair()
    client.transport.write(b'hello')
    await served.got.wait()
    out = [served.data, type(client.transport).__name__,
           client.transport.is_closing(), client.transport.is_reading()]
    client.transport.close()
    client.transport.close()
    await asyncio.gather(served.lost, client.lost)
    server.close()
    await server.wait_closed()
    return out + [served.calls, client.calls, client.transport.is_closing()]


async def half_close():
    server, served, client = await pair(keep_open=True)
    client.transport.write_eof()
    while 'eof' not in served.calls:
        await asyncio.sleep(0)
    served.transport.write(b'still here')
    await client.got.wait()
    out = [client.data]
    try:
        client.transport.write(b'x')
    except RuntimeError as e:
        out.append(str(e))
    served.transport.close()
    await asyncio.gather(served.lost, client.lost)
    server.close()
    return out + [served.calls, client.calls]


async def abort():
    server, served, client = await pair()
    client.transport.abort()
    await asyncio.gather(served.lost, client.lost)
    server.close()
    return [served.calls, client.calls]


async def flow_control():
    server, served, client = await pair()

    def pause():
        client.calls.append('pause')

    def resume():
        client.calls.append('resume')
    client.pause_writing, client.resume_writing = pause, resume
    transport = client.transport
    out = [transport.get_write_buffer_limits()]
    transport.set_write_buffer_limits(high=2000)
    out.append(transport.get_write_buffer_limits())
    served.transport.pause_reading()
    out.append(served.transport.is_reading())
    size = 8_000_000
    transport.write(bytes(size))
    out.append(transport.get_write_buffer_size() > 2000)
    await asyncio.sleep(0.05)
    out.append(len(served.data))
    served.transport.resume_reading()
    while len(served.data) < size:
        await served.got.wait()
        served.got.clear()
    out.append(len(served.data) == size)
    out.append(transport.get_write_buffer_size())
    transport.close()
    await client.lost
    server.close()
    return out + [client.calls]


class Buffered(asyncio.BufferedProtocol):
    def __init__(self):
        self.buffer = bytearray(4)
        self.sizes = b''
        self.lost = asyncio.get_running_loop().create_future()

    def get_buffer(self, sizehint):
        return self.buffer

    def buffer_updated(self, nbytes):
        self.sizes += bytes(self.buffer[:nbytes])

    def connection_lost(self, exc):
        self.lost.set_result(exc)


async def buffered():
    loop = asyncio.get_running_loop()
    made = []

    def factory():
        made.append(Buffered())
        return made[-1]
    server = await loop.create_server(factory, HOST, 0)
    transport, _ = await loop.create_connection(Log, HOST, port_of(server))
    transport.write(b'0123456789')
    transport.close()
    while not made:
        await asyncio.sleep(0)
    await made[0].lost
    server.close()
    return made[0].sizes


async def wrong_writes():
    server, served, client = await pair()
    out = []
    for data in ('text', 3, None):
        try:
            client.transport.write(data)
        except TypeError as e:
            out.append(str(e))
    client.transport.write(memoryview(b'view'))
    client.transport.write(bytearray(b'+array'))
    while len(served.data) < 10:
        await asyncio.sleep(0)
    out.append(served.data)
    client.transport.close()
    await served.lost
    server.close()
    return out


r['protocol calls'] = attempt(protocol_calls)
r['half close'] = attempt(half_close)
r['abort'] = attempt(abort)
r['flow control'] = attempt(flow_control)
r['buffered protocol'] = attempt(buffered)
r['wrong writes'] = attempt(wrong_writes)


# --- servers ---

async def refused():
    loop = asyncio.get_running_loop()
    with socket.socket() as s:
        s.bind((HOST, 0))
        port = s.getsockname()[1]
    try:
        await loop.create_connection(Log, HOST, port)
    except ConnectionRefusedError as e:
        return [type(e).__name__, 'Connect call failed' in str(e)]


async def address_in_use():
    loop = asyncio.get_running_loop()
    server = await loop.create_server(Log, HOST, 0)
    try:
        await loop.create_server(Log, HOST, port_of(server), reuse_address=False)
    except OSError as e:
        return [type(e).__name__, 'address already in use' in str(e).lower()]
    finally:
        server.close()


async def serve_forever():
    server = await asyncio.start_server(echo, HOST, 0, start_serving=False)
    out = [server.is_serving()]
    task = asyncio.create_task(server.serve_forever())
    await asyncio.sleep(0.01)
    out.append(server.is_serving())
    try:
        await server.serve_forever()
    except RuntimeError as e:
        out.append(str(e).endswith('is already being awaited on serve_forever()'))
    task.cancel()
    try:
        await task
    except asyncio.CancelledError:
        out.append('cancelled')
    out.append(server.is_serving())
    try:
        await server.serve_forever()
    except RuntimeError as e:
        out.append(str(e))
    return out


async def close_clients():
    server, served, client = await pair()
    server.close()
    waiting = asyncio.create_task(server.wait_closed())
    await asyncio.sleep(0.01)
    out = [waiting.done()]
    server.close_clients()
    await waiting
    await client.lost
    return out + [served.calls, client.calls]


async def own_sockets():
    loop = asyncio.get_running_loop()
    with socket.socket() as listening, socket.socket() as calling:
        listening.bind((HOST, 0))
        listening.setblocking(False)
        server = await loop.create_server(Log, sock=listening)
        calling.setblocking(False)
        await loop.sock_connect(calling, listening.getsockname())
        transport, protocol = await loop.create_connection(Log, sock=calling)
        out = [protocol.calls[:], type(transport.get_extra_info('socket')).__name__]
        transport.close()
        await protocol.lost
        server.close()
    for kw in ({}, {'host': HOST, 'port': 1, 'sock': calling}, {'server_hostname': 'x', 'host': HOST}):
        try:
            await loop.create_connection(Log, **kw)
        except ValueError as e:
            out.append(str(e))
    return out


async def accepted():
    loop = asyncio.get_running_loop()
    with socket.socket() as listening:
        listening.bind((HOST, 0))
        listening.listen()
        listening.setblocking(False)
        client = asyncio.create_task(asyncio.open_connection(*listening.getsockname()))
        conn, _ = await loop.sock_accept(listening)
        transport, protocol = await loop.connect_accepted_socket(Log, conn)
        reader, writer = await client
        transport.write(b'welcome')
        transport.close()
        out = await reader.read()
        writer.close()
        return out


r['connection refused'] = attempt(refused)
r['address in use'] = attempt(address_in_use)
r['serve_forever'] = attempt(serve_forever)
r['close_clients'] = attempt(close_clients)
r['sockets of our own'] = attempt(own_sockets)
r['connect_accepted_socket'] = attempt(accepted)


# --- datagrams, names and files ---

class Datagrams(asyncio.DatagramProtocol):
    def __init__(self, reply=False):
        self.reply = reply
        self.got = asyncio.Queue()

    def connection_made(self, transport):
        self.transport = transport

    def datagram_received(self, data, addr):
        self.got.put_nowait(data)
        if self.reply:
            self.transport.sendto(data[::-1], addr)


async def datagrams():
    loop = asyncio.get_running_loop()
    served, _ = await loop.create_datagram_endpoint(
        lambda: Datagrams(True), local_addr=(HOST, 0))
    transport, client = await loop.create_datagram_endpoint(
        Datagrams, remote_addr=served.get_extra_info('sockname'))
    transport.sendto(b'abc')
    out = [await client.got.get(), type(transport).__name__]
    transport.sendto(b'')
    out.append(await client.got.get())
    for args in (('text',), (b'x', (HOST, 1))):
        try:
            transport.sendto(*args)
        except (TypeError, ValueError) as e:
            out.append(str(e).partition('(')[0])
    transport.close()
    served.close()
    return out


async def names():
    loop = asyncio.get_running_loop()
    found = await loop.getaddrinfo(HOST, 80, type=socket.SOCK_STREAM)
    return [found[0][0] == socket.AF_INET, found[0][4],
            await loop.getnameinfo((HOST, 80), socket.NI_NUMERICHOST | socket.NI_NUMERICSERV)]


async def sending_files():
    loop = asyncio.get_running_loop()
    content = bytes(range(256)) * 1200
    with tempfile.TemporaryFile() as f:
        f.write(content)
        f.flush()
        server, served, client = await pair()
        out = [await loop.sendfile(client.transport, f),
               await loop.sendfile(client.transport, f, 5, 10)]
        while len(served.data) < len(content) + 10:
            await served.got.wait()
            served.got.clear()
        out.append(served.data == content + content[5:15])
        client.transport.close()
        await asyncio.gather(served.lost, client.lost)
        try:
            await loop.sendfile(client.transport, f)
        except RuntimeError as e:
            out.append(str(e))
        left, right = socket.socketpair()
        with left, right:
            left.setblocking(False)
            right.setblocking(False)
            out.append(await loop.sock_sendfile(left, f, 100, 20))
            out.append(await loop.sock_recv(right, 100) == content[100:120])
        server.close()
    return out


r['datagrams'] = attempt(datagrams)
r['getaddrinfo and getnameinfo'] = attempt(names)
r['sendfile'] = attempt(sending_files)


# --- TLS ---

def certificate():
    here = os.path.dirname(os.path.abspath(globals().get('__file__', 'x')))
    for root in (os.path.join(here, '..', '..', 'src', 'python', 'stdlib'),
                 os.path.dirname(os.__file__)):
        path = os.path.join(root, 'test', 'certdata', 'keycert.pem')
        if os.path.exists(path):
            return path


def contexts():
    server = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    server.load_cert_chain(certificate())
    client = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    client.load_verify_locations(certificate())
    return server, client


async def tls():
    served, client = contexts()
    async with await asyncio.start_server(echo, HOST, 0, ssl=served) as server:
        reader, writer = await asyncio.open_connection(
            HOST, port_of(server), ssl=client, server_hostname='localhost')
        writer.write(b'secret\n')
        out = [await reader.readline(), type(writer.transport).__name__,
               writer.get_extra_info('cipher') is not None, writer.can_write_eof()]
        big = b'z' * 60_000 + b'\n'
        writer.write(big)
        out.append(await reader.readexactly(len(big)) == big.upper())
        writer.close()
        await writer.wait_closed()
    return out


async def untrusted():
    served, _ = contexts()
    asyncio.get_running_loop().set_exception_handler(lambda loop, context: None)
    async with await asyncio.start_server(echo, HOST, 0, ssl=served) as server:
        try:
            await asyncio.open_connection(HOST, port_of(server), ssl=True,
                                          server_hostname='localhost')
        except ssl.SSLCertVerificationError as e:
            return [e.reason, e.verify_code]


async def starttls():
    served, client = contexts()

    async def serve(reader, writer):
        await reader.readline()
        writer.write(b'go\n')
        await writer.drain()
        await writer.start_tls(served)
        writer.write(b'tls ' + await reader.readline())
        writer.close()
    async with await asyncio.start_server(serve, HOST, 0) as server:
        reader, writer = await asyncio.open_connection(HOST, port_of(server))
        writer.write(b'STARTTLS\n')
        out = [await reader.readline()]
        await writer.start_tls(client, server_hostname='localhost')
        writer.write(b'hello\n')
        out.append(await reader.readline())
        out.append(writer.get_extra_info('ssl_object') is not None)
        writer.close()
    return out


r['tls'] = attempt(tls)
r['tls, not trusted'] = attempt(untrusted)
r['start_tls'] = attempt(starttls)


# --- the loop ---

def raising_callback():
    loop = asyncio.new_event_loop()
    seen = []
    loop.set_exception_handler(lambda loop, context: seen.append(
        [context['message'].partition(' at ')[0], repr(context['exception']), sorted(context)]))

    def bad(n):
        raise ValueError(n)
    loop.call_soon(bad, 1)
    loop.call_soon(seen.append, 'the next one runs')
    loop.call_later(0.001, loop.stop)
    loop.run_forever()
    loop.close()
    return seen


def default_handler():
    lines = []

    class Keep(logging.Handler):
        def emit(self, record):
            lines.append([record.name, record.levelname, record.getMessage(),
                          bool(record.exc_info)])
    keep = Keep()
    logger = logging.getLogger('asyncio')
    logger.addHandler(keep)
    logger.propagate = False
    loop = asyncio.new_event_loop()
    try:
        loop.call_exception_handler({'message': 'm', 'exception': KeyError('k'), 'why': 3})
        loop.call_exception_handler({})
        loop.set_exception_handler(lambda loop, context: 1 / 0)
        loop.call_exception_handler({'message': 'n'})
    finally:
        logger.removeHandler(keep)
        logger.propagate = True
        loop.close()
    return lines


def from_a_thread():
    loop = asyncio.new_event_loop()
    seen = []
    thread = threading.Timer(0.02, loop.call_soon_threadsafe, (seen.append, 'woken'))
    thread.start()
    stop = threading.Timer(0.06, loop.call_soon_threadsafe, (loop.stop,))
    stop.start()
    loop.run_forever()
    thread.join()
    stop.join()
    loop.close()
    return seen


def refusals():
    loop = asyncio.new_event_loop()
    out = []

    def note(f, *args):
        try:
            out.append(f(*args))
        except Exception as e:
            out.append('%s: %s' % (type(e).__name__, e))
    note(loop.call_later, None, print)
    note(loop.call_at, None, print)
    note(loop.set_exception_handler, 3)
    note(repr, loop)
    loop.set_debug(True)
    note(loop.call_soon, 3)

    async def main():
        note(loop.run_forever)
        other = asyncio.new_event_loop()
        note(other.run_forever)
        other.close()
        note(loop.close)
    loop.run_until_complete(main())
    loop.close()
    loop.close()
    note(loop.call_soon, print)
    note(repr, loop)
    return [x if isinstance(x, str) else repr(x) for x in out]


def handles():
    loop = asyncio.new_event_loop()
    handle = loop.call_soon(print)
    timer = loop.call_at(5.5, print, 1)
    later = loop.call_at(6.5, print, 1)
    out = [repr(handle), repr(timer), timer.when(), timer < later, timer == later, later > timer]
    timer.cancel()
    timer.cancel()
    out += [timer.cancelled(), repr(timer)]
    later.cancel()
    loop.call_soon(loop.stop)
    handle.cancel()
    loop.run_forever()
    loop.close()
    return out


def another_selector():
    async def main():
        return [type(asyncio.get_running_loop()._selector).__name__] + await streams()
    with asyncio.Runner(loop_factory=lambda: asyncio.SelectorEventLoop(
            selectors.SelectSelector())) as runner:
        out = [runner.run(main())]
        loop = runner.get_loop()
        timer = threading.Timer(0.02, loop.call_soon_threadsafe, (loop.stop,))
        timer.start()
        loop.run_forever()
        timer.join()
        return out + ['stopped']


async def unclosed():
    server, served, client = await pair()
    with warnings.catch_warnings(record=True) as caught:
        warnings.simplefilter('always')
        client.transport.__del__()
    server.close()
    served.transport.close()
    text = str(caught[0].message)
    return [len(caught), caught[0].category.__name__, text.startswith('unclosed transport <_SelectorSocketTransport fd=')]


class Thing:
    pass


def weak_set_copied():
    # all_tasks() copies the WeakSet of tasks, and finished tasks may be
    # collected while it does.
    for _ in range(4):
        live = [Thing() for _ in range(2000)]
        weak = weakref.WeakSet(live)
        while live:
            del live[-50:]
            junk = [bytearray(60000) for _ in range(10)]
            if not len(live) <= len(list(weak)) <= 2000:
                return 'lost a member'
    return 'copied'


def classes():
    loop = asyncio.new_event_loop()
    loop.close()
    return [isinstance(loop, asyncio.SelectorEventLoop), isinstance(loop, asyncio.BaseEventLoop),
            isinstance(loop, asyncio.AbstractEventLoop), asyncio.EventLoop is asyncio.SelectorEventLoop,
            issubclass(asyncio.Server, asyncio.AbstractServer),
            [c.__name__ for c in type(loop).__mro__]]


r['a callback that raises'] = raising_callback()
r['the default exception handler'] = default_handler()
r['call_soon_threadsafe'] = from_a_thread()
r['refusals'] = refusals()
r['handles'] = handles()
r["a caller's selector"] = another_selector()
r['an unclosed transport'] = attempt(unclosed)
r['classes'] = classes()
r['a weak set copied while its members die'] = weak_set_copied()


EXPECTED = {
    'streams':
        [True, 1, 'Server', b'ONE\n', b'TWO\nTHREE\n', True, b'bye', True, True, False, ()],
    'twelve clients':
        [b'CLIENT 0\n', b'CLIENT 1\n', b'CLIENT 2\n', b'CLIENT 3\n', b'CLIENT 4\n', b'CLIENT 5\n', b'CLIENT 6\n', b'CLIENT 7\n', b'CLIENT 8\n', b'CLIENT 9\n', b'CLIENT 10\n', b'CLIENT 11\n'],
    'readuntil and readexactly':
        [b'a,', b'b;', 'LimitOverrunError: Separator is not found, and chunk exceed the limit', 'IncompleteReadError: 51 bytes read on a total of 100 expected bytes'],
    'protocol calls':
        [b'hello', '_SelectorSocketTransport', False, True, ['made', 'eof', 'lost None'], ['made', 'lost None'], True],
    'half close':
        [b'still here', 'Cannot call write() after write_eof()', ['made', 'eof', 'lost None'], ['made', 'eof', 'lost None']],
    'abort':
        [['made', 'eof', 'lost None'], ['made', 'lost None']],
    'flow control':
        [(16384, 65536), (500, 2000), False, True, 0, True, 0, ['made', 'pause', 'resume', 'lost None']],
    'buffered protocol':
        b'0123456789',
    'wrong writes':
        ["data argument must be a bytes, bytearray, or memoryview object, not 'str'", "data argument must be a bytes, bytearray, or memoryview object, not 'int'", "data argument must be a bytes, bytearray, or memoryview object, not 'NoneType'", b'view+array'],
    'connection refused':
        ['ConnectionRefusedError', True],
    'address in use':
        ['OSError', True],
    'serve_forever':
        [False, True, True, 'cancelled', False, 'server <Server sockets=()> is closed'],
    'close_clients':
        [False, ['made', 'lost None'], ['made', 'eof', 'lost None']],
    'sockets of our own':
        [['made'], 'TransportSocket', 'host and port was not specified and no sock specified', 'host/port and sock can not be specified at the same time', 'server_hostname is only meaningful with ssl'],
    'connect_accepted_socket':
        b'welcome',
    'datagrams':
        [b'cba', '_SelectorDatagramTransport', b'', "data argument must be a bytes-like object, not 'str'", 'Invalid address: must be None or '],
    'getaddrinfo and getnameinfo':
        [True, ('127.0.0.1', 80), ('127.0.0.1', '80')],
    'sendfile':
        [307200, 10, True, 'Transport is closing', 20, True],
    'tls':
        [b'SECRET\n', '_SSLProtocolTransport', True, False, True],
    'tls, not trusted':
        ['CERTIFICATE_VERIFY_FAILED', 18],
    'start_tls':
        [b'go\n', b'tls hello\n', True],
    'a callback that raises':
        [['Exception in callback raising_callback.<locals>.bad()', 'ValueError(1)', ['exception', 'handle', 'message']], 'the next one runs'],
    'the default exception handler':
        [['asyncio', 'ERROR', 'm\nwhy: 3', True], ['asyncio', 'ERROR', 'Unhandled exception in event loop', False], ['asyncio', 'ERROR', "Unhandled error in exception handler\ncontext: {'message': 'n'}", True]],
    'call_soon_threadsafe':
        ['woken'],
    'refusals':
        ['TypeError: delay must not be None', 'TypeError: when cannot be None', 'TypeError: A callable object or None is expected, got 3', '<_UnixSelectorEventLoop running=False closed=False debug=False>', 'TypeError: a callable object was expected by call_soon(), got 3', 'RuntimeError: This event loop is already running', 'RuntimeError: Cannot run the event loop while another loop is running', 'RuntimeError: Cannot close a running event loop', 'RuntimeError: Event loop is closed', '<_UnixSelectorEventLoop running=False closed=True debug=True>'],
    'handles':
        ['<Handle print()>', '<TimerHandle when=5.5 print()>', 5.5, True, False, True, True, '<TimerHandle cancelled when=5.5>'],
    "a caller's selector":
        [['SelectSelector', True, 1, 'Server', b'ONE\n', b'TWO\nTHREE\n', True, b'bye', True, True, False, ()], 'stopped'],
    'an unclosed transport':
        [1, 'ResourceWarning', True],
    'a weak set copied while its members die':
        'copied',
    'classes':
        [True, True, True, True, True, ['_UnixSelectorEventLoop', 'BaseSelectorEventLoop', 'BaseEventLoop', 'AbstractEventLoop', 'object']],
}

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

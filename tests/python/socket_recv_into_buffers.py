"""socket.recv_into and recvfrom_into read into any writable buffer, as
CPython's do (#2829).

CPython takes the buffer with the w* conversion: a bytearray, a writable
memoryview or a slice of one, an array.array, measured in BYTES.  Grail's
measured it with the Smalltalk size, which is 0 for a memoryview and for an
array.array, and copied into it item by item, so a whole-buffer read asked for
0 bytes and any nbytes read as larger than the buffer.  test_socket's
BufferIOTest.testRecvIntoArray, testRecvIntoMemoryview,
testRecvFromIntoArray and testRecvFromIntoMemoryview failed with 0 != 28.

The datagrams here are never longer than the buffer: cutting one to the
buffer is recvfrom's own business (#2826).  os.readinto and FileIO.readinto
share the w* path, so their refusals are checked too.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
SocketRecvIntoBuffersTestCase asserts is empty.
"""

import array
import os
import select
import socket
import sys
import tempfile

MSG = b'abcdef'
r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


def tcp_pair():
    srv = socket.create_server(('127.0.0.1', 0))
    cli = socket.create_connection(srv.getsockname())
    conn, _ = srv.accept()
    srv.close()
    return cli, conn


def udp_pair():
    rx = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    rx.bind(('127.0.0.1', 0))
    tx = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    return tx, rx


def drain(conn):
    """Whatever is still waiting on conn, so a check shows what it left."""
    if select.select([conn], [], [], 0.2)[0]:
        return conn.recv(64)
    return b''


def whole(buf):
    """The bytes of buf, or of the object under it when it is a view, so a
    read into a slice shows where it landed."""
    return bytes(buf.obj if isinstance(buf, memoryview) else buf)


def tcp_into(make, *extra):
    """recv_into(make(), *extra) after MSG arrives: (count, the bytes of the
    buffer -- all of them, for a view -- and what the read left waiting)."""
    cli, conn = tcp_pair()
    try:
        cli.sendall(MSG)
        select.select([conn], [], [], 5)
        buf = make()
        n = conn.recv_into(buf, *extra)
        return n, whole(buf), drain(conn)
    finally:
        cli.close()
        conn.close()


def tcp_refused(buf, *extra):
    """recv_into(buf, *extra) with nothing sent: the refusal comes first."""
    cli, conn = tcp_pair()
    try:
        return conn.recv_into(buf, *extra)
    finally:
        cli.close()
        conn.close()


def udp_into(make, *extra):
    """recvfrom_into(make(), *extra) of one MSG datagram: (count, whether the
    address is the sender's, the bytes of the buffer -- all of them, for a
    view)."""
    tx, rx = udp_pair()
    try:
        tx.sendto(MSG, rx.getsockname())
        select.select([rx], [], [], 5)
        buf = make()
        n, addr = rx.recvfrom_into(buf, *extra)
        return n, addr == ('127.0.0.1', tx.getsockname()[1]), whole(buf)
    finally:
        tx.close()
        rx.close()


def udp_refused(buf, *extra):
    tx, rx = udp_pair()
    try:
        return rx.recvfrom_into(buf, *extra)
    finally:
        tx.close()
        rx.close()


# --- recv_into -----------------------------------------------------------------

t('recv_into a bytearray', lambda: tcp_into(lambda: bytearray(10)))
t('recv_into a memoryview', lambda: tcp_into(lambda: memoryview(bytearray(10))))
t('recv_into a memoryview, nbytes 3',
  lambda: tcp_into(lambda: memoryview(bytearray(10)), 3))
t('recv_into a memoryview slice [2:9]',
  lambda: tcp_into(lambda: memoryview(bytearray(10))[2:9]))
t("recv_into a 'B' array", lambda: tcp_into(lambda: array.array('B', bytes(8))))
t("recv_into an 'H' array of 4 items",
  lambda: tcp_into(lambda: array.array('H', [0] * 4)))
t("recv_into a memoryview of an 'i' array",
  lambda: tcp_into(lambda: memoryview(array.array('i', [0] * 3))))


def array_resizes_after_recv_into():
    a = array.array('b', bytes(8))
    tcp_into(lambda: a)
    a.append(7)          # BufferError while the read's export were held
    return a.tolist()


t('an array resizes after recv_into into it', array_resizes_after_recv_into)
t('recv_into bytes', lambda: tcp_refused(b'0123456789'))
t('recv_into a read-only memoryview', lambda: tcp_refused(memoryview(b'0123456789')))
t('recv_into a str', lambda: tcp_refused('0123456789'))
t('recv_into a memoryview, nbytes 11 > 10',
  lambda: tcp_refused(memoryview(bytearray(10)), 11))
t("recv_into an 'H' array of 4 items, nbytes 9 > 8",
  lambda: tcp_refused(array.array('H', [0] * 4), 9))
t('recv_into a bytearray, nbytes -1', lambda: tcp_refused(bytearray(10), -1))

# --- recvfrom_into -------------------------------------------------------------

t('recvfrom_into a bytearray', lambda: udp_into(lambda: bytearray(10)))
t('recvfrom_into a memoryview', lambda: udp_into(lambda: memoryview(bytearray(10))))
t('recvfrom_into a memoryview slice [3:9]',
  lambda: udp_into(lambda: memoryview(bytearray(10))[3:9]))
t("recvfrom_into a 'B' array", lambda: udp_into(lambda: array.array('B', bytes(8))))
t("recvfrom_into an 'h' array of 3 items",
  lambda: udp_into(lambda: array.array('h', [0] * 3)))


def array_resizes_after_recvfrom_into():
    a = array.array('B', bytes(8))
    udp_into(lambda: a)
    a.append(7)
    return a.tolist()


t('an array resizes after recvfrom_into into it', array_resizes_after_recvfrom_into)
t('recvfrom_into bytes', lambda: udp_refused(b'0123456789'))
t('recvfrom_into a read-only memoryview', lambda: udp_refused(memoryview(b'01234')))
t('recvfrom_into a memoryview, nbytes 11 > 10',
  lambda: udp_refused(memoryview(bytearray(10)), 11))
t('recvfrom_into a bytearray, nbytes -1', lambda: udp_refused(bytearray(10), -1))

# --- the readinto refusals that share the w* path ------------------------------


def with_file(thunk):
    fd, path = tempfile.mkstemp()
    try:
        os.write(fd, MSG)
        os.lseek(fd, 0, 0)
        return thunk(fd, path)
    finally:
        os.close(fd)
        os.unlink(path)


t('os.readinto bytes', lambda: with_file(lambda fd, p: os.readinto(fd, b'0123')))
t("os.readinto an 'H' array of 4 items",
  lambda: with_file(lambda fd, p: (lambda a: (os.readinto(fd, a), a.tobytes()))(
      array.array('H', [0] * 4))))


def fileio_readinto(buf):
    def go(fd, path):
        with open(path, 'rb', buffering=0) as f:
            return f.readinto(buf), whole(buf)
    return with_file(go)


t('FileIO.readinto bytes', lambda: fileio_readinto(b'0123'))
t('FileIO.readinto a memoryview slice [1:5]',
  lambda: fileio_readinto(memoryview(bytearray(6))[1:5]))


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'FileIO.readinto a memoryview slice [1:5]': "(4, b'\\x00abcd\\x00')",
    'FileIO.readinto bytes': 'TypeError: readinto() argument 1 must be read-write bytes-like object, not bytes',
    'an array resizes after recv_into into it': '[97, 98, 99, 100, 101, 102, 0, 0, 7]',
    'an array resizes after recvfrom_into into it': '[97, 98, 99, 100, 101, 102, 0, 0, 7]',
    "os.readinto an 'H' array of 4 items": "(6, b'abcdef\\x00\\x00')",
    'os.readinto bytes': 'TypeError: readinto() argument 2 must be read-write bytes-like object, not bytes',
    "recv_into a 'B' array": "(6, b'abcdef\\x00\\x00', b'')",
    'recv_into a bytearray': "(6, b'abcdef\\x00\\x00\\x00\\x00', b'')",
    'recv_into a bytearray, nbytes -1': 'ValueError: negative buffersize in recv_into',
    'recv_into a memoryview': "(6, b'abcdef\\x00\\x00\\x00\\x00', b'')",
    "recv_into a memoryview of an 'i' array": "(6, b'abcdef\\x00\\x00\\x00\\x00\\x00\\x00', b'')",
    'recv_into a memoryview slice [2:9]': "(6, b'\\x00\\x00abcdef\\x00\\x00', b'')",
    'recv_into a memoryview, nbytes 11 > 10': 'ValueError: buffer too small for requested bytes',
    'recv_into a memoryview, nbytes 3': "(3, b'abc\\x00\\x00\\x00\\x00\\x00\\x00\\x00', b'def')",
    'recv_into a read-only memoryview': 'TypeError: recv_into() argument 1 must be read-write bytes-like object, not memoryview',
    'recv_into a str': 'TypeError: recv_into() argument 1 must be read-write bytes-like object, not str',
    "recv_into an 'H' array of 4 items": "(6, b'abcdef\\x00\\x00', b'')",
    "recv_into an 'H' array of 4 items, nbytes 9 > 8": 'ValueError: buffer too small for requested bytes',
    'recv_into bytes': 'TypeError: recv_into() argument 1 must be read-write bytes-like object, not bytes',
    "recvfrom_into a 'B' array": "(6, True, b'abcdef\\x00\\x00')",
    'recvfrom_into a bytearray': "(6, True, b'abcdef\\x00\\x00\\x00\\x00')",
    'recvfrom_into a bytearray, nbytes -1': 'ValueError: negative buffersize in recvfrom_into',
    'recvfrom_into a memoryview': "(6, True, b'abcdef\\x00\\x00\\x00\\x00')",
    'recvfrom_into a memoryview slice [3:9]': "(6, True, b'\\x00\\x00\\x00abcdef\\x00')",
    'recvfrom_into a memoryview, nbytes 11 > 10': 'ValueError: nbytes is greater than the length of the buffer',
    'recvfrom_into a read-only memoryview': 'TypeError: recvfrom_into() argument 1 must be read-write bytes-like object, not memoryview',
    "recvfrom_into an 'h' array of 3 items": "(6, True, b'abcdef')",
    'recvfrom_into bytes': 'TypeError: recvfrom_into() argument 1 must be read-write bytes-like object, not bytes',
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

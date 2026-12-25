"""sendmsg(), recvmsg(), recvmsg_into(), CMSG_LEN() and CMSG_SPACE() for
Grail's _socket.

Grail's _socket is a Smalltalk module over GemStone's GsSocket, which has no
sendmsg() or recvmsg() and no Unix-domain sockets, so no descriptors to pass.
What these calls do WITHOUT ancillary data needs neither: sendmsg() is a
gather write, recvmsg() a read that also reports the sender and whether a
datagram was cut short (MSG_TRUNC), and recvmsg_into() a scatter read.  This
module checks the arguments as Modules/socketmodule.c does, in the same order
and with the same exception types, and leaves the I/O to the socket
(PyRawSocket >> ___msgSend___:_:_: and ___msgRecv___:_:).

Ancillary data is still refused: a well-formed item is OSError(EOPNOTSUPP)
after the same checks CPython makes, and nothing is ever received
(ancdata is always []).  So is MSG_PEEK, which GsSocket has no way to do:
reading the data instead would consume it, and a peek at a datagram followed
by a read with no timeout -- test_socket's testRecvmsgPeek -- would then wait
for good (#3202).  CMSG_LEN() and CMSG_SPACE() are plain arithmetic, so
they answer the platform's values: struct cmsghdr is 12 bytes aligned to 4 on
Darwin and 16 bytes aligned to 8 on 64-bit Linux.

Every iterable argument is copied into a tuple before any of its items is
read, as CPython does since gh-143988: a buffer whose __buffer__ empties the
list it came from must not change what is sent or filled.
"""

import _socket
import errno as _errno
import sys as _sys
from operator import index as _index

# Modules/socketmodule.c's SOCKLEN_T_LIMIT.
_SOCKLEN_T_LIMIT = 0x7fffffff

if _sys.platform == 'darwin':
    _CMSG_HDR, _CMSG_ALIGN = 12, 4
else:
    _CMSG_HDR, _CMSG_ALIGN = 16, 8


def _align(n):
    return (n + _CMSG_ALIGN - 1) & ~(_CMSG_ALIGN - 1)


def _ssize(x):
    # The "n" format: an index that fits a Py_ssize_t.
    n = _index(x)
    if not -_sys.maxsize - 1 <= n <= _sys.maxsize:
        raise OverflowError("Python int too large to convert to C ssize_t")
    return n


def _int(x):
    # The "i" format: an index that fits a C int.
    n = _index(x)
    if n > 0x7fffffff:
        raise OverflowError("signed integer is greater than maximum")
    if n < -0x80000000:
        raise OverflowError("signed integer is less than minimum")
    return n


def CMSG_LEN(length):
    n = _ssize(length)
    if n < 0 or n > _SOCKLEN_T_LIMIT - _CMSG_HDR:
        raise OverflowError("CMSG_LEN() argument out of range")
    return _CMSG_HDR + n


def CMSG_SPACE(length):
    n = _ssize(length)
    # CMSG_SPACE(1), so as to count the padding before AND after the data.
    if n < 0 or n > _SOCKLEN_T_LIMIT - (_CMSG_HDR + _align(1)):
        raise OverflowError("CMSG_SPACE() argument out of range")
    return _CMSG_HDR + _align(n)


def _snapshot(obj, message):
    try:
        return tuple(obj)
    except TypeError:
        raise TypeError(message) from None


def _bytes_of(obj):
    # The "y*" format and PyBUF_SIMPLE: any bytes-like object, str refused.
    try:
        view = memoryview(obj)
    except TypeError:
        raise TypeError("a bytes-like object is required, not '%s'"
                        % type(obj).__name__) from None
    with view:
        return view.tobytes()


def _ancillary(ancdata):
    items = _snapshot(ancdata, "sendmsg() argument 2 must be an iterable")
    for item in items:
        if not isinstance(item, tuple):
            raise TypeError("[sendmsg() ancillary data items]() argument "
                            "must be 3-item tuple, not " + type(item).__name__)
        if len(item) != 3:
            raise TypeError("[sendmsg() ancillary data items]() argument "
                            "must be tuple of length 3, not %d" % len(item))
        level, kind, data = item
        _int(level)
        _int(kind)
        CMSG_SPACE(len(_bytes_of(data)))
    return items


def _check_address(sock, address):
    # getsockaddrarg's first check: an IPv4 or IPv6 address is a tuple.  The
    # rest (host, port range) is the send's, as it is sendto()'s.
    if address is not None and not isinstance(address, tuple):
        family = "AF_INET6" if int(sock.family) == _socket.AF_INET6 else "AF_INET"
        raise TypeError("sendmsg(): %s address must be tuple, not %s"
                        % (family, type(address).__name__))


def sendmsg(sock, buffers, ancdata=(), flags=0, address=None, /):
    flags = _int(flags)
    _check_address(sock, address)
    parts = _snapshot(buffers, "sendmsg() argument 1 must be an iterable")
    data = b"".join([_bytes_of(part) for part in parts])
    if _ancillary(ancdata):
        raise OSError(_errno.EOPNOTSUPP,
                      "sendmsg() cannot send ancillary data: GemStone "
                      "GsSocket has no sendmsg()")
    return sock.___msgSend___(data, flags, address)


def _refuse_peek(flags):
    if flags & _socket.MSG_PEEK:
        raise OSError(_errno.EOPNOTSUPP,
                      "MSG_PEEK is not supported: GemStone GsSocket cannot peek")


def recvmsg(sock, bufsize, ancbufsize=0, flags=0, /):
    bufsize = _ssize(bufsize)
    ancbufsize = _ssize(ancbufsize)
    flags = _int(flags)
    if bufsize < 0:
        raise ValueError("negative buffer size in recvmsg()")
    if ancbufsize < 0:
        raise ValueError("invalid ancillary data buffer length")
    _refuse_peek(flags)
    data, msg_flags, address = sock.___msgRecv___(bufsize, flags)
    return (data, [], msg_flags, address)


def recvmsg_into(sock, buffers, ancbufsize=0, flags=0, /):
    ancbufsize = _ssize(ancbufsize)
    flags = _int(flags)
    parts = _snapshot(buffers, "recvmsg_into() argument 1 must be an iterable")
    # Each buffer's view, and its cast to bytes; both are released at the end,
    # so an array.array or bytearray given here can be resized again (#2815).
    views = []
    try:
        for part in parts:
            try:
                view = memoryview(part)
            except TypeError:
                view = None
            else:
                views.append(view)
            if view is None or view.readonly:
                raise TypeError("recvmsg_into() argument 1 must be an iterable "
                                "of single-segment read-write buffers")
            views.append(view.cast('B'))
        if ancbufsize < 0:
            raise ValueError("invalid ancillary data buffer length")
        _refuse_peek(flags)
        targets = views[1::2]
        data, msg_flags, address = sock.___msgRecv___(
            sum(len(t) for t in targets), flags)
        offset = 0
        for target in targets:
            chunk = data[offset:offset + len(target)]
            if not chunk:
                break
            target[:len(chunk)] = chunk
            offset += len(chunk)
        return (len(data), [], msg_flags, address)
    finally:
        for view in reversed(views):
            view.release()

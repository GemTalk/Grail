"""Argument conversions for Grail's _socket, made as Modules/socketmodule.c
makes them.

Grail's _socket is a Smalltalk module over GemStone's GsSocket.  GsSocket
takes a host string and a port, a backlog, a number of milliseconds; what it
does with an argument it cannot use is signal a Smalltalk error, which no
Python handler catches.  So every argument CPython converts is converted here
first, in CPython's order and with its exception types and messages, and the
socket gets only values it can use:

* sockaddr() is getsockaddrarg() for AF_INET and AF_INET6: the tuple, its
  length, the host (str, bytes or bytearray) and the port, 0-65535, with the
  name of the call in the message ("bind(): port must be 0-65535.").
* htonl(), htons() and their inverses take an unsigned 32- or 16-bit value:
  ValueError below zero, OverflowError above the width.
* inet_aton() is the C library's: one to four parts, each decimal, octal
  (a leading 0) or hex (0x), the last filling the bytes left, and anything
  after whitespace ignored.  inet_pton(AF_INET) is the strict form: four
  decimal parts.  The two C libraries differ on three corners, and each
  platform answers as its own CPython does (_GLIBC below).
* timeout() is socket_parse_timeout(): None, or a number of seconds made a
  whole number of nanoseconds (rounded away from zero) and read back as the
  float CPython's gettimeout() answers.
* getnameinfo() and gethostbyaddr() ask the C library, as CPython does.
  getnameinfo() takes only a numeric address (AI_NUMERICHOST): a host name is
  gaierror.
* descriptor() and fileno() read a file descriptor as socket.close(fd) and
  socket(fileno=fd) do: an index that fits a C long, cut to a C int, and
  for socket() not negative.
* socket_args() is socket()'s family, type and proto, and the errno the
  platform's socket() gives a combination GsSocket cannot make.
* lookup_name() is the host of gethostbyname(), gethostbyname_ex(),
  gethostbyaddr() and getaddrinfo(), encoded with the idna codec when it is
  not ASCII.
* servbyname() and servbyport() are getservbyname()'s and getservbyport()'s
  arguments; a number is not a service name, though GsSocket takes one.
* ifname() and ifindex() are if_nametoindex()'s and if_indextoname()'s: a
  name is str, bytes or os.PathLike, encoded as a file name is, and an index
  a C unsigned int.
* peeked_address() reads the struct sockaddr the C library's recvfrom()
  fills in when a datagram is peeked at (MSG_PEEK), or read.
* datagram_address() is the struct sockaddr of a (host, port), for the C
  library's sendto(), which sends the empty datagram GsSocket cannot, and
  bind().
"""

import _socket
import errno as _errno
import math as _math
import os as _os
import sys as _sys
from operator import index as _index

# glibc's inet_aton() and inet_pton() are stricter than the BSD ones Darwin
# has: they refuse a value over 32 bits (Darwin wraps it), "0x" with no hex
# digit before a dot (Darwin reads it as 0), and a leading zero in an
# inet_pton() part (Darwin accepts "01.2.3.4").
_GLIBC = not _sys.platform == 'darwin'

_DIGITS = '0123456789'
_HEX = '0123456789abcdefABCDEF'
_SPACE = ' \t\n\v\f\r'

# PyTime_t: a signed 64-bit count of nanoseconds.
_NS = 10 ** 9
_PYTIME_MIN = -2 ** 63
_PYTIME_MAX = 2 ** 63 - 1


_SOCK_STREAM, _SOCK_DGRAM, _SOCK_RAW = 1, 2, 3

# The two getaddrinfo() flags used here, the same on Linux and Darwin.
_AI_PASSIVE, _AI_NUMERICHOST = 1, 4
_AI_V4MAPPED = 8 if _GLIBC else 0x800


def _int(x):
    # The "i" format: an index that fits a C int.
    n = _index(x)
    if n > 0x7fffffff:
        raise OverflowError("signed integer is greater than maximum")
    if n < -0x80000000:
        raise OverflowError("signed integer is less than minimum")
    return n


def _arg_type_name(value):
    # The type in a "must be str, not X" message: PyArg's converters name
    # None as None, not NoneType.
    return 'None' if value is None else type(value).__name__


def descriptor(value):
    # PyLong_AsSocket_t on POSIX: PyLong_AsLong, then a cast to int, so
    # 2**32 + 5 is descriptor 5 and 2**31 is negative.
    n = _index(value)
    if not -2 ** 63 <= n < 2 ** 63:
        raise OverflowError("Python int too large to convert to C long")
    return (n + 2 ** 31) % 2 ** 32 - 2 ** 31


def fileno(value):
    # sock_initobj's fileno: a negative descriptor is refused before any
    # system call is made.
    fd = descriptor(value)
    if fd < 0:
        raise ValueError("negative file descriptor")
    return fd


def _no_nul(s):
    # The "s" format refuses a string the C side would cut short.
    if '\0' in s:
        raise ValueError("embedded null character")
    return s


# --- addresses ----------------------------------------------------------

def _host(host):
    # idna_converter: str, bytes or bytearray; a str that is not ASCII is
    # encoded with the idna codec, as CPython does.
    if isinstance(host, (bytes, bytearray)):
        name = bytes(host).decode('latin-1')
    elif isinstance(host, str):
        name = host if host.isascii() else host.encode('idna').decode('ascii')
    else:
        raise TypeError("str, bytes or bytearray expected, not %s"
                        % type(host).__name__)
    if '\0' in name:
        raise TypeError("host name must not contain null character")
    return name


def lookup_name(host, caller):
    # The host gethostbyname(), gethostbyname_ex(), gethostbyaddr() and
    # getaddrinfo() look up, as the ASCII str the resolver takes: a str that
    # is not ASCII is encoded with the idna codec, whose UnicodeEncodeError
    # is the caller's, as in Modules/socketmodule.c (#3561).
    if caller == 'getaddrinfo':
        if not isinstance(host, (str, bytes)):
            raise TypeError("getaddrinfo() argument 1 must be string or None")
    elif not isinstance(host, (str, bytes, bytearray)):
        raise TypeError("%s() argument 1 must be str, bytes or bytearray, not %s"
                        % (caller, _arg_type_name(host)))
    if isinstance(host, str):
        name = host if host.isascii() else host.encode('idna').decode('ascii')
    else:
        name = bytes(host).decode('latin-1')
    if '\0' in name and caller != 'getaddrinfo':
        raise TypeError("%s() argument 1 must be encoded string without null "
                        "bytes, not str" % caller)
    return name


def _port(port, caller):
    # The "i" format, whose OverflowError CPython rewords, then the range.
    try:
        n = _int(port)
    except OverflowError:
        n = -1
    if not 0 <= n <= 0xffff:
        raise OverflowError("%s(): port must be 0-65535." % caller)
    return n


def sockaddr(sock, address, caller):
    """getsockaddrarg(): the (host, port) a socket of sock's family is given
    as address in the call named caller, or the TypeError, ValueError or
    OverflowError CPython raises for it."""
    if int(sock.family) == _socket.AF_INET6:
        if not isinstance(address, tuple):
            raise TypeError("%s(): AF_INET6 address must be tuple, not %s"
                            % (caller, type(address).__name__))
        if not 2 <= len(address) <= 4:
            raise TypeError("AF_INET6 address must be a tuple "
                            "(host, port[, flowinfo[, scopeid]])")
        host = _host(address[0])
        port = _port(address[1], caller)
        # flowinfo and scope_id are the "I" format: masked to 32 bits.
        if len(address) > 2 and _index(address[2]) & 0xffffffff > 0xfffff:
            raise OverflowError("%s(): flowinfo must be 0-1048575." % caller)
        if len(address) > 3:
            _index(address[3])
        return (host, port)
    if not isinstance(address, tuple):
        raise TypeError("%s(): AF_INET address must be tuple, not %s"
                        % (caller, type(address).__name__))
    if len(address) != 2:
        raise TypeError("AF_INET address must be a pair (host, port)")
    return (_host(address[0]), _port(address[1], caller))


def sendto(sock, *args):
    """sendto(data[, flags], address): the checks, then the send."""
    if len(args) == 2:
        data, address = args
        flags = 0
    elif len(args) == 3:
        data, flags, address = args
    else:
        raise TypeError("sendto() takes 2 or 3 arguments (%d given)"
                        % len(args))
    data = bytes_of(data)
    flags = _int(flags)
    return sock.___socketSendto___(data, flags,
                                   sockaddr(sock, address, 'sendto'))


def bytes_of(obj):
    """The "y*" format: any bytes-like object, a str refused."""
    if isinstance(obj, bytes):
        return obj
    try:
        view = memoryview(obj)
    except TypeError:
        raise TypeError("a bytes-like object is required, not '%s'"
                        % type(obj).__name__) from None
    with view:
        return view.tobytes()


def backlog(value):
    """listen()'s backlog: an "i", and a negative one is 0."""
    return max(_int(value), 0)


# --- byte order ---------------------------------------------------------

def _unsigned(x, bits):
    n = _index(x)
    if n < 0:
        raise ValueError("Cannot convert negative int")
    if n >> bits:
        raise OverflowError("Python int too large for C uint%d_t" % bits)
    return n


def htonl(x):
    return int.from_bytes(_unsigned(x, 32).to_bytes(4, _sys.byteorder), 'big')


def htons(x):
    return int.from_bytes(_unsigned(x, 16).to_bytes(2, _sys.byteorder), 'big')


ntohl = htonl
ntohs = htons


# --- IPv4 text ----------------------------------------------------------

def _aton(text):
    # The C library's inet_aton(): the address as a 32-bit int, or None.
    i, end = 0, len(text)
    parts = []
    while True:
        if i == end or text[i] not in _DIGITS:
            return None
        base, value, digit = 10, 0, False
        if text[i] == '0':
            i += 1
            if i < end and text[i] in 'xX':
                base = 16
                i += 1
            else:
                base, digit = 8, True
        while i < end:
            c = text[i]
            if c in _DIGITS:
                if base == 8 and c in '89':
                    return None
                value = value * base + int(c)
            elif base == 16 and c in _HEX:
                value = value * 16 + int(c, 16)
            else:
                break
            digit = True
            i += 1
            if not _GLIBC:
                value &= 0xffffffffffffffff     # a u_long that wraps
        if _GLIBC and ((base == 16 and not digit) or value > 0xffffffff):
            return None
        if i < end and text[i] == '.':
            if len(parts) == 3 or value > 0xff:
                return None
            parts.append(value)
            i += 1
        else:
            break
    if i < end and text[i] not in _SPACE:
        return None
    if not digit:
        return None
    if (parts or _GLIBC) and value > (0xffffffff, 0xffffff, 0xffff, 0xff)[len(parts)]:
        return None
    value &= 0xffffffff
    for k, part in enumerate(parts):
        value |= part << (24 - 8 * k)
    return value


def _pton4(text):
    # inet_pton(AF_INET): four decimal parts of 0-255, nothing else.
    pieces = text.split('.')
    if len(pieces) != 4:
        return None
    value = 0
    for piece in pieces:
        if not piece or any(c not in _DIGITS for c in piece):
            return None
        if _GLIBC and len(piece) > 1 and piece[0] == '0':
            return None
        n = int(piece)
        if n > 255:
            return None
        value = value << 8 | n
    return value


def inet_aton(text, /):
    if not isinstance(text, str):
        raise TypeError("inet_aton() argument must be str, not %s"
                        % _arg_type_name(text))
    value = _aton(_no_nul(text))
    if value is None:
        raise OSError("illegal IP address string passed to inet_aton")
    return value.to_bytes(4, 'big')


def inet_pton(family, text, /):
    family = _int(family)
    if not isinstance(text, str):
        raise TypeError("inet_pton() argument 2 must be str, not %s"
                        % _arg_type_name(text))
    _no_nul(text)
    if family == _socket.AF_INET:
        value = _pton4(text)
        if value is None:
            raise OSError("illegal IP address string passed to inet_pton")
        return value.to_bytes(4, 'big')
    if family == _socket.AF_INET6:
        raise OSError("inet_pton: AF_INET6 is not supported by this build")
    raise OSError(_errno.EAFNOSUPPORT, _os.strerror(_errno.EAFNOSUPPORT))


# --- timeouts -----------------------------------------------------------

def _qualified_name(obj):
    # The %T format: the type's module and qualified name, the module left
    # out for builtins and __main__ ('Fraction' is 'fractions.Fraction').
    cls = type(obj)
    if cls.__module__ in ('builtins', '__main__'):
        return cls.__qualname__
    return '%s.%s' % (cls.__module__, cls.__qualname__)


def timeout(value):
    """socket_parse_timeout(): None, or seconds as the float gettimeout()
    answers for them."""
    if value is None:
        return None
    if isinstance(value, float):
        if value != value:
            raise ValueError("Invalid value NaN (not a number)")
        scaled = value * 1e9
        if not -9.223372036854775808e18 <= scaled < 9.223372036854775808e18:
            raise OverflowError("timestamp out of range for C PyTime_t")
        ns = _math.ceil(scaled) if scaled >= 0 else _math.floor(scaled)
    else:
        try:
            seconds = _index(value)
        except TypeError:
            raise TypeError("'%s' object cannot be interpreted as an integer "
                            "or float" % _qualified_name(value)) from None
        ns = seconds * _NS
        if not _PYTIME_MIN <= ns <= _PYTIME_MAX:
            raise OverflowError("timestamp out of range for C PyTime_t")
    if ns < 0:
        raise ValueError("Timeout value out of range")
    # _PyTime_AsSecondsDouble
    if ns % _NS == 0:
        return float(ns // _NS)
    return ns / 1e9


# --- getnameinfo --------------------------------------------------------

def getnameinfo(*args):
    """getnameinfo((host, port[, flowinfo[, scope_id]]), flags): the
    checks socket_getnameinfo() makes, then the lookup."""
    if len(args) != 2:
        raise TypeError("getnameinfo() takes exactly 2 arguments (%d given)"
                        % len(args))
    sa, flags = args
    flags = _int(flags)
    if not isinstance(sa, tuple):
        raise TypeError("getnameinfo() argument 1 must be a tuple")
    if not 2 <= len(sa) <= 4 or not isinstance(sa[0], str):
        raise TypeError("getnameinfo(): illegal sockaddr argument")
    host = _no_nul(sa[0])
    port = _int(sa[1])
    flowinfo = scope_id = 0
    if len(sa) > 2:
        flowinfo = _index(sa[2]) & 0xffffffff
    if len(sa) > 3:
        scope_id = _index(sa[3]) & 0xffffffff
    if flowinfo > 0xfffff:
        raise OverflowError("getnameinfo(): flowinfo must be 0-1048575.")
    # AI_NUMERICHOST: only an address, never a name to resolve.  SOCK_DGRAM
    # is what socket_getnameinfo() asks for, to get one answer and not three.
    found = _socket.___addrinfo___(host, str(port),
                                   (_AI_NUMERICHOST, 0, _SOCK_DGRAM, 0))
    if len(found) > 1:
        raise OSError("sockaddr resolved to multiple addresses")
    family, _, _, address = found[0]
    if family == _socket.AF_INET:
        if len(sa) != 2:
            raise OSError("IPv4 sockaddr must be 2 tuple")
    else:
        # struct sockaddr_in6: flowinfo at 4, big-endian, scope_id at 24.
        address = (address[:4] + flowinfo.to_bytes(4, 'big') + address[8:24]
                   + scope_id.to_bytes(4, _sys.byteorder))
    return _socket.___nameinfo___(address, True, flags)


# --- gethostbyaddr() ----------------------------------------------------

def gethostbyaddr(host):
    """gethostbyaddr(host): (name, aliases, addresses), from the C library.
    host is an address, or a name, whose first address is looked up."""
    family, address = _first_address(lookup_name(host, 'gethostbyaddr'))
    # sin_addr is at 4 in a struct sockaddr_in, sin6_addr at 8 in a _in6.
    start, end = (4, 8) if family == _socket.AF_INET else (8, 24)
    name, aliases, packed = _socket.___hostbyaddr___(family, address[start:end])
    return name, aliases, [
        _socket.___nameinfo___(address[:start] + p + bytes(len(address) - end),
                               False, _socket.NI_NUMERICHOST)[0]
        for p in packed]


def _first_address(name, family=0):
    # setipaddr(): (family, struct sockaddr) of the first address name has,
    # in family if one is given.  For AF_INET6 an IPv4 address answers its
    # ::ffff: form: GemStone binds ::1 as 127.0.0.1, so that is the address an
    # IPv6 socket here reports, and glibc refuses it without the flag.
    if not name:
        found = _socket.___addrinfo___(
            None, '0', (_AI_PASSIVE, family, _SOCK_DGRAM, 0))
        if len(found) > 1:
            raise OSError("wildcard resolved to multiple address")
    else:
        if name == '<broadcast>':
            name = '255.255.255.255'
        # setipaddr() tries inet_pton() before getaddrinfo(), and Darwin's
        # reads 010.0.0.1 as 10.0.0.1 where getaddrinfo() reads octal.
        packed = _pton4(name)
        if packed is not None:
            name = '.'.join(map(str, packed.to_bytes(4, 'big')))
        flags = _AI_V4MAPPED if family == _socket.AF_INET6 else 0
        found = _socket.___addrinfo___(name, None, (flags, family, 0, 0))
    return found[0][0], found[0][3]


# --- socket() -----------------------------------------------------------

_IPPROTO_TCP, _IPPROTO_UDP = 6, 17
# Linux's SOCK_TYPE_MASK, SOCK_MAX and the two flags its socket() takes in
# the type.  GsSocket sets close-on-exec on every socket it makes.
_LINUX_TYPE_MASK, _LINUX_SOCK_MAX = 0xf, 11
_LINUX_SOCK_NONBLOCK, _LINUX_SOCK_CLOEXEC = 0x800, 0x80000


def _c_int(x):
    # Argument Clinic's int converter, PyLong_AsInt.
    n = _index(x)
    if not -2 ** 31 <= n < 2 ** 31:
        raise OverflowError("Python int too large to convert to C int")
    return n


def _refuse(name, strerror=None):
    code = getattr(_errno, name)
    cls = PermissionError if name == 'EPERM' else OSError
    raise cls(code, strerror or _os.strerror(code))


def socket_args(family, type, proto, inet6):
    """sock_initobj's family, type and proto, then what the platform's
    socket() says of them, as (family, type, proto, nonblocking).  -1 is
    the default, AF_INET, SOCK_STREAM and 0.  GsSocket makes TCP and UDP
    over IPv4 (and IPv6, inet6); for anything else this raises the OSError
    the platform's socket() would.  Raw sockets need privilege CPython
    usually lacks too: EPERM."""
    family, type, proto = _c_int(family), _c_int(type), _c_int(proto)
    family = _socket.AF_INET if family == -1 else family
    type = _SOCK_STREAM if type == -1 else type
    proto = 0 if proto == -1 else proto
    if family == 1:
        _refuse('EAFNOSUPPORT', 'AF_UNIX is not supported: GemStone GsSocket'
                ' has no Unix-domain sockets')
    if family not in (_socket.AF_INET, inet6):
        _refuse('EAFNOSUPPORT')
    nonblocking = False
    if _GLIBC:
        flags = type & ~_LINUX_TYPE_MASK
        if flags & ~(_LINUX_SOCK_NONBLOCK | _LINUX_SOCK_CLOEXEC):
            _refuse('EINVAL')
        nonblocking = bool(flags & _LINUX_SOCK_NONBLOCK)
        type &= _LINUX_TYPE_MASK
        if type >= _LINUX_SOCK_MAX:
            _refuse('EINVAL')
    if type == _SOCK_RAW:
        _refuse('EPERM')
    if type not in (_SOCK_STREAM, _SOCK_DGRAM):
        _refuse('ESOCKTNOSUPPORT' if _GLIBC else 'EPROTONOSUPPORT')
    own = _IPPROTO_TCP if type == _SOCK_STREAM else _IPPROTO_UDP
    if proto not in (0, own):
        # Darwin names a protocol of the other type; Linux does not.
        other = proto in (_IPPROTO_TCP, _IPPROTO_UDP)
        _refuse('EPROTOTYPE' if other and not _GLIBC else 'EPROTONOSUPPORT')
    return (family, type, proto, nonblocking)


# --- services -----------------------------------------------------------

def _str_arg(value, caller, n):
    # The "s" format, numbered as PyArg numbers it.
    if not isinstance(value, str):
        raise TypeError("%s() argument %d must be str, not %s"
                        % (caller, n, _arg_type_name(value)))
    return _no_nul(value)


def _numeric(name):
    # The C library's getservbyname() reads the services database only;
    # GsSocket's lookup also takes a number, so '80' was port 80.
    text = name.strip(_SPACE)
    return text.lstrip('+-').isdigit()


def servbyname(name, *proto):
    """getservbyname(name[, proto]): two strings, and a name that is a
    number is not a service.  Answers the name to look up."""
    _str_arg(name, 'getservbyname', 1)
    if proto:
        _str_arg(proto[0], 'getservbyname', 2)
    if _numeric(name):
        raise OSError("service/proto not found")
    return name


def servbyport(port, *proto):
    """getservbyport(port[, proto]): the "i" format, 0-65535, and a string.
    Answers the port."""
    port = _int(port)
    if proto:
        _str_arg(proto[0], 'getservbyport', 2)
    if not 0 <= port <= 0xffff:
        raise OverflowError("getservbyport: port must be 0-65535.")
    return port


def ifname(name):
    """if_nametoindex(name): PyUnicode_FSConverter's str, bytes or
    os.PathLike, without a NUL.  Answers the bytes the C library takes."""
    name = _os.fspath(name)
    data = _os.fsencode(name) if isinstance(name, str) else name
    if 0 in data:
        raise ValueError("embedded null byte")
    return data


def ifindex(value):
    """if_indextoname(index): an index that fits a C unsigned int."""
    n = _index(value)
    if n < 0:
        raise ValueError("Cannot convert negative int")
    if n > 0xffffffff:
        raise OverflowError("Python int too large for C unsigned int")
    return n


def peeked_address(raw):
    """(host, port) of the sender, from the struct sockaddr recvfrom() filled
    in, in the shape a datagram read answers.  Darwin's begins with a length
    byte and a family byte, Linux's with a two-byte family in host order;
    the port follows in network order, then an IPv4 address, or an IPv6 one
    after four bytes of flow information."""
    family = int.from_bytes(raw[0:2], 'little') if _GLIBC else raw[1]
    port = int.from_bytes(raw[2:4], 'big')
    if family == 2:
        return ('%d.%d.%d.%d' % tuple(raw[4:8]), port)
    return (_socket.inet_ntop(_socket.AF_INET6, bytes(raw[8:24])), port)


def datagram_address(sock, host, port):
    """The struct sockaddr of (host, port) for sock, as bytes: what
    getaddrinfo() answers for the host, with the port written into it.  The
    port is at the same place in both families' structs on both platforms
    (peeked_address)."""
    raw = bytearray(_first_address(host, int(sock.family))[1])
    raw[2:4] = port.to_bytes(2, 'big')
    return bytes(raw)

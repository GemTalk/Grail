"""gethostbyaddr() and getnameinfo() ask the C library, as CPython's do (#3364).

Grail asked GemStone, which looks an IPv4 address up as the IPv6 address it maps
to.  So 127.0.0.1, which /etc/hosts names, was a question for the DNS server on
Linux, and gethostbyaddr('127.0.0.1') failed when that server had no answer; an
address with no name came back as '::ffff:127.0.0.2'.  getnameinfo() ignored
every flag but NI_NUMERICHOST and never named a service, and the EAI_ and NI_
numbers were Linux's on every platform.

No row needs the network.  Where the answer depends on the machine (is there an
/etc/services, what is interface 1 called) the row compares it with what the
machine says elsewhere, so EXPECTED, CPython 3.14's output, is the same
everywhere.
"""

import socket
import sys

NUMERIC = socket.NI_NUMERICHOST | socket.NI_NUMERICSERV

DARWIN = {
    'NI_NOFQDN': 1, 'NI_NUMERICHOST': 2, 'NI_NAMEREQD': 4, 'NI_NUMERICSERV': 8,
    'NI_DGRAM': 16, 'EAI_ADDRFAMILY': 1, 'EAI_AGAIN': 2, 'EAI_BADFLAGS': 3,
    'EAI_FAIL': 4, 'EAI_FAMILY': 5, 'EAI_MEMORY': 6, 'EAI_NODATA': 7,
    'EAI_NONAME': 8, 'EAI_SERVICE': 9, 'EAI_SOCKTYPE': 10, 'EAI_SYSTEM': 11,
    'EAI_OVERFLOW': 14}
LINUX = {
    'NI_NUMERICHOST': 1, 'NI_NUMERICSERV': 2, 'NI_NOFQDN': 4, 'NI_NAMEREQD': 8,
    'NI_DGRAM': 16, 'EAI_BADFLAGS': -1, 'EAI_NONAME': -2, 'EAI_AGAIN': -3,
    'EAI_FAIL': -4, 'EAI_NODATA': -5, 'EAI_FAMILY': -6, 'EAI_SOCKTYPE': -7,
    'EAI_SERVICE': -8, 'EAI_ADDRFAMILY': -9, 'EAI_MEMORY': -10,
    'EAI_SYSTEM': -11, 'EAI_OVERFLOW': -12}


def constants():
    table = DARWIN if sys.platform == 'darwin' else LINUX
    return sorted(n for n, v in table.items() if getattr(socket, n, None) != v)


def gai_error(fn, *args):
    """The gaierror fn(*args) raises: which EAI_ number it carries, and that
    its text is there too."""
    try:
        return fn(*args)
    except socket.gaierror as exc:
        names = [n for n in ('EAI_NONAME', 'EAI_FAMILY', 'EAI_SERVICE')
                 if getattr(socket, n) == exc.errno]
        return names, len(exc.args), bool(exc.strerror)


def loopback():
    name, aliases, addresses = socket.gethostbyaddr('127.0.0.1')
    return name, type(aliases).__name__, addresses


def unnamed():
    """An address most machines have no name for: herror, or a name, but never
    the address dressed up as IPv6."""
    try:
        name = socket.gethostbyaddr('127.0.0.2')[0]
    except socket.herror as exc:
        return len(exc.args) == 2 and exc.errno > 0
    return '::ffff:' not in name


def service():
    try:
        expected = socket.getservbyport(80, 'tcp')
    except OSError:
        expected = '80'
    return socket.getnameinfo(('127.0.0.1', 80), socket.NI_NUMERICHOST) == (
        '127.0.0.1', expected)


def scoped():
    host, port = socket.getnameinfo(('fe80::1', 80, 0, 1), NUMERIC)
    return host == 'fe80::1%' + socket.if_indextoname(1), port


CHECKS = {
    'the NI_ and EAI_ numbers that are not the platform\'s': constants,
    'gethostbyaddr of the loopback address': loopback,
    'gethostbyaddr of bytes': lambda: socket.gethostbyaddr(b'127.0.0.1')[2],
    'gethostbyaddr of an address with no name': unnamed,
    'getnameinfo names the loopback address':
        lambda: socket.getnameinfo(('127.0.0.1', 80), socket.NI_NUMERICSERV),
    'getnameinfo with NI_NAMEREQD':
        lambda: socket.getnameinfo(('127.0.0.1', 80),
                                   socket.NI_NAMEREQD | socket.NI_NUMERICSERV),
    'getnameinfo of numbers only': lambda: socket.getnameinfo(('127.0.0.2', 80), NUMERIC),
    'getnameinfo names a service': service,
    'getnameinfo of an IPv6 address': lambda: socket.getnameinfo(('::1', 80, 0, 0), NUMERIC),
    'getnameinfo of an IPv6 address with a scope': scoped,
    'getnameinfo of a host name':
        lambda: gai_error(socket.getnameinfo, ('localhost', 80), 0),
    'getaddrinfo of an unknown family':
        lambda: gai_error(socket.getaddrinfo, '127.0.0.1', 80, 99),
    'getaddrinfo of a service name with AI_NUMERICSERV':
        lambda: gai_error(socket.getaddrinfo, '127.0.0.1', 'http', 0,
                          socket.SOCK_STREAM, 0, socket.AI_NUMERICSERV),
}


def run(fn):
    try:
        return repr(fn())
    except Exception as exc:
        return '%s: %s' % (type(exc).__name__, exc)


RESULTS = {label: run(fn) for label, fn in CHECKS.items()}

EXPECTED = {
    "the NI_ and EAI_ numbers that are not the platform's":
        '[]',
    'gethostbyaddr of the loopback address':
        "('localhost', 'list', ['127.0.0.1'])",
    'gethostbyaddr of bytes':
        "['127.0.0.1']",
    'gethostbyaddr of an address with no name':
        'True',
    'getnameinfo names the loopback address':
        "('localhost', '80')",
    'getnameinfo with NI_NAMEREQD':
        "('localhost', '80')",
    'getnameinfo of numbers only':
        "('127.0.0.2', '80')",
    'getnameinfo names a service':
        'True',
    'getnameinfo of an IPv6 address':
        "('::1', '80')",
    'getnameinfo of an IPv6 address with a scope':
        "(True, '80')",
    'getnameinfo of a host name':
        "(['EAI_NONAME'], 2, True)",
    'getaddrinfo of an unknown family':
        "(['EAI_FAMILY'], 2, True)",
    'getaddrinfo of a service name with AI_NUMERICSERV':
        "(['EAI_NONAME'], 2, True)",
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, RESULTS.get(k), v)
            for k, v in EXPECTED.items() if RESULTS.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in CHECKS:
            print('    %r:\n        %r,' % (k, RESULTS[k]))
    else:
        for k in CHECKS:
            print('%-4s %s: %s' % ('OK' if RESULTS[k] == EXPECTED.get(k) else 'FAIL',
                                   k, RESULTS[k]))

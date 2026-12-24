"""socket.getaddrinfo answers each address in its own family, as CPython's does.

Grail's getaddrinfo reported every address as AF_INET, the IPv6 ones too, with
a list for the sockaddr and proto 0, copied a requested family into its
results instead of filtering on it, and answered the loopback address for a
passive None host (#3052).  So ``http.server.test(bind='::')``, which picks
the server's family from the first result, made an IPv4 server
(test_httpservers' test_server_test_ipv6).

Only literal hosts are checked, so no row depends on the machine's resolver,
and families are compared by name: AF_INET6 is 30 on macOS and 10 on Linux.

Not checked, because Grail differs on purpose: a NAME, or a None host with no
family, answers no IPv6 result that GemStone would carry as an IPv4 one it
already answers (::1 beside 127.0.0.1, :: beside 0.0.0.0), so a server that
binds every result does not bind one port twice.  CPython answers both;
GetaddrinfoFamiliesTestCase pins Grail's answer.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import socket
import sys

r = {}


def infos(*args, **kwargs):
    """getaddrinfo's results, with family and type by name."""
    return [(socket.AddressFamily(family).name, socket.SocketKind(type_).name,
             proto, canonname, sockaddr)
            for family, type_, proto, canonname, sockaddr
            in socket.getaddrinfo(*args, **kwargs)]


def raised(*args, **kwargs):
    try:
        socket.getaddrinfo(*args, **kwargs)
    except Exception as e:
        return type(e).__name__
    return 'nothing raised'


def best_family(host):
    from http import server
    return socket.AddressFamily(server._get_best_family(host, 8000)[0]).name


STREAM, DGRAM = socket.SOCK_STREAM, socket.SOCK_DGRAM
PASSIVE = socket.AI_PASSIVE

r['IPv6 wildcard literal, passive'] = infos('::', 8000, 0, STREAM, 0, PASSIVE)
r['IPv6 loopback literal'] = infos('::1', 8000, 0, STREAM)
r['IPv6 literal, normalized'] = infos(
    '2001:0db8:85a3:0000:0000:8a2e:0370:7334', 8000, 0, STREAM)
r['IPv4 literal'] = infos('127.0.0.1', 8000, 0, STREAM)
r['a datagram result reports IPPROTO_UDP'] = infos('127.0.0.1', 53, 0, DGRAM)
r['None, AF_INET, passive'] = infos(None, 8000, socket.AF_INET, STREAM, 0, PASSIVE)
r['None, AF_INET'] = infos(None, 8000, socket.AF_INET, STREAM)
r['None, AF_INET6, passive'] = infos(None, 8000, socket.AF_INET6, STREAM, 0, PASSIVE)
r['None, AF_INET6'] = infos(None, 8000, socket.AF_INET6, STREAM)
r['an IPv6 literal asked for as AF_INET'] = raised('::1', 80, socket.AF_INET)
r['an unknown family'] = raised('127.0.0.1', 80, 99)
r['a service name under AI_NUMERICSERV'] = raised(
    '127.0.0.1', 'http', flags=socket.AI_NUMERICSERV)
r['a numeric str port'] = infos('127.0.0.1', '80', 0, STREAM)[0][4]
r['a bytes port'] = infos('127.0.0.1', b'80', 0, STREAM)[0][4]
r['a float port'] = raised('127.0.0.1', 8.5)
r['a lone surrogate port'] = raised('127.0.0.1', '\ud800')
r['keywords answer as positionals'] = (
    socket.getaddrinfo(host='::1', port=80, family=0, type=STREAM)
    == socket.getaddrinfo('::1', 80, 0, STREAM))
r["http.server's family for ::"] = best_family('::')
r["http.server's family for ::1"] = best_family('::1')
r["http.server's family for 127.0.0.1"] = best_family('127.0.0.1')

EXPECTED = {
    'IPv4 literal': [('AF_INET', 'SOCK_STREAM', 6, '', ('127.0.0.1', 8000))],
    'IPv6 literal, normalized': [('AF_INET6', 'SOCK_STREAM', 6, '', ('2001:db8:85a3::8a2e:370:7334', 8000, 0, 0))],
    'IPv6 loopback literal': [('AF_INET6', 'SOCK_STREAM', 6, '', ('::1', 8000, 0, 0))],
    'IPv6 wildcard literal, passive': [('AF_INET6', 'SOCK_STREAM', 6, '', ('::', 8000, 0, 0))],
    'None, AF_INET': [('AF_INET', 'SOCK_STREAM', 6, '', ('127.0.0.1', 8000))],
    'None, AF_INET, passive': [('AF_INET', 'SOCK_STREAM', 6, '', ('0.0.0.0', 8000))],
    'None, AF_INET6': [('AF_INET6', 'SOCK_STREAM', 6, '', ('::1', 8000, 0, 0))],
    'None, AF_INET6, passive': [('AF_INET6', 'SOCK_STREAM', 6, '', ('::', 8000, 0, 0))],
    'a bytes port': ('127.0.0.1', 80),
    'a datagram result reports IPPROTO_UDP': [('AF_INET', 'SOCK_DGRAM', 17, '', ('127.0.0.1', 53))],
    'a float port': 'OSError',
    'a lone surrogate port': 'UnicodeEncodeError',
    'a numeric str port': ('127.0.0.1', 80),
    'a service name under AI_NUMERICSERV': 'gaierror',
    'an IPv6 literal asked for as AF_INET': 'gaierror',
    'an unknown family': 'gaierror',
    "http.server's family for 127.0.0.1": 'AF_INET',
    "http.server's family for ::": 'AF_INET6',
    "http.server's family for ::1": 'AF_INET6',
    'keywords answer as positionals': True,
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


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

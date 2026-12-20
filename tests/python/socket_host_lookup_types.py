"""socket's host lookups answer CPython's shapes: a tuple of (str, list, list).

``gethostbyaddr`` and ``gethostbyname_ex`` answered a bare Smalltalk Array,
which is neither a tuple nor a list in Grail.  So ``socket.getfqdn``, which
inserts the host name into the alias list, raised ``AttributeError: 'Array'
object has no attribute 'insert'``.  CPython's ``http.server`` calls
``getfqdn`` when it binds, so every ``HTTPServer`` died in its constructor
(test_xmlrpc's test_keepalive_disconnect).

Only the shapes are compared: the alias and address lists themselves depend
on the machine's resolver.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import socket
import sys

r = {}


def shape(value):
    if not isinstance(value, tuple):
        return 'not a tuple: ' + type(value).__name__
    return '(%s)' % ', '.join(type(v).__name__ for v in value)


r['gethostbyaddr shape'] = shape(socket.gethostbyaddr('127.0.0.1'))
r['gethostbyname_ex shape'] = shape(socket.gethostbyname_ex('localhost'))
aliases = socket.gethostbyaddr('127.0.0.1')[1]
aliases.append('extra')
r['alias list takes an append'] = aliases[-1]
r['getfqdn answers a str'] = type(socket.getfqdn('127.0.0.1')).__name__
r['127.0.0.1 is among its own addresses'] = '127.0.0.1' in socket.gethostbyaddr('127.0.0.1')[2]

EXPECTED = {
    '127.0.0.1 is among its own addresses': True,
    'alias list takes an append': 'extra',
    'getfqdn answers a str': 'str',
    'gethostbyaddr shape': '(str, list, list)',
    'gethostbyname_ex shape': '(str, list, list)',
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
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

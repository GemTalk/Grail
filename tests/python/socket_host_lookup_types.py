"""socket's host lookups answer CPython's shapes: a tuple of (str, list, list).

``gethostbyaddr`` and ``gethostbyname_ex`` answered a bare Smalltalk Array,
which is neither a tuple nor a list in Grail.  So ``socket.getfqdn``, which
inserts the host name into the alias list, raised ``AttributeError: 'Array'
object has no attribute 'insert'``.  CPython's ``http.server`` calls
``getfqdn`` when it binds, so every ``HTTPServer`` died in its constructor
(test_xmlrpc's test_keepalive_disconnect).

Only the shapes are compared: the alias and address lists themselves depend
on the machine's resolver.  So does whether there is an answer at all: on one
CI runner the reverse lookup of 127.0.0.1 failed with herror (#2836), as
CPython's can on a host whose resolver asks DNS before /etc/hosts.  A lookup
the resolver cannot answer has no shape to check, so its checks record
UNRESOLVED, which agrees with any expectation; a wrong shape still fails
wherever the resolver answers.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import socket
import sys

r = {}
UNRESOLVED = 'unresolved by this machine'


def shape(value):
    if not isinstance(value, tuple):
        return 'not a tuple: ' + type(value).__name__
    return '(%s)' % ', '.join(type(v).__name__ for v in value)


def check(label, thunk):
    """r[label] = thunk(), or UNRESOLVED if the lookup in it has no answer
    here: herror and gaierror are both OSErrors."""
    try:
        r[label] = thunk()
    except OSError:
        r[label] = UNRESOLVED


def alias_append():
    aliases = socket.gethostbyaddr('127.0.0.1')[1]
    aliases.append('extra')
    return aliases[-1]


check('gethostbyaddr shape', lambda: shape(socket.gethostbyaddr('127.0.0.1')))
check('gethostbyname_ex shape', lambda: shape(socket.gethostbyname_ex('localhost')))
check('alias list takes an append', alias_append)
check('getfqdn answers a str', lambda: type(socket.getfqdn('127.0.0.1')).__name__)
check('127.0.0.1 is among its own addresses',
      lambda: '127.0.0.1' in socket.gethostbyaddr('127.0.0.1')[2])

EXPECTED = {
    '127.0.0.1 is among its own addresses': True,
    'alias list takes an append': 'extra',
    'getfqdn answers a str': 'str',
    'gethostbyaddr shape': '(str, list, list)',
    'gethostbyname_ex shape': '(str, list, list)',
}


def agrees(actual, expected):
    return actual == expected or actual == UNRESOLVED


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if not agrees(r.get(k), v)]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if agrees(actual, EXPECTED[k]) else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)

"""socket.if_nameindex(), if_nametoindex() and if_indextoname(), as
CPython's are.

Grail's sockets are GemStone GsSockets, which have no interface table.
Before this fixture if_nameindex() refused every call ("if_nameindex() is
not supported"), and if_nametoindex and if_indextoname did not exist
(test_socket's testInterfaceNameIndex, and the two testInvalidInterface
tests that skip without them).

The interfaces are the machine's own, so the rows check what holds on every
machine: the types, that names and indices round trip, and how arguments
are converted and refused.  A name or index with no interface is OSError
with an errno, which is ENXIO on Darwin and ENODEV or ENXIO on Linux, so
only its presence is shown.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
SocketInterfaceNamesTestCase asserts is empty.
"""

import socket
import sys

r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


def outcome(thunk):
    # The answer, or the exception: an OSError by whether it has an errno,
    # anything else by class and message.
    try:
        return repr(thunk())
    except OSError as e:
        return '%s errno set: %s' % (type(e).__name__, e.errno is not None)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def interfaces():
    return socket.if_nameindex()


def shape():
    found = interfaces()
    indices = [index for index, name in found]
    names = [name for index, name in found]
    return [type(found).__name__, len(found) > 0,
            all(type(pair) is tuple and len(pair) == 2 for pair in found),
            all(type(index) is int and index > 0 for index in indices),
            all(type(name) is str and name for name in names),
            len(set(indices)) == len(indices), len(set(names)) == len(names)]


t('if_nameindex is a list of (index, name) tuples', shape)


def round_trip():
    return [(socket.if_nametoindex(name) == index,
             socket.if_indextoname(index) == name)
            for index, name in interfaces()
            if (socket.if_nametoindex(name) != index
                or socket.if_indextoname(index) != name)]


t("every interface's name and index round trip (the ones that do not)",
  round_trip)


class PathLike:
    def __init__(self, path):
        self.path = path

    def __fspath__(self):
        return self.path


def name_kinds():
    index, name = interfaces()[0]
    return [socket.if_nametoindex(name.encode()) == index,
            socket.if_nametoindex(PathLike(name)) == index,
            socket.if_nametoindex(PathLike(name.encode())) == index]


t('a name may be bytes or os.PathLike', name_kinds)


def index_kinds():
    index, name = interfaces()[0]

    class Index:
        def __index__(self):
            return index

    return [socket.if_indextoname(Index()) == name,
            outcome(lambda: socket.if_indextoname(True) == socket.if_indextoname(1))]


t('an index may be any __index__ object', index_kinds)


NOT_INTERFACE_NAMES = ['_DEADBEEF', '', b'', 'x' * 100]


def unknown_names():
    return [outcome(lambda v=v: socket.if_nametoindex(v))
            for v in NOT_INTERFACE_NAMES]


t('if_nametoindex of names that are not interfaces', unknown_names)


BAD_NAMES = [None, 0, 1.5, bytearray(b'lo'), 'a\0b', b'a\0b', PathLike(3)]


def bad_names():
    return [outcome(lambda v=v: socket.if_nametoindex(v)) for v in BAD_NAMES]


t('if_nametoindex argument checks', bad_names)


def unknown_indices():
    known = {index for index, name in interfaces()}
    return [outcome(lambda v=v: socket.if_indextoname(v))
            for v in (0, 2 ** 31, 2 ** 32 - 1) if v not in known]


t('if_indextoname of indices that are not interfaces', unknown_indices)


BAD_INDICES = [-1, -2 ** 40, 2 ** 32, 2 ** 64, 2 ** 1000, None, 1.5, '1',
               '_DEADBEEF', b'1']


def bad_indices():
    return [outcome(lambda v=v: socket.if_indextoname(v)) for v in BAD_INDICES]


t('if_indextoname argument checks', bad_indices)


def nameindex_arguments():
    try:
        socket.if_nameindex(1)
    except TypeError:
        return 'TypeError'
    return 'no error'


t('if_nameindex takes no arguments', nameindex_arguments)


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    'a name may be bytes or os.PathLike': '[True, True, True]',
    'an index may be any __index__ object': "[True, 'True']",
    "every interface's name and index round trip (the ones that do not)": '[]',
    'if_indextoname argument checks': '[\'ValueError: Cannot convert negative int\', \'ValueError: Cannot convert negative int\', \'OverflowError: Python int too large for C unsigned int\', \'OverflowError: Python int too large for C unsigned int\', \'OverflowError: Python int too large for C unsigned int\', "TypeError: \'NoneType\' object cannot be interpreted as an integer", "TypeError: \'float\' object cannot be interpreted as an integer", "TypeError: \'str\' object cannot be interpreted as an integer", "TypeError: \'str\' object cannot be interpreted as an integer", "TypeError: \'bytes\' object cannot be interpreted as an integer"]',
    'if_indextoname of indices that are not interfaces': "['OSError errno set: True', 'OSError errno set: True', 'OSError errno set: True']",
    'if_nameindex is a list of (index, name) tuples': "['list', True, True, True, True, True, True]",
    'if_nameindex takes no arguments': "'TypeError'",
    'if_nametoindex argument checks': "['TypeError: expected str, bytes or os.PathLike object, not NoneType', 'TypeError: expected str, bytes or os.PathLike object, not int', 'TypeError: expected str, bytes or os.PathLike object, not float', 'TypeError: expected str, bytes or os.PathLike object, not bytearray', 'ValueError: embedded null byte', 'ValueError: embedded null byte', 'TypeError: expected PathLike.__fspath__() to return str or bytes, not int']",
    'if_nametoindex of names that are not interfaces': "['OSError errno set: True', 'OSError errno set: True', 'OSError errno set: True', 'OSError errno set: True']",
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

"""What str() of an OSError shows when its fields are set or deleted after it is
made.

CPython reads the fields each time: a filename that is set is always shown,
with None for a missing errno or strerror, and without one the errno form needs
both.  Grail decided from the errno alone, so a filename put on an error made
from a message was not shown.  shutil makes such an error in rmtree.
"""


def text(args, **fields):
    e = OSError(*args)
    for name, value in fields.items():
        setattr(e, name, value)
    return str(e)


def deleted(name):
    e = OSError(2, 'x', 'f', None, 'g')
    delattr(e, name)
    delattr(e, name)
    return str(e), getattr(e, name), e.args


r = {}
r['message and filename'] = text(('msg',), filename='p')
r['nothing and filename'] = text((), filename='p')
r['message and both filenames'] = text(('msg',), filename='p', filename2='q')
r['message and errno'] = text(('msg',), errno=5)
r['message and strerror'] = text(('msg',), strerror='s')
r['message, errno and strerror'] = text(('msg',), errno=5, strerror='s')
r['filename None'] = text((2, 'x'), filename=None)
r['filename argument None'] = text((2, 'x', None))
r['errno None'] = text((2, 'x'), errno=None)
r['strerror None'] = text((2, 'x'), strerror=None)
r['filename2 alone'] = text((2, 'x'), filename2='q')
r['two filenames'] = text((2, 'x', 'a', None, 'b'))
r['filename2 argument alone'] = text((2, 'x', None, None, 'b'))
r['both None'] = text((None, None))
for name in ('errno', 'strerror', 'filename', 'filename2'):
    r['deleted ' + name] = deleted(name)


class Own(OSError):
    """Parses its own arguments, so its fields start out unset."""

    def __init__(self, a):
        self.a = a


r['own init'] = str(Own('z'))
e = Own('z')
e.filename = 'k'
r['own init and filename'] = str(e)


class Named(OSError):
    log = []

    @property
    def filename(self):
        return 'prop'

    @filename.deleter
    def filename(self):
        self.log.append('deleter')


e = Named('m')
del e.filename
r['a property of that name'] = Named.log, e.filename, str(e)

EXPECTED = {
    'message and filename': "[Errno None] None: 'p'",
    'nothing and filename': "[Errno None] None: 'p'",
    'message and both filenames': "[Errno None] None: 'p' -> 'q'",
    'message and errno': 'msg',
    'message and strerror': 'msg',
    'message, errno and strerror': '[Errno 5] s',
    'filename None': '[Errno 2] x: None',
    'filename argument None': '[Errno 2] x',
    'errno None': '[Errno None] x',
    'strerror None': '[Errno 2] None',
    'filename2 alone': '[Errno 2] x',
    'two filenames': "[Errno 2] x: 'a' -> 'b'",
    'filename2 argument alone': '[Errno 2] x',
    'both None': '[Errno None] None',
    'deleted errno': ("[Errno None] x: 'f' -> 'g'", None, (2, 'x')),
    'deleted strerror': ("[Errno 2] None: 'f' -> 'g'", None, (2, 'x')),
    'deleted filename': ('[Errno 2] x', None, (2, 'x')),
    'deleted filename2': ("[Errno 2] x: 'f'", None, (2, 'x')),
    'own init': '',
    'own init and filename': "[Errno None] None: 'k'",
    'a property of that name': (['deleter'], 'prop', 'm'),
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))

"""A class that lists a plain mixin before io.BytesIO or io.StringIO is one.

CPython builds ``class C(Mixin, io.BytesIO)`` on BytesIO's layout, its solid
base, whatever order the bases come in, and the mixin's methods come first
in the MRO.  CPython's test_io does exactly this for its mock raw files:
``class CMockFileIO(MockFileIO, io.BytesIO)``, ``CMockUnseekableIO`` and
``CMockCharPseudoDevFileIO``.

Grail rooted such a class at the mixin, so its instances were no BytesIO:
BytesIO's read sent a Grail-internal ___startOver to an object without it,
and ``CMockUnseekableIO(b'x')`` refused its argument.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import io
import sys

r = {}


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


class MockFileIO:
    """test_io's mock: records each read's size, around the base's read."""

    def __init__(self, data):
        self.read_history = []
        super().__init__(data)

    def read(self, n=None):
        res = super().read(n)
        self.read_history.append(None if res is None else len(res))
        return res


class MockUnseekableIO:
    """test_io's mock: no __init__ of its own, and refuses to seek."""

    def seekable(self):
        return False


class MockCharPseudoDevFileIO(MockFileIO):
    """test_io's mock: a mixin over a mixin, answering 0 for seek and tell."""

    def seek(self, pos, whence=0):
        return 0

    def tell(self):
        return 0


class CMockFileIO(MockFileIO, io.BytesIO):
    pass


class CMockUnseekableIO(MockUnseekableIO, io.BytesIO):
    pass


class CMockCharPseudoDevFileIO(MockCharPseudoDevFileIO, io.BytesIO):
    pass


class MockText:
    def __init__(self, data):
        self.made = True
        super().__init__(data)


class CMockText(MockText, io.StringIO):
    pass


class BaseFirst(io.BytesIO, MockUnseekableIO):
    pass


def names(c):
    """c's MRO up to its io class: the order of the mixins and the base.

    What comes after the io class is #3359, so it is left out."""
    mro = [k.__name__ for k in c.__mro__]
    end = [n in ('BytesIO', 'StringIO') for n in mro].index(True)
    return mro[:end + 1]


def reads():
    m = CMockFileIO(b'abcdef')
    return (m.read(2), m.read(), m.read(), m.read_history)


r['a mixin __init__ reaching BytesIO, then its read'] = outcome(reads)


def unseekable():
    m = CMockUnseekableIO(b'xyz')
    return (m.read(), m.seekable(), m.tell(), m.getvalue())


r['a mixin with no __init__ before BytesIO'] = outcome(unseekable)


def pseudo_dev():
    m = CMockCharPseudoDevFileIO(b'hello')
    return (m.read(3), m.seek(10), m.tell(), m.read(), m.read_history)


r['a mixin over a mixin before BytesIO'] = outcome(pseudo_dev)


def writes():
    m = CMockUnseekableIO()
    m.write(b'ab')
    m.write(b'cd')
    return (m.getvalue(), m.tell(), bytes(m.getbuffer()))


r['writing through it'] = outcome(writes)


def text():
    m = CMockText('one\ntwo\n')
    return (m.made, m.readline(), m.read(), m.getvalue())


r['a mixin before StringIO'] = outcome(text)


def kinds():
    made = [(CMockFileIO(b'a'), io.BytesIO), (CMockUnseekableIO(b'a'), io.BytesIO),
            (CMockCharPseudoDevFileIO(b'a'), io.BytesIO),
            (CMockText('a'), io.StringIO)]
    return [(type(o).__name__, type(o).__base__.__name__, isinstance(o, base))
            for o, base in made]


r['__base__ and isinstance'] = outcome(kinds)

r['the MRO up to the io class'] = outcome(lambda: [names(c) for c in (
    CMockFileIO, CMockUnseekableIO, CMockCharPseudoDevFileIO, CMockText)])


def from_type():
    C = type('C', (MockUnseekableIO, io.BytesIO), {})
    m = C(b'q')
    return (C.__base__.__name__, m.read(), m.seekable())


r['3-argument type() with a mixin first'] = outcome(from_type)


def base_first():
    m = BaseFirst(b'xy')
    return (BaseFirst.__base__.__name__, m.read(), m.seekable())


r['BytesIO listed first'] = outcome(base_first)


def closing():
    m = CMockUnseekableIO(b'z')
    with m:
        pass
    return (m.closed, outcome(m.read))


r['closing one'] = outcome(closing)


EXPECTED = {
    '3-argument type() with a mixin first': ('BytesIO', b'q', False),
    'BytesIO listed first': ('BytesIO', b'xy', True),
    '__base__ and isinstance': [('CMockFileIO', 'BytesIO', True), ('CMockUnseekableIO', 'BytesIO', True), ('CMockCharPseudoDevFileIO', 'BytesIO', True), ('CMockText', 'StringIO', True)],
    'a mixin __init__ reaching BytesIO, then its read': (b'ab', b'cdef', b'', [2, 4, 0]),
    'a mixin before StringIO': (True, 'one\n', 'two\n', 'one\ntwo\n'),
    'a mixin over a mixin before BytesIO': (b'hel', 0, 0, b'lo', [3, 2]),
    'a mixin with no __init__ before BytesIO': (b'xyz', False, 3, b'xyz'),
    'closing one': (True, 'ValueError'),
    'the MRO up to the io class': [['CMockFileIO', 'MockFileIO', 'BytesIO'], ['CMockUnseekableIO', 'MockUnseekableIO', 'BytesIO'], ['CMockCharPseudoDevFileIO', 'MockCharPseudoDevFileIO', 'MockFileIO', 'BytesIO'], ['CMockText', 'MockText', 'StringIO']],
    'writing through it': (b'abcd', 4, b'abcd'),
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

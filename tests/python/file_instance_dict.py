"""The files open() and io.FileIO() return answer ``__dict__``, holding only
their attributes.

They took attributes, and vars() answered, but reading ``f.__dict__`` raised
AttributeError, so ``hasattr(f, '__dict__')`` was False, and vars() listed
Grail's own state for the file (_gsfile, _closed, _readable, ...) beside what
was assigned (#3336).  CPython's files all carry a __dict__ (_io._IOBase's),
and it holds only attributes: ``name`` on a FileIO, and ``mode`` on the text
file open() makes, which sets it there.  A buffered or text file's ``name`` is
a property reading the file under it, so no buffered or text file lists one.

A subclass keeps the base's __dict__ whatever its own __slots__ says: Grail
made ``class F(io.FileIO): __slots__ = ()`` strict, so ``F(path)`` raised on
storing the file's name.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import io
import os
import sys
import tempfile
import weakref

r = {}

_DIR = tempfile.mkdtemp()
PATH = os.path.join(_DIR, 'f')
with open(PATH, 'wb') as _f:
    _f.write(b'abc\n')


def outcome(f):
    """f's answer, or its exception's type name."""
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def message(f):
    """f's exception, as its type name and text."""
    try:
        f()
    except Exception as e:
        return (type(e).__name__, str(e))
    return 'no error'


KINDS = (
    lambda: io.FileIO(PATH),
    lambda: open(PATH, 'rb'),
    lambda: open(PATH, 'ab'),
    lambda: open(PATH, 'rb+'),
    lambda: open(PATH, encoding='utf-8'),
    lambda: open(PATH, 'a', encoding='utf-8'),
)


def each(f):
    """f's outcome for a fresh file of each kind, closed afterwards."""
    out = []
    for make in KINDS:
        o = make()
        try:
            out.append(outcome(lambda: f(o)))
        finally:
            o.close()
    return out


r['type of each kind'] = each(lambda o: type(o).__name__)
r['a fresh file lists only its attributes'] = each(lambda o: sorted(o.__dict__))
r['hasattr __dict__'] = each(lambda o: hasattr(o, '__dict__'))
r['vars agrees with the dict'] = each(lambda o: dict(vars(o)) == dict(o.__dict__))
r['no implementation state in the dict'] = each(
    lambda o: [k for k in ('_gsfile', '_closed', '_mode', '_name', '_fileno', '_layers')
               if k in o.__dict__])


def stored(o):
    o.x = 1
    return sorted(o.__dict__)


r['an assigned attribute is in the dict'] = each(stored)


def write_through(o):
    o.__dict__['y'] = 2
    return o.y


r['a store through the dict is an attribute'] = each(write_through)


def delete_through(o):
    o.x = 1
    del o.__dict__['x']
    return (hasattr(o, 'x'), sorted(o.__dict__))


r['a delete through the dict removes the attribute'] = each(delete_through)


def still_a_file(o):
    o.__dict__['z'] = 3
    return (o.closed, o.fileno() >= 0, o.seekable(), sorted(o.__dict__))


r['the file is untouched by the dict'] = each(still_a_file)


def after_close(o):
    # CPython's IOBase.close() marks a raw file closed by storing
    # __IOBase_closed in its __dict__ (Modules/_io/iobase.c), an implementation
    # detail Grail keeps elsewhere, so that one name is left out.
    o.close()
    o.w = 4
    return sorted(k for k in o.__dict__ if k != '__IOBase_closed')


r['a closed file keeps its dict'] = each(after_close)


def values(o):
    d = o.__dict__
    return (d.get('name') == PATH, d.get('mode'))


r['the values stored'] = each(values)


def text_modes():
    out = []
    for mode in ('r', 'rt', 'r+', 'a+', 'w'):
        p = os.path.join(_DIR, 'm')
        with open(p, mode if 'w' in mode or 'a' in mode else 'w', encoding='utf-8'):
            pass
        with open(p, mode, encoding='utf-8') as f:
            out.append(dict(f.__dict__))
    return out


r['a text file stores the mode it was opened with'] = outcome(text_modes)


def layers():
    with open(PATH, encoding='utf-8') as t:
        b = t.buffer
        return (type(b).__name__, sorted(b.__dict__), type(b.raw).__name__,
                sorted(b.raw.__dict__), b.raw.__dict__['name'] == PATH)


r['the layers under a text file'] = outcome(layers)


def over_a_descriptor():
    with open(PATH, 'rb') as f:
        with open(f.fileno(), encoding='utf-8', closefd=False) as t:
            return (sorted(t.__dict__), t.__dict__['mode'], t.name == f.fileno())


r['a text file over a descriptor'] = outcome(over_a_descriptor)


def plain_subclass():
    class P(io.FileIO):
        pass
    with P(PATH) as p:
        p.x = 1
        return ('__dict__' in P.__dict__, '__weakref__' in P.__dict__, sorted(p.__dict__),
                sorted(vars(p)), p.read())


r['plain subclass'] = outcome(plain_subclass)


def empty_slots_subclass():
    class S(io.FileIO):
        __slots__ = ()
    with S(PATH) as s:
        s.x = 1
        return ('__dict__' in S.__dict__, sorted(s.__dict__), s.read())


r['subclass with empty __slots__'] = outcome(empty_slots_subclass)


def named_slots_subclass():
    class T(io.FileIO):
        __slots__ = ('a',)
    with T(PATH) as t:
        t.a = 1
        t.x = 2
        return (t.a, sorted(t.__dict__), t.read())


r['subclass with named __slots__'] = outcome(named_slots_subclass)


def slots_names(name):
    return message(lambda: type('U', (io.FileIO,), {'__slots__': (name,)}))


r['__slots__ naming __dict__'] = slots_names('__dict__')
r['__slots__ naming __weakref__'] = slots_names('__weakref__')


def slotted_weakref():
    class S(io.FileIO):
        __slots__ = ()
    with S(PATH) as s:
        return weakref.ref(s)() is s


r['a slotted subclass is weakly referenceable'] = outcome(slotted_weakref)


def classes():
    out = []
    for make in KINDS:
        with make() as o:
            out.append(type(o))
    return out


r['the class namespace does not list __dict__'] = [
    '__dict__' in cls.__dict__ for cls in classes()]
r['dir of the class lists __dict__'] = ['__dict__' in dir(cls) for cls in classes()]


EXPECTED = {
    '__slots__ naming __dict__': ('TypeError', '__dict__ slot disallowed: we already got one'),
    '__slots__ naming __weakref__': ('TypeError', '__weakref__ slot disallowed: we already got one'),
    'a closed file keeps its dict': [['name', 'w'], ['w'], ['w'], ['w'], ['mode', 'w'], ['mode', 'w']],
    'a delete through the dict removes the attribute': [(False, ['name']), (False, []), (False, []), (False, []), (False, ['mode']), (False, ['mode'])],
    'a fresh file lists only its attributes': [['name'], [], [], [], ['mode'], ['mode']],
    'a slotted subclass is weakly referenceable': True,
    'a store through the dict is an attribute': [2, 2, 2, 2, 2, 2],
    'a text file over a descriptor': (['mode'], 'r', True),
    'a text file stores the mode it was opened with': [{'mode': 'r'}, {'mode': 'rt'}, {'mode': 'r+'}, {'mode': 'a+'}, {'mode': 'w'}],
    'an assigned attribute is in the dict': [['name', 'x'], ['x'], ['x'], ['x'], ['mode', 'x'], ['mode', 'x']],
    'dir of the class lists __dict__': [True, True, True, True, True, True],
    'hasattr __dict__': [True, True, True, True, True, True],
    'no implementation state in the dict': [[], [], [], [], [], []],
    'plain subclass': (False, False, ['name', 'x'], ['name', 'x'], b'abc\n'),
    'subclass with empty __slots__': (False, ['name', 'x'], b'abc\n'),
    'subclass with named __slots__': (1, ['name', 'x'], b'abc\n'),
    'the class namespace does not list __dict__': [False, False, False, False, False, False],
    'the file is untouched by the dict': [(False, True, True, ['name', 'z']), (False, True, True, ['z']), (False, True, True, ['z']), (False, True, True, ['z']), (False, True, True, ['mode', 'z']), (False, True, True, ['mode', 'z'])],
    'the layers under a text file': ('BufferedReader', [], 'FileIO', ['name'], True),
    'the values stored': [(True, None), (False, None), (False, None), (False, None), (False, 'r'), (False, 'a')],
    'type of each kind': ['FileIO', 'BufferedReader', 'BufferedWriter', 'BufferedRandom', 'TextIOWrapper', 'TextIOWrapper'],
    'vars agrees with the dict': [True, True, True, True, True, True],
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

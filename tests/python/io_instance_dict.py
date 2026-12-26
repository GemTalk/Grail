"""io.StringIO and io.BytesIO instances answer ``__dict__``.

Both take attributes, and vars() listed them, but reading ``o.__dict__``
raised AttributeError, so ``hasattr(o, '__dict__')`` was False (#3248).
CPython's io streams all carry a __dict__ (_io._IOBase's), and a subclass
keeps it whatever its own __slots__ says.  Grail made ``class S(io.StringIO):
__slots__ = ()`` strict, so ``S().x = 1`` raised, and listed __dict__ and
__weakref__ in a plain subclass's namespace, where CPython lists neither.
CPython's test_io found it: CIOTest.test_types_have_dict.

The stream's own state is no attribute: a fresh stream's __dict__ is empty
however much it holds.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import io
import sys
import weakref

r = {}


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


STREAMS = ((io.StringIO, 'text'), (io.BytesIO, b'bytes'))


def each(f):
    """f's outcome for each stream class, given the class and a value."""
    return [outcome(lambda: f(cls, value)) for cls, value in STREAMS]


def fresh(cls, value):
    return dict(cls(value).__dict__)


r['fresh stream has an empty dict'] = each(fresh)
r['hasattr __dict__'] = each(lambda cls, value: hasattr(cls(), '__dict__'))


def stored(cls, value):
    o = cls()
    o.x = 1
    return dict(o.__dict__)


r['an assigned attribute is in the dict'] = each(stored)


def vars_agrees(cls, value):
    o = cls(value)
    o.x = 1
    return (dict(vars(o)), dict(vars(o)) == dict(o.__dict__))


r['vars agrees with the dict'] = each(vars_agrees)


def write_through(cls, value):
    o = cls()
    o.__dict__['y'] = 2
    return o.y


r['a store through the dict is an attribute'] = each(write_through)


def delete_through(cls, value):
    o = cls()
    o.x = 1
    del o.__dict__['x']
    return (hasattr(o, 'x'), dict(o.__dict__))


r['a delete through the dict removes the attribute'] = each(delete_through)


def update_through(cls, value):
    o = cls()
    o.__dict__.update(a=1, b=2)
    return (o.a, o.b, sorted(o.__dict__))


r['update through the dict'] = each(update_through)


def stream_unaffected(cls, value):
    o = cls()
    o.__dict__['z'] = 3
    o.write(value)
    return (o.getvalue(), o.tell(), dict(o.__dict__))


r['the stream is untouched by the dict'] = each(stream_unaffected)


def after_close(cls, value):
    o = cls(value)
    o.close()
    o.w = 4
    return dict(o.__dict__)


r['a closed stream keeps its dict'] = each(after_close)


def plain_subclass(cls, value):
    class P(cls):
        pass
    p = P(value)
    p.x = 1
    return ('__dict__' in P.__dict__, '__weakref__' in P.__dict__,
            dict(p.__dict__), dict(vars(p)), p.getvalue())


r['plain subclass'] = each(plain_subclass)


def empty_slots_subclass(cls, value):
    class S(cls):
        __slots__ = ()
    s = S(value)
    s.x = 1
    return ('__dict__' in S.__dict__, dict(s.__dict__), dict(vars(s)), s.getvalue())


r['subclass with empty __slots__'] = each(empty_slots_subclass)


def named_slots_subclass(cls, value):
    class T(cls):
        __slots__ = ('a',)
    t = T(value)
    t.a = 1
    t.x = 2
    return (t.a, dict(t.__dict__), t.getvalue())


r['subclass with named __slots__'] = each(named_slots_subclass)


def slots_names(cls, name):
    return message(lambda: type('U', (cls,), {'__slots__': (name,)}))


r['__slots__ naming __dict__'] = [slots_names(cls, '__dict__') for cls, _ in STREAMS]
r['__slots__ naming __weakref__'] = [slots_names(cls, '__weakref__') for cls, _ in STREAMS]


def slotted_weakref(cls, value):
    class S(cls):
        __slots__ = ()
    s = S(value)
    return weakref.ref(s)() is s


r['a slotted subclass is weakly referenceable'] = each(slotted_weakref)
r['the class namespace does not list __dict__'] = [
    '__dict__' in cls.__dict__ for cls, _ in STREAMS]


EXPECTED = {
    '__slots__ naming __dict__': [('TypeError', '__dict__ slot disallowed: we already got one'), ('TypeError', '__dict__ slot disallowed: we already got one')],
    '__slots__ naming __weakref__': [('TypeError', '__weakref__ slot disallowed: we already got one'), ('TypeError', '__weakref__ slot disallowed: we already got one')],
    'a closed stream keeps its dict': [{'w': 4}, {'w': 4}],
    'a delete through the dict removes the attribute': [(False, {}), (False, {})],
    'a slotted subclass is weakly referenceable': [True, True],
    'a store through the dict is an attribute': [2, 2],
    'an assigned attribute is in the dict': [{'x': 1}, {'x': 1}],
    'fresh stream has an empty dict': [{}, {}],
    'hasattr __dict__': [True, True],
    'plain subclass': [(False, False, {'x': 1}, {'x': 1}, 'text'), (False, False, {'x': 1}, {'x': 1}, b'bytes')],
    'subclass with empty __slots__': [(False, {'x': 1}, {'x': 1}, 'text'), (False, {'x': 1}, {'x': 1}, b'bytes')],
    'subclass with named __slots__': [(1, {'x': 2}, 'text'), (1, {'x': 2}, b'bytes')],
    'the class namespace does not list __dict__': [False, False],
    'the stream is untouched by the dict': [('text', 4, {'z': 3}), (b'bytes', 5, {'z': 3})],
    'update through the dict': [(1, 2, ['a', 'b']), (1, 2, ['a', 'b'])],
    'vars agrees with the dict': [({'x': 1}, True), ({'x': 1}, True)],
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

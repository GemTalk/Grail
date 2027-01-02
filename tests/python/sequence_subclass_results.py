"""What +, *, a slice, copy() and the set operators answer for a subclass of a built-in
type: the built-in type, without the attributes of the object.  An assignment += or *=
keeps the object.
"""
from collections import deque


def outcome(f):
    try:
        result = f()
    except (TypeError, AttributeError) as e:
        return type(e).__name__
    return type(result).__name__, list(result)


def sequences():
    out = {}
    for base, value in (list, [1, 2]), (tuple, (1, 2)), (str, 'ab'), (bytes, b'ab'), (bytearray, b'ab'):
        class C(base):
            pass
        o, plain = C(value), base(value)
        o.x = 5

        def added():
            o = C(value)
            o += plain
            return o

        def repeated():
            o = C(value)
            o *= 2
            return o
        out[base.__name__] = [outcome(f) for f in (
            lambda: o + plain, lambda: plain + o, lambda: o + o, lambda: o * 2, lambda: 2 * o, lambda: o * 1,
            lambda: o * 0, lambda: o[:], lambda: o[::-1], lambda: o.copy(), added, repeated)] + [
            hasattr(o + plain, 'x'), hasattr(o * 2, 'x'), hasattr(o[:], 'x')]
    return out


def deques():
    """deque's own rule is the other one: the type of the object."""
    class D(deque):
        pass
    d = D([1, 2])
    return [type(x) is D for x in (d + deque([3]), d * 2, d.copy())]


def proper_subsets():
    """< and > do not ask a subclass's __eq__."""
    class S(set):
        def __eq__(self, other):
            return 'eq', 'asked'
        __hash__ = None
    s = S([1, 2])
    return [s < {1, 2, 3}, s < {1, 2}, s < {1, 5, 6}, s > {1}, s > {1, 2}, s > {3}, {1, 2, 3} > s, {1, 2} > s,
            s <= {1, 2}, s >= {1, 2}]


RESULTS = {
    'sequences': {'bytearray': [('bytearray', [97, 98, 97, 98]), ('bytearray', [97, 98, 97, 98]),
                               ('bytearray', [97, 98, 97, 98]), ('bytearray', [97, 98, 97, 98]),
                               ('bytearray', [97, 98, 97, 98]), ('bytearray', [97, 98]),
                               ('bytearray', []), ('bytearray', [97, 98]), ('bytearray', [98, 97]),
                               ('bytearray', [97, 98]), ('C', [97, 98, 97, 98]),
                               ('C', [97, 98, 97, 98]), False, False, False],
                 'bytes': [('bytes', [97, 98, 97, 98]), ('bytes', [97, 98, 97, 98]),
                           ('bytes', [97, 98, 97, 98]), ('bytes', [97, 98, 97, 98]),
                           ('bytes', [97, 98, 97, 98]), ('bytes', [97, 98]), ('bytes', []),
                           ('bytes', [97, 98]), ('bytes', [98, 97]), 'AttributeError',
                           ('bytes', [97, 98, 97, 98]), ('bytes', [97, 98, 97, 98]), False, False,
                           False],
                 'list': [('list', [1, 2, 1, 2]), ('list', [1, 2, 1, 2]), ('list', [1, 2, 1, 2]),
                          ('list', [1, 2, 1, 2]), ('list', [1, 2, 1, 2]), ('list', [1, 2]),
                          ('list', []), ('list', [1, 2]), ('list', [2, 1]), ('list', [1, 2]),
                          ('C', [1, 2, 1, 2]), ('C', [1, 2, 1, 2]), False, False, False],
                 'str': [('str', ['a', 'b', 'a', 'b']), ('str', ['a', 'b', 'a', 'b']),
                         ('str', ['a', 'b', 'a', 'b']), ('str', ['a', 'b', 'a', 'b']),
                         ('str', ['a', 'b', 'a', 'b']), ('str', ['a', 'b']), ('str', []),
                         ('str', ['a', 'b']), ('str', ['b', 'a']), 'AttributeError',
                         ('str', ['a', 'b', 'a', 'b']), ('str', ['a', 'b', 'a', 'b']), False, False,
                         False],
                 'tuple': [('tuple', [1, 2, 1, 2]), ('tuple', [1, 2, 1, 2]), ('tuple', [1, 2, 1, 2]),
                           ('tuple', [1, 2, 1, 2]), ('tuple', [1, 2, 1, 2]), ('tuple', [1, 2]),
                           ('tuple', []), ('tuple', [1, 2]), ('tuple', [2, 1]), 'AttributeError',
                           ('tuple', [1, 2, 1, 2]), ('tuple', [1, 2, 1, 2]), False, False, False]},
    'deques': [True, True, True],
    'proper_subsets': [True, False, False, True, False, False, True, False, True, True],
}


def actual():
    return {f.__name__: f() for f in (sequences, deques, proper_subsets)}


def mismatches():
    return ['%s: %r is not %r' % (name, got, RESULTS[name])
            for name, got in actual().items() if got != RESULTS[name]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))

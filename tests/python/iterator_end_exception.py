"""The StopIteration a spent built-in iterator raises is like any other
exception: it has no arguments, a traceback, and as its __context__ the
exception that was being handled.

Grail's built-in iterators raised it without a __context__, and zip() with no
iterables gave it an argument.

Each check is compared with CPython 3.14's answer.
"""

import os
import traceback

r = {}

ITERATORS = {
    'list': lambda: iter([1]),
    'tuple': lambda: iter((1,)),
    'str': lambda: iter('a'),
    'bytes': lambda: iter(b'a'),
    'bytearray': lambda: iter(bytearray(b'a')),
    'dict keys': lambda: iter({1: 1}),
    'dict values': lambda: iter({1: 1}.values()),
    'dict items': lambda: iter({1: 1}.items()),
    'dict reversed': lambda: reversed({1: 1}),
    'set': lambda: iter({1}),
    'range': lambda: iter(range(1)),
    'list reversed': lambda: reversed([1]),
    'reversed': lambda: reversed('a'),
    'enumerate': lambda: enumerate([1]),
    'zip': lambda: zip([1]),
    'zip of nothing': lambda: zip(),
    'zip strict': lambda: zip([1], [2], strict=True),
    'map': lambda: map(abs, [1]),
    'filter': lambda: filter(None, [1]),
    'callable': lambda: iter([2, 1].pop, 2),
    'generator': lambda: (i for i in [1]),
    'scandir': lambda: os.scandir(os.path.dirname(os.path.abspath(__file__))),
}


def names(e):
    return [f.name for f in traceback.extract_tb(e.__traceback__)]


def ended(make):
    """next() on a spent iterator, alone and in an except clause."""
    it = make()
    for _ in it:
        pass
    out = []
    try:
        next(it)
    except StopIteration as e:
        out += [e.args, type(e.__context__).__name__, names(e)[:1]]
    try:
        raise KeyError('k')
    except KeyError as k:
        try:
            next(it)
        except StopIteration as e:
            out += [e.args, e.__context__ is k, e.__suppress_context__, names(e)[:1]]
    return out


for name, make in ITERATORS.items():
    r[name] = ended(make)


def raiser():
    raise KeyError('k')


def reraised(use):
    """What an iterator that ends in an except clause leaves of the exception
    being handled."""
    def f():
        try:
            raiser()
        except KeyError:
            use()
            raise
    try:
        f()
    except KeyError as e:
        return names(e), type(e.__context__).__name__


def next_ends():
    try:
        next(iter([]))
    except StopIteration:
        pass


r['raise after next'] = reraised(next_ends)
r['raise after next with a default'] = reraised(lambda: next(iter([]), None))
r['raise after a loop'] = reraised(lambda: [i for i in [1, 2]])
r['raise after zip'] = reraised(lambda: list(zip([1], [2], strict=True)))


def nested():
    """The end of one iterator while another's is being handled."""
    try:
        next(iter([]))
    except StopIteration as first:
        try:
            next(iter({}))
        except StopIteration as second:
            return second.__context__ is first, first.__context__


r['nested'] = nested()

ENDED = [(), 'NoneType', ['ended'], (), True, False, ['ended']]
EXPECTED = {name: ENDED for name in ITERATORS}
EXPECTED.update({
    'raise after next': (['reraised', 'f', 'raiser'], 'NoneType'),
    'raise after next with a default': (['reraised', 'f', 'raiser'], 'NoneType'),
    'raise after a loop': (['reraised', 'f', 'raiser'], 'NoneType'),
    'raise after zip': (['reraised', 'f', 'raiser'], 'NoneType'),
    'nested': (True, None),
})

RESULTS = {k: r.get(k, '<missing>') == EXPECTED[k] for k in EXPECTED}


def mismatches():
    return ['%s got: %r want: %r' % (k, r.get(k, '<missing>'), EXPECTED[k])
            for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k]]


if __name__ == '__main__':
    for k in EXPECTED:
        if RESULTS[k]:
            print('OK  ', k)
        else:
            print('FAIL', k, 'got', repr(r.get(k, '<missing>')), 'want', repr(EXPECTED[k]))

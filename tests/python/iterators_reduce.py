"""The reduction of each built-in iterator, and what copy, pickle and
__setstate__ do with it (#3702).

copy.copy(iter((1, 2, 3))) answered an iterator over nothing: the type had no
__reduce__, so copy built an empty object of the same class.

Run it:  python tests/python/iterators_reduce.py
"""

import copy
import operator
import pickle


class Seq:
    """Iterable through __getitem__ alone."""

    def __getitem__(self, i):
        if i > 2:
            raise IndexError(i)
        return i * 10

    def __repr__(self):
        return 'Seq()'

    def __eq__(self, other):
        return type(other) is Seq


class Index:
    def __index__(self):
        return 1


class SubInt(int):
    pass


def one():
    return 1


MAKERS = {
    'list': lambda: iter([1, 2, 3]),
    'tuple': lambda: iter((1, 2, 3)),
    'str': lambda: iter('abc'),
    'wide_str': lambda: iter('a\u20ac\U0001f600'),
    'bytes': lambda: iter(b'abc'),
    'bytearray': lambda: iter(bytearray(b'abc')),
    'dict': lambda: iter({1: 2, 3: 4}),
    'dict_values': lambda: iter({1: 2, 3: 4}.values()),
    'dict_items': lambda: iter({1: 2, 3: 4}.items()),
    'dict_reversed': lambda: reversed({1: 2, 3: 4}),
    'set': lambda: iter({5}),
    'frozenset': lambda: iter(frozenset({5})),
    'range': lambda: iter(range(6)),
    'range_step': lambda: iter(range(1, 9, 3)),
    'range_empty': lambda: iter(range(0)),
    'range_reversed': lambda: reversed(range(4)),
    'range_big': lambda: iter(range(2**70, 2**70 + 3)),
    'list_reversed': lambda: reversed([1, 2, 3]),
    'tuple_reversed': lambda: reversed((1, 2, 3)),
    'getitem': lambda: iter(Seq()),
    'sentinel_first': lambda: iter(one, 1),
    'sentinel_never': lambda: iter(one, 2),
    'enumerate': lambda: enumerate([7, 8], 5),
    'map': lambda: map(abs, [-1, -2]),
    'zip': lambda: zip([1, 2], 'ab'),
    'filter': lambda: filter(None, [0, 1, 2]),
}


def show(x):
    """A reduction as text: an iterator by its type's name, a callable by its
    own, since neither compares equal to another of its kind."""
    if isinstance(x, tuple):
        return '(' + ', '.join(show(y) for y in x) + ',)'
    if hasattr(type(x), '__next__'):
        return '<iterator>'
    if callable(x):
        return x.__name__
    return repr(x)


def left(it):
    return [next(it, 'end') for _ in range(4)]


def advanced(name, steps):
    it = MAKERS[name]()
    for _ in range(steps):
        next(it, None)
    return it


def attempt(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


r = {}

for _name in MAKERS:
    _row = []
    for _steps in (0, 1, 9):
        _row.append(show(advanced(_name, _steps).__reduce__()))
    r['reduce ' + _name] = _row
    r['copy ' + _name] = [
        [left(f(advanced(_name, _steps))) for _steps in (0, 1, 9)]
        for f in (copy.copy, copy.deepcopy)]
    r['pickle ' + _name] = [
        [left(pickle.loads(pickle.dumps(advanced(_name, _steps), _proto)))
         for _steps in (0, 1, 9)]
        for _proto in (0, 2, pickle.HIGHEST_PROTOCOL)]


# __reduce__ leaves the iterator where it was.
def _still():
    out = []
    for name in ('dict', 'dict_items', 'set', 'range', 'str', 'getitem'):
        it = MAKERS[name]()
        it.__reduce__()
        it.__reduce_ex__(2)
        out.append(left(it))
    return out


r['reduce moves nothing'] = _still()


# A copy shares the list; a deepcopy has a list of its own.
def _shared():
    a = [1, 2]
    it = iter(a)
    next(it)
    shallow, deep = copy.copy(it), copy.deepcopy(it)
    a.append(3)
    return [list(it), list(shallow), list(deep)]


r['copy shares the list'] = _shared()


# A dict or a set that changed size cannot say what is still to come.
def _changed():
    d = {1: 1, 2: 2}
    s = {1, 2}
    its = [iter(d), iter(d.values()), iter(d.items()), iter(s)]
    d[3] = 3
    s.add(3)
    return [attempt(it.__reduce__) for it in its]


r['changed size'] = _changed()

_STATES = {'0': 0, '1': 1, '3': 3, '9': 9, '-1': -1, '-9': -9, 'True': True,
           'SubInt': SubInt(2), 'Index': Index(), '1.5': 1.5, 'str': 'x',
           'None': None, '2**100': 2**100, '-2**100': -2**100}


def _set(name, state):
    it = advanced(name, 1)
    answer = it.__setstate__(state)
    return [answer, left(it)]


for _name in ('list', 'tuple', 'str', 'wide_str', 'bytes', 'bytearray',
              'getitem', 'list_reversed'):
    r['setstate ' + _name] = {
        k: attempt(lambda: _set(_name, v)) for k, v in _STATES.items()}


def _set_spent(name):
    it = advanced(name, 9)
    it.__setstate__(0)
    return left(it)


r['setstate when spent'] = [
    _set_spent(n) for n in ('list', 'tuple', 'str', 'bytes', 'getitem', 'range')]
r['has setstate'] = [n for n in MAKERS if hasattr(MAKERS[n](), '__setstate__')]

# A list that shrank: the index is held within what is left of it.
def _shrunk():
    a = [1, 2, 3, 4]
    it = iter(a)
    del a[1:]
    it.__setstate__(3)
    a.extend([5, 6])
    return list(it)


r['setstate after a shrink'] = _shrunk()

# The name iter is looked up when it is asked for, as eval's builtins say.
r['no builtins'] = [
    attempt(lambda: eval('x.__reduce__()', {'__builtins__': {}, 'x': MAKERS[n]()}))
    for n in ('tuple', 'str', 'dict', 'set', 'range', 'getitem', 'sentinel_never')]

r['length_hint'] = [
    operator.length_hint(x, 99)
    for x in (enumerate([1, 2]), map(abs, [1]), zip([1]), iter((1, 2)))]

EXPECTED = {
    'reduce list':
        ['(iter, ([1, 2, 3],), 0,)', '(iter, ([1, 2, 3],), 1,)', '(iter, ([],),)'],
    'copy list':
        [[[1, 2, 3, 'end'], [2, 3, 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 2, 3, 'end'], [2, 3, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle list':
        [[[1, 2, 3, 'end'], [2, 3, 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 2, 3, 'end'], [2, 3, 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 2, 3, 'end'], [2, 3, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce tuple':
        ['(iter, ((1, 2, 3,),), 0,)', '(iter, ((1, 2, 3,),), 1,)', '(iter, ((,),),)'],
    'copy tuple':
        [[[1, 2, 3, 'end'], [2, 3, 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 2, 3, 'end'], [2, 3, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle tuple':
        [[[1, 2, 3, 'end'], [2, 3, 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 2, 3, 'end'], [2, 3, 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 2, 3, 'end'], [2, 3, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce str':
        ["(iter, ('abc',), 0,)", "(iter, ('abc',), 1,)", "(iter, ('',),)"],
    'copy str':
        [[['a', 'b', 'c', 'end'], ['b', 'c', 'end', 'end'], ['end', 'end', 'end', 'end']], [['a', 'b', 'c', 'end'], ['b', 'c', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle str':
        [[['a', 'b', 'c', 'end'], ['b', 'c', 'end', 'end'], ['end', 'end', 'end', 'end']], [['a', 'b', 'c', 'end'], ['b', 'c', 'end', 'end'], ['end', 'end', 'end', 'end']], [['a', 'b', 'c', 'end'], ['b', 'c', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce wide_str':
        ["(iter, ('a€😀',), 0,)", "(iter, ('a€😀',), 1,)", "(iter, ('',),)"],
    'copy wide_str':
        [[['a', '€', '😀', 'end'], ['€', '😀', 'end', 'end'], ['end', 'end', 'end', 'end']], [['a', '€', '😀', 'end'], ['€', '😀', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle wide_str':
        [[['a', '€', '😀', 'end'], ['€', '😀', 'end', 'end'], ['end', 'end', 'end', 'end']], [['a', '€', '😀', 'end'], ['€', '😀', 'end', 'end'], ['end', 'end', 'end', 'end']], [['a', '€', '😀', 'end'], ['€', '😀', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce bytes':
        ["(iter, (b'abc',), 0,)", "(iter, (b'abc',), 1,)", '(iter, ((,),),)'],
    'copy bytes':
        [[[97, 98, 99, 'end'], [98, 99, 'end', 'end'], ['end', 'end', 'end', 'end']], [[97, 98, 99, 'end'], [98, 99, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle bytes':
        [[[97, 98, 99, 'end'], [98, 99, 'end', 'end'], ['end', 'end', 'end', 'end']], [[97, 98, 99, 'end'], [98, 99, 'end', 'end'], ['end', 'end', 'end', 'end']], [[97, 98, 99, 'end'], [98, 99, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce bytearray':
        ["(iter, (bytearray(b'abc'),), 0,)", "(iter, (bytearray(b'abc'),), 1,)", '(iter, ((,),),)'],
    'copy bytearray':
        [[[97, 98, 99, 'end'], [98, 99, 'end', 'end'], ['end', 'end', 'end', 'end']], [[97, 98, 99, 'end'], [98, 99, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle bytearray':
        [[[97, 98, 99, 'end'], [98, 99, 'end', 'end'], ['end', 'end', 'end', 'end']], [[97, 98, 99, 'end'], [98, 99, 'end', 'end'], ['end', 'end', 'end', 'end']], [[97, 98, 99, 'end'], [98, 99, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce dict':
        ['(iter, ([1, 3],),)', '(iter, ([3],),)', '(iter, ([],),)'],
    'copy dict':
        [[[1, 3, 'end', 'end'], [3, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 3, 'end', 'end'], [3, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle dict':
        [[[1, 3, 'end', 'end'], [3, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 3, 'end', 'end'], [3, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 3, 'end', 'end'], [3, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce dict_values':
        ['(iter, ([2, 4],),)', '(iter, ([4],),)', '(iter, ([],),)'],
    'copy dict_values':
        [[[2, 4, 'end', 'end'], [4, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[2, 4, 'end', 'end'], [4, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle dict_values':
        [[[2, 4, 'end', 'end'], [4, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[2, 4, 'end', 'end'], [4, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[2, 4, 'end', 'end'], [4, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce dict_items':
        ['(iter, ([(1, 2), (3, 4)],),)', '(iter, ([(3, 4)],),)', '(iter, ([],),)'],
    'copy dict_items':
        [[[(1, 2), (3, 4), 'end', 'end'], [(3, 4), 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[(1, 2), (3, 4), 'end', 'end'], [(3, 4), 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle dict_items':
        [[[(1, 2), (3, 4), 'end', 'end'], [(3, 4), 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[(1, 2), (3, 4), 'end', 'end'], [(3, 4), 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[(1, 2), (3, 4), 'end', 'end'], [(3, 4), 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce dict_reversed':
        ['(iter, ([3, 1],),)', '(iter, ([1],),)', '(iter, ([],),)'],
    'copy dict_reversed':
        [[[3, 1, 'end', 'end'], [1, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[3, 1, 'end', 'end'], [1, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle dict_reversed':
        [[[3, 1, 'end', 'end'], [1, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[3, 1, 'end', 'end'], [1, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[3, 1, 'end', 'end'], [1, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce set':
        ['(iter, ([5],),)', '(iter, ([],),)', '(iter, ([],),)'],
    'copy set':
        [[[5, 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[5, 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle set':
        [[[5, 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[5, 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[5, 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce frozenset':
        ['(iter, ([5],),)', '(iter, ([],),)', '(iter, ([],),)'],
    'copy frozenset':
        [[[5, 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[5, 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle frozenset':
        [[[5, 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[5, 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[5, 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce range':
        ['(iter, (range(0, 6),), None,)', '(iter, (range(1, 6),), None,)', '(iter, (range(6, 6),), None,)'],
    'copy range':
        [[[0, 1, 2, 3], [1, 2, 3, 4], ['end', 'end', 'end', 'end']], [[0, 1, 2, 3], [1, 2, 3, 4], ['end', 'end', 'end', 'end']]],
    'pickle range':
        [[[0, 1, 2, 3], [1, 2, 3, 4], ['end', 'end', 'end', 'end']], [[0, 1, 2, 3], [1, 2, 3, 4], ['end', 'end', 'end', 'end']], [[0, 1, 2, 3], [1, 2, 3, 4], ['end', 'end', 'end', 'end']]],
    'reduce range_step':
        ['(iter, (range(1, 10, 3),), None,)', '(iter, (range(4, 10, 3),), None,)', '(iter, (range(10, 10, 3),), None,)'],
    'copy range_step':
        [[[1, 4, 7, 'end'], [4, 7, 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 4, 7, 'end'], [4, 7, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle range_step':
        [[[1, 4, 7, 'end'], [4, 7, 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 4, 7, 'end'], [4, 7, 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 4, 7, 'end'], [4, 7, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce range_empty':
        ['(iter, (range(0, 0),), None,)', '(iter, (range(0, 0),), None,)', '(iter, (range(0, 0),), None,)'],
    'copy range_empty':
        [[['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle range_empty':
        [[['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce range_reversed':
        ['(iter, (range(3, -1, -1),), None,)', '(iter, (range(2, -1, -1),), None,)', '(iter, (range(-1, -1, -1),), None,)'],
    'copy range_reversed':
        [[[3, 2, 1, 0], [2, 1, 0, 'end'], ['end', 'end', 'end', 'end']], [[3, 2, 1, 0], [2, 1, 0, 'end'], ['end', 'end', 'end', 'end']]],
    'pickle range_reversed':
        [[[3, 2, 1, 0], [2, 1, 0, 'end'], ['end', 'end', 'end', 'end']], [[3, 2, 1, 0], [2, 1, 0, 'end'], ['end', 'end', 'end', 'end']], [[3, 2, 1, 0], [2, 1, 0, 'end'], ['end', 'end', 'end', 'end']]],
    'reduce range_big':
        ['(iter, (range(1180591620717411303424, 1180591620717411303427),), None,)', '(iter, (range(1180591620717411303425, 1180591620717411303427),), None,)', '(iter, (range(1180591620717411303427, 1180591620717411303427),), None,)'],
    'copy range_big':
        [[[1180591620717411303424, 1180591620717411303425, 1180591620717411303426, 'end'], [1180591620717411303425, 1180591620717411303426, 'end', 'end'], ['end', 'end', 'end', 'end']], [[1180591620717411303424, 1180591620717411303425, 1180591620717411303426, 'end'], [1180591620717411303425, 1180591620717411303426, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle range_big':
        [[[1180591620717411303424, 1180591620717411303425, 1180591620717411303426, 'end'], [1180591620717411303425, 1180591620717411303426, 'end', 'end'], ['end', 'end', 'end', 'end']], [[1180591620717411303424, 1180591620717411303425, 1180591620717411303426, 'end'], [1180591620717411303425, 1180591620717411303426, 'end', 'end'], ['end', 'end', 'end', 'end']], [[1180591620717411303424, 1180591620717411303425, 1180591620717411303426, 'end'], [1180591620717411303425, 1180591620717411303426, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce list_reversed':
        ['(reversed, ([1, 2, 3],), 2,)', '(reversed, ([1, 2, 3],), 1,)', '(reversed, ([],),)'],
    'copy list_reversed':
        [[[3, 2, 1, 'end'], [2, 1, 'end', 'end'], ['end', 'end', 'end', 'end']], [[3, 2, 1, 'end'], [2, 1, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle list_reversed':
        [[[3, 2, 1, 'end'], [2, 1, 'end', 'end'], ['end', 'end', 'end', 'end']], [[3, 2, 1, 'end'], [2, 1, 'end', 'end'], ['end', 'end', 'end', 'end']], [[3, 2, 1, 'end'], [2, 1, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce tuple_reversed':
        ['(reversed, ((1, 2, 3,),), 2,)', '(reversed, ((1, 2, 3,),), 1,)', '(reversed, ((,),),)'],
    'copy tuple_reversed':
        [[[3, 2, 1, 'end'], [2, 1, 'end', 'end'], ['end', 'end', 'end', 'end']], [[3, 2, 1, 'end'], [2, 1, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle tuple_reversed':
        [[[3, 2, 1, 'end'], [2, 1, 'end', 'end'], ['end', 'end', 'end', 'end']], [[3, 2, 1, 'end'], [2, 1, 'end', 'end'], ['end', 'end', 'end', 'end']], [[3, 2, 1, 'end'], [2, 1, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce getitem':
        ['(iter, (Seq(),), 0,)', '(iter, (Seq(),), 1,)', '(iter, ((,),),)'],
    'copy getitem':
        [[[0, 10, 20, 'end'], [10, 20, 'end', 'end'], ['end', 'end', 'end', 'end']], [[0, 10, 20, 'end'], [10, 20, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle getitem':
        [[[0, 10, 20, 'end'], [10, 20, 'end', 'end'], ['end', 'end', 'end', 'end']], [[0, 10, 20, 'end'], [10, 20, 'end', 'end'], ['end', 'end', 'end', 'end']], [[0, 10, 20, 'end'], [10, 20, 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce sentinel_first':
        ['(iter, (one, 1,),)', '(iter, ((,),),)', '(iter, ((,),),)'],
    'copy sentinel_first':
        [[['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle sentinel_first':
        [[['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce sentinel_never':
        ['(iter, (one, 2,),)', '(iter, (one, 2,),)', '(iter, (one, 2,),)'],
    'copy sentinel_never':
        [[[1, 1, 1, 1], [1, 1, 1, 1], [1, 1, 1, 1]], [[1, 1, 1, 1], [1, 1, 1, 1], [1, 1, 1, 1]]],
    'pickle sentinel_never':
        [[[1, 1, 1, 1], [1, 1, 1, 1], [1, 1, 1, 1]], [[1, 1, 1, 1], [1, 1, 1, 1], [1, 1, 1, 1]], [[1, 1, 1, 1], [1, 1, 1, 1], [1, 1, 1, 1]]],
    'reduce enumerate':
        ['(enumerate, (<iterator>, 5,),)', '(enumerate, (<iterator>, 6,),)', '(enumerate, (<iterator>, 7,),)'],
    'copy enumerate':
        [[[(5, 7), (6, 8), 'end', 'end'], [(6, 8), 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[(5, 7), (6, 8), 'end', 'end'], [(6, 8), 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle enumerate':
        [[[(5, 7), (6, 8), 'end', 'end'], [(6, 8), 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[(5, 7), (6, 8), 'end', 'end'], [(6, 8), 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[(5, 7), (6, 8), 'end', 'end'], [(6, 8), 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce map':
        ['(map, (abs, <iterator>,),)', '(map, (abs, <iterator>,),)', '(map, (abs, <iterator>,),)'],
    'copy map':
        [[[1, 2, 'end', 'end'], [2, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 2, 'end', 'end'], [2, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle map':
        [[[1, 2, 'end', 'end'], [2, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 2, 'end', 'end'], [2, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 2, 'end', 'end'], [2, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce zip':
        ['(zip, (<iterator>, <iterator>,),)', '(zip, (<iterator>, <iterator>,),)', '(zip, (<iterator>, <iterator>,),)'],
    'copy zip':
        [[[(1, 'a'), (2, 'b'), 'end', 'end'], [(2, 'b'), 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[(1, 'a'), (2, 'b'), 'end', 'end'], [(2, 'b'), 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle zip':
        [[[(1, 'a'), (2, 'b'), 'end', 'end'], [(2, 'b'), 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[(1, 'a'), (2, 'b'), 'end', 'end'], [(2, 'b'), 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[(1, 'a'), (2, 'b'), 'end', 'end'], [(2, 'b'), 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce filter':
        ['(filter, (None, <iterator>,),)', '(filter, (None, <iterator>,),)', '(filter, (None, <iterator>,),)'],
    'copy filter':
        [[[1, 2, 'end', 'end'], [2, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 2, 'end', 'end'], [2, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'pickle filter':
        [[[1, 2, 'end', 'end'], [2, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 2, 'end', 'end'], [2, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']], [[1, 2, 'end', 'end'], [2, 'end', 'end', 'end'], ['end', 'end', 'end', 'end']]],
    'reduce moves nothing':
        [[1, 3, 'end', 'end'], [(1, 2), (3, 4), 'end', 'end'], [5, 'end', 'end', 'end'], [0, 1, 2, 3], ['a', 'b', 'c', 'end'], [0, 10, 20, 'end']],
    'copy shares the list':
        [[2, 3], [2, 3], [2]],
    'changed size':
        ['RuntimeError: dictionary changed size during iteration', 'RuntimeError: dictionary changed size during iteration', 'RuntimeError: dictionary changed size during iteration', 'RuntimeError: Set changed size during iteration'],
    'setstate list':
        {'0': [None, [1, 2, 3, 'end']], '1': [None, [2, 3, 'end', 'end']], '3': [None, ['end', 'end', 'end', 'end']], '9': [None, ['end', 'end', 'end', 'end']], '-1': [None, ['end', 'end', 'end', 'end']], '-9': [None, ['end', 'end', 'end', 'end']], 'True': [None, [2, 3, 'end', 'end']], 'SubInt': [None, [3, 'end', 'end', 'end']], 'Index': 'TypeError: an integer is required', '1.5': 'TypeError: an integer is required', 'str': 'TypeError: an integer is required', 'None': 'TypeError: an integer is required', '2**100': 'OverflowError: Python int too large to convert to C ssize_t', '-2**100': 'OverflowError: Python int too large to convert to C ssize_t'},
    'setstate tuple':
        {'0': [None, [1, 2, 3, 'end']], '1': [None, [2, 3, 'end', 'end']], '3': [None, ['end', 'end', 'end', 'end']], '9': [None, ['end', 'end', 'end', 'end']], '-1': [None, [1, 2, 3, 'end']], '-9': [None, [1, 2, 3, 'end']], 'True': [None, [2, 3, 'end', 'end']], 'SubInt': [None, [3, 'end', 'end', 'end']], 'Index': 'TypeError: an integer is required', '1.5': 'TypeError: an integer is required', 'str': 'TypeError: an integer is required', 'None': 'TypeError: an integer is required', '2**100': 'OverflowError: Python int too large to convert to C ssize_t', '-2**100': 'OverflowError: Python int too large to convert to C ssize_t'},
    'setstate str':
        {'0': [None, ['a', 'b', 'c', 'end']], '1': [None, ['b', 'c', 'end', 'end']], '3': [None, ['end', 'end', 'end', 'end']], '9': [None, ['end', 'end', 'end', 'end']], '-1': [None, ['a', 'b', 'c', 'end']], '-9': [None, ['a', 'b', 'c', 'end']], 'True': [None, ['b', 'c', 'end', 'end']], 'SubInt': [None, ['c', 'end', 'end', 'end']], 'Index': 'TypeError: an integer is required', '1.5': 'TypeError: an integer is required', 'str': 'TypeError: an integer is required', 'None': 'TypeError: an integer is required', '2**100': 'OverflowError: Python int too large to convert to C ssize_t', '-2**100': 'OverflowError: Python int too large to convert to C ssize_t'},
    'setstate wide_str':
        {'0': [None, ['a', '€', '😀', 'end']], '1': [None, ['€', '😀', 'end', 'end']], '3': [None, ['end', 'end', 'end', 'end']], '9': [None, ['end', 'end', 'end', 'end']], '-1': [None, ['a', '€', '😀', 'end']], '-9': [None, ['a', '€', '😀', 'end']], 'True': [None, ['€', '😀', 'end', 'end']], 'SubInt': [None, ['😀', 'end', 'end', 'end']], 'Index': 'TypeError: an integer is required', '1.5': 'TypeError: an integer is required', 'str': 'TypeError: an integer is required', 'None': 'TypeError: an integer is required', '2**100': 'OverflowError: Python int too large to convert to C ssize_t', '-2**100': 'OverflowError: Python int too large to convert to C ssize_t'},
    'setstate bytes':
        {'0': [None, [97, 98, 99, 'end']], '1': [None, [98, 99, 'end', 'end']], '3': [None, ['end', 'end', 'end', 'end']], '9': [None, ['end', 'end', 'end', 'end']], '-1': [None, [97, 98, 99, 'end']], '-9': [None, [97, 98, 99, 'end']], 'True': [None, [98, 99, 'end', 'end']], 'SubInt': [None, [99, 'end', 'end', 'end']], 'Index': 'TypeError: an integer is required', '1.5': 'TypeError: an integer is required', 'str': 'TypeError: an integer is required', 'None': 'TypeError: an integer is required', '2**100': 'OverflowError: Python int too large to convert to C ssize_t', '-2**100': 'OverflowError: Python int too large to convert to C ssize_t'},
    'setstate bytearray':
        {'0': [None, [97, 98, 99, 'end']], '1': [None, [98, 99, 'end', 'end']], '3': [None, ['end', 'end', 'end', 'end']], '9': [None, ['end', 'end', 'end', 'end']], '-1': [None, ['end', 'end', 'end', 'end']], '-9': [None, ['end', 'end', 'end', 'end']], 'True': [None, [98, 99, 'end', 'end']], 'SubInt': [None, [99, 'end', 'end', 'end']], 'Index': 'TypeError: an integer is required', '1.5': 'TypeError: an integer is required', 'str': 'TypeError: an integer is required', 'None': 'TypeError: an integer is required', '2**100': 'OverflowError: Python int too large to convert to C ssize_t', '-2**100': 'OverflowError: Python int too large to convert to C ssize_t'},
    'setstate getitem':
        {'0': [None, [0, 10, 20, 'end']], '1': [None, [10, 20, 'end', 'end']], '3': [None, ['end', 'end', 'end', 'end']], '9': [None, ['end', 'end', 'end', 'end']], '-1': [None, [0, 10, 20, 'end']], '-9': [None, [0, 10, 20, 'end']], 'True': [None, [10, 20, 'end', 'end']], 'SubInt': [None, [20, 'end', 'end', 'end']], 'Index': 'TypeError: an integer is required', '1.5': 'TypeError: an integer is required', 'str': 'TypeError: an integer is required', 'None': 'TypeError: an integer is required', '2**100': 'OverflowError: Python int too large to convert to C ssize_t', '-2**100': 'OverflowError: Python int too large to convert to C ssize_t'},
    'setstate list_reversed':
        {'0': [None, [1, 'end', 'end', 'end']], '1': [None, [2, 1, 'end', 'end']], '3': [None, [3, 2, 1, 'end']], '9': [None, [3, 2, 1, 'end']], '-1': [None, ['end', 'end', 'end', 'end']], '-9': [None, ['end', 'end', 'end', 'end']], 'True': [None, [2, 1, 'end', 'end']], 'SubInt': [None, [3, 2, 1, 'end']], 'Index': 'TypeError: an integer is required', '1.5': 'TypeError: an integer is required', 'str': 'TypeError: an integer is required', 'None': 'TypeError: an integer is required', '2**100': 'OverflowError: Python int too large to convert to C ssize_t', '-2**100': 'OverflowError: Python int too large to convert to C ssize_t'},
    'setstate when spent':
        [['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end'], ['end', 'end', 'end', 'end']],
    'has setstate':
        ['list', 'tuple', 'str', 'wide_str', 'bytes', 'bytearray', 'range', 'range_step', 'range_empty', 'range_reversed', 'range_big', 'list_reversed', 'tuple_reversed', 'getitem', 'map', 'zip'],
    'setstate after a shrink':
        [5, 6],
    'no builtins':
        ['AttributeError: iter', 'AttributeError: iter', 'AttributeError: iter', 'AttributeError: iter', 'AttributeError: iter', 'AttributeError: iter', 'AttributeError: iter'],
    'length_hint':
        [99, 99, 99, 2],
}


def mismatches():
    return ['%s: got %r, not %r' % (k, r.get(k), EXPECTED.get(k))
            for k in sorted(set(r) | set(EXPECTED)) if r.get(k) != EXPECTED.get(k)]


RESULTS = r

if __name__ == '__main__':
    for k in EXPECTED:
        print('OK  ' if r.get(k) == EXPECTED[k] else 'FAIL', k, '' if r.get(k) == EXPECTED[k] else r.get(k))
    print(len(EXPECTED), 'checks,', len(mismatches()), 'disagreeing')

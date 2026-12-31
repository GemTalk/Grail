"""An iterator that has raised StopIteration drops its sequence (#3694).

So the sequence can be collected while the iterator lives, and the iterator
stays spent whatever happens to the sequence afterwards.
"""
import array
import copy
import gc
import operator
import pickle
import weakref


class Item:
    pass


class Text(str):
    pass


class Chars(bytearray):
    pass


class Numbers(array.array):
    pass


class Indexed:
    """Iterable only through __getitem__."""

    def __init__(self, *items):
        self.items = items

    def __getitem__(self, i):
        return self.items[i]

    def __len__(self):
        return len(self.items)


def by_for(it):
    for _ in it:
        pass


def by_next(it):
    while True:
        try:
            next(it)
        except StopIteration:
            return


# name, a sequence and what of it to watch (a tuple takes no weak reference),
# and how to iterate over it
def holding(make):
    def pair():
        item = Item()
        return make(item), weakref.ref(item)
    return pair


def itself(make):
    def pair():
        made = make()
        return made, weakref.ref(made)
    return pair


KINDS = [
    ('list', holding(lambda x: [x, 1]), iter),
    ('tuple', holding(lambda x: (x, 1)), iter),
    ('reversed tuple', holding(lambda x: (x, 1)), reversed),
    ('set', holding(lambda x: {x, 1}), iter),
    ('frozenset', holding(lambda x: frozenset((x, 1))), iter),
    ('dict', holding(lambda x: {x: 1, 2: 3}), iter),
    ('dict values', holding(lambda x: {1: x, 2: 3}), lambda d: iter(d.values())),
    ('dict items', holding(lambda x: {1: x, 2: 3}), lambda d: iter(d.items())),
    ('reversed dict', holding(lambda x: {x: 1, 2: 3}), reversed),
    ('__getitem__', holding(lambda x: Indexed(x, 1)), iter),
    ('reversed __getitem__', holding(lambda x: Indexed(x, 1)), reversed),
    ('str', itself(lambda: Text('ab')), iter),
    ('bytearray', itself(lambda: Chars(b'ab')), iter),
    ('array', itself(lambda: Numbers('b', [1, 2])), iter),
    ('enumerate', holding(lambda x: [x, 1]), enumerate),
    ('zip', holding(lambda x: [x, 1]), zip),
    ('map', holding(lambda x: [x, 1]), lambda s: map(id, s)),
    ('filter', holding(lambda x: [x, 1]), lambda s: filter(None, s)),
]


def dropped(pair, iterate, spend):
    sequence, ref = pair()
    it = iterate(sequence)
    next(it)
    del sequence
    gc.collect()
    held = ref() is not None
    spend(it)
    gc.collect()
    return held, ref() is None


def after_change(make, iterate, change):
    """What a spent iterator does once its sequence has grown."""
    sequence = make()
    it = iterate(sequence)
    by_for(it)
    change(sequence)
    return operator.length_hint(it, 99), next(it, 'spent'), list(it)


def saved(iterate, sequence, save):
    """A copy of a spent iterator is spent."""
    it = iterate(sequence)
    by_for(it)
    return list(save(it))


def pickled(it):
    return pickle.loads(pickle.dumps(it))


CHECKS = []
for _name, _pair, _iterate in KINDS:
    for _spend in (by_for, by_next):
        CHECKS.append((
            '%s dropped, %s' % (_name, _spend.__name__),
            lambda p=_pair, i=_iterate, s=_spend: dropped(p, i, s), (True, True)))

GROWN = [
    ('list', lambda: [1], iter, lambda s: s.append(2)),
    ('reversed list', lambda: [1], reversed, lambda s: s.append(2)),
    ('bytearray', lambda: bytearray(b'a'), iter, lambda s: s.append(2)),
    ('set', lambda: {1}, iter, lambda s: s.add(2)),
    ('dict', lambda: {1: 1}, iter, lambda s: s.update({2: 2})),
    ('dict values', lambda: {1: 1}, lambda d: iter(d.values()),
     lambda s: s.update({2: 2})),
    ('dict items', lambda: {1: 1}, lambda d: iter(d.items()),
     lambda s: s.update({2: 2})),
    ('reversed dict', lambda: {1: 1}, reversed, lambda s: s.update({2: 2})),
]
for _name, _make, _iterate, _change in GROWN:
    CHECKS.append((
        '%s stays spent' % _name,
        lambda m=_make, i=_iterate, c=_change: after_change(m, i, c),
        (0, 'spent', [])))

SAVED = [
    ('list', iter, [1, 2]),
    ('reversed list', reversed, [1, 2]),
    ('tuple', iter, (1, 2)),
    ('str', iter, 'ab'),
    ('bytes', iter, b'ab'),
    ('set', iter, {1, 2}),
    ('dict', iter, {1: 2}),
    ('dict values', lambda d: iter(d.values()), {1: 2}),
    ('dict items', lambda d: iter(d.items()), {1: 2}),
]
for _name, _iterate, _sequence in SAVED:
    CHECKS.append((
        '%s pickled when spent' % _name,
        lambda i=_iterate, s=_sequence: saved(i, s, pickled), []))
CHECKS.append(('list copied when spent', lambda: saved(iter, [1, 2], copy.copy), []))


def _run(check):
    try:
        return check()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


RESULTS = {}
for _name, _check, _expected in CHECKS:
    _got = _run(_check)
    RESULTS[_name] = _got == _expected or 'got %r, expected %r' % (_got, _expected)


def mismatches():
    return ['%s: %s' % (n, r) for n, r in RESULTS.items() if r is not True]


if __name__ == '__main__':
    for name, result in RESULTS.items():
        if result is True:
            print('OK  ', name)
        else:
            print('FAIL', name, result)

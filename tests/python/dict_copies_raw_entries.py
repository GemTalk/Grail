"""Copying or merging a dict reads its entries, not a subclass's overrides.

CPython's dict_merge reads the storage of any dict whose __iter__ is dict's
own, so a __getitem__ or keys() a subclass defines is not called.  One that
defines __iter__ is read as any mapping is, by keys() and __getitem__.  And a
list or tuple subclass is unpacked by iterating it, so its __getitem__ is not
called either.
"""
import collections


def outcome(f, *args):
    try:
        return f(*args)
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


class D(dict):
    pass


class GetItem(dict):
    def __getitem__(self, key):
        return 'overridden'


class Keys(dict):
    def keys(self):
        return ['q']

    def __getitem__(self, key):
        return 'overridden'


class Iter(dict):
    def __iter__(self):
        return iter(['a'])

    def keys(self):
        return ['a']

    def __getitem__(self, key):
        return 'overridden'


class IterOnly(dict):
    def __iter__(self):
        return iter(['b'])


class Ordered(collections.OrderedDict):
    def __getitem__(self, key):
        return 'overridden'


class Mapping:
    def keys(self):
        return iter('xy')

    def __getitem__(self, key):
        return key * 2


def updated(m):
    d = {'z': 0}
    d.update(m)
    return d


def merged(m):
    d = {}
    d |= m
    return d


def initialized(m):
    d = {}
    d.__init__(m)
    return d


def keywords(**kw):
    return kw


moved = collections.OrderedDict(a=1, b=2)
moved.move_to_end('a')
SOURCES = {
    'plain': {'a': 1, 'b': 2},
    'subclass': D(a=1, b=2),
    'getitem': GetItem(a=1, b=2),
    'keys': Keys(a=1, b=2),
    'iter': Iter(a=1, b=2),
    'iter_only': IterOnly(a=1, b=2),
    'defaultdict': collections.defaultdict(int, a=1, b=2),
    'Counter': collections.Counter('abb'),
    'moved': moved,
    'Ordered': Ordered(a=1, b=2),
    'mapping': Mapping(),
    'pairs': [('a', 1), ('b', 2)],
}
r = {}
for name, m in SOURCES.items():
    r[name] = [outcome(lambda: list(f(m).items())) for f in (dict, updated, merged, initialized, D)]
    if name != 'pairs':
        r[name] += [outcome(lambda: list({**m}.items())), outcome(lambda: list(keywords(**m).items()))]
    if name not in ('pairs', 'mapping'):
        r[name] += [outcome(lambda: list(m.copy().items())), type(m.copy()).__name__]

d = {'a': [1]}
e = dict(d)
e['b'] = 2
r['copy_is_separate'] = d, e, e is d, e['a'] is d['a'], type(dict(D(a=1))).__name__
e = {1: 1, 2: 2, 3: 3}
del e[1]
e[1] = 'last'
r['order'] = list(dict(e)), list(dict(dict(e))), dict(e) == e
r['init_none'] = outcome(initialized, None), outcome(dict, None), outcome(updated, 5)
r['with_keywords'] = dict({'a': 1}, a=2, b=3), dict({}, x=1), dict({})


class T(tuple):
    def __getitem__(self, i):
        return 'overridden'


class L(list):
    def __getitem__(self, i):
        return 'overridden'


class S(str):
    def __getitem__(self, i):
        return 'overridden'


def assigned(v):
    a, b = v
    return a, b


def starred(v):
    a, *b = v
    return a, b


def looped(v):
    for a, b in [v]:
        return a, b


for cls in (T, L, S):
    v = cls('ab')
    r['unpack_' + cls.__name__] = [f(v) for f in (assigned, starred, looped)] + [
        [(a, b) for a, b in [v]], outcome(lambda: assigned(cls('abc'))), outcome(lambda: assigned(cls('a')))]


EXPECTED = {
    'plain':
        [[('a', 1), ('b', 2)], [('z', 0), ('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], 'dict'],
    'subclass':
        [[('a', 1), ('b', 2)], [('z', 0), ('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], 'dict'],
    'getitem':
        [[('a', 1), ('b', 2)], [('z', 0), ('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], 'dict'],
    'keys':
        [[('a', 1), ('b', 2)], [('z', 0), ('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], 'dict'],
    'iter':
        [[('a', 'overridden')], [('z', 0), ('a', 'overridden')], [('a', 'overridden')], [('a', 'overridden')], [('a', 'overridden')], [('a', 'overridden')], [('a', 'overridden')], [('a', 'overridden')], 'dict'],
    'iter_only':
        [[('a', 1), ('b', 2)], [('z', 0), ('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], 'dict'],
    'defaultdict':
        [[('a', 1), ('b', 2)], [('z', 0), ('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], 'defaultdict'],
    'Counter':
        [[('a', 1), ('b', 2)], [('z', 0), ('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], 'Counter'],
    'moved':
        [[('b', 2), ('a', 1)], [('z', 0), ('b', 2), ('a', 1)], [('b', 2), ('a', 1)], [('b', 2), ('a', 1)], [('b', 2), ('a', 1)], [('b', 2), ('a', 1)], [('b', 2), ('a', 1)], [('b', 2), ('a', 1)], 'OrderedDict'],
    'Ordered':
        [[('a', 'overridden'), ('b', 'overridden')], [('z', 0), ('a', 'overridden'), ('b', 'overridden')], [('a', 'overridden'), ('b', 'overridden')], [('a', 'overridden'), ('b', 'overridden')], [('a', 'overridden'), ('b', 'overridden')], [('a', 'overridden'), ('b', 'overridden')], [('a', 'overridden'), ('b', 'overridden')], [('a', 'overridden'), ('b', 'overridden')], 'Ordered'],
    'mapping':
        [[('x', 'xx'), ('y', 'yy')], [('z', 0), ('x', 'xx'), ('y', 'yy')], [('x', 'xx'), ('y', 'yy')], [('x', 'xx'), ('y', 'yy')], [('x', 'xx'), ('y', 'yy')], [('x', 'xx'), ('y', 'yy')], [('x', 'xx'), ('y', 'yy')]],
    'pairs':
        [[('a', 1), ('b', 2)], [('z', 0), ('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)], [('a', 1), ('b', 2)]],
    'copy_is_separate':
        ({'a': [1]}, {'a': [1], 'b': 2}, False, True, 'dict'),
    'order':
        ([2, 3, 1], [2, 3, 1], True),
    'with_keywords':
        ({'a': 2, 'b': 3}, {'x': 1}, {}),
    'init_none':
        ("TypeError: 'NoneType' object is not iterable", "TypeError: 'NoneType' object is not iterable", "TypeError: 'int' object is not iterable"),
    'unpack_T':
        [('a', 'b'), ('a', ['b']), ('a', 'b'), [('a', 'b')], 'ValueError: too many values to unpack (expected 2)', 'ValueError: not enough values to unpack (expected 2, got 1)'],
    'unpack_L':
        [('a', 'b'), ('a', ['b']), ('a', 'b'), [('a', 'b')], 'ValueError: too many values to unpack (expected 2)', 'ValueError: not enough values to unpack (expected 2, got 1)'],
    'unpack_S':
        [('a', 'b'), ('a', ['b']), ('a', 'b'), [('a', 'b')], 'ValueError: too many values to unpack (expected 2)', 'ValueError: not enough values to unpack (expected 2, got 1)'],
}


def mismatches():
    return ['%s: got %r, not %r' % (k, r.get(k), EXPECTED.get(k))
            for k in sorted(set(r) | set(EXPECTED)) if r.get(k) != EXPECTED.get(k)]


RESULTS = r

if __name__ == '__main__':
    for k in EXPECTED:
        print('OK  ' if r.get(k) == EXPECTED[k] else 'FAIL', k, '' if r.get(k) == EXPECTED[k] else r.get(k))
    print(len(EXPECTED), 'checks,', len(mismatches()), 'disagreeing')

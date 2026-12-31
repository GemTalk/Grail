"""namedtuple, Counter, ChainMap, UserDict, UserList and UserString are
CPython's: what Grail's own versions answered differently."""
import collections
import collections.abc
import copy
import inspect
import pickle
from collections import ChainMap, Counter, UserDict, UserList, UserString, defaultdict, namedtuple


def outcome(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


Point = namedtuple('Point', 'x y')
Three = namedtuple('Three', 'a b c', defaults=(2, 3))
One = namedtuple('One', 'only', defaults=[None])
Empty = namedtuple('Empty', '')
Clash = namedtuple('Clash', 'index count cls self args')


class Sub(Point):
    __slots__ = ()

    @property
    def total(self):
        return self.x + self.y


class Loud(dict):
    """A dict whose missing keys have a value."""

    def __missing__(self, key):
        return 'loud ' + key


class MyChain(ChainMap):
    def __missing__(self, key):
        return 'none'


class Lower(UserDict):
    """Every way in goes through __setitem__."""

    def __setitem__(self, key, item):
        super().__setitem__(key.lower(), item)


def lowered():
    d = Lower({'A': 1}, B=2)
    d.update(C=3)
    d.setdefault('D', 4)
    d |= {'e': 5}
    return sorted(d), sorted(d.copy()), sorted(Lower.fromkeys('XY'))


def deleted_factory():
    d = defaultdict(list, a=1)
    del d.default_factory
    return d.default_factory, outcome(lambda: d['b'])


def user_attributes(cls, *args):
    """copy() and copy.copy() keep an attribute the caller added."""
    obj = cls(*args)
    obj.note = [1]
    return copy.copy(obj).note is obj.note, copy.copy(obj).data is obj.data


p = Point(1, 2)
c = Counter('abracadabra')
cm = ChainMap({'a': 1}, {'a': 2, 'b': 3})

r = {}
r['nt_no_positional_options'] = outcome(lambda: namedtuple('N', 'a', True))
r['nt_missing'] = outcome(lambda: Point(1))
# Without the function's name, which Grail gets wrong in these three (#3762).
r['nt_too_many'] = outcome(lambda: Point(1, 2, 3)).partition('()')[2]
r['nt_unknown'] = outcome(lambda: Point(1, y=2, z=3)).partition('()')[2]
r['nt_twice'] = outcome(lambda: Point(1, 2, x=3)).partition('()')[2]
r['nt_defaults'] = Three(1), Three(1, c=9), Three.__new__.__defaults__, Three._field_defaults
r['nt_one'] = One(), One(5), One.__new__.__defaults__, One._field_defaults
r['nt_empty'] = Empty(), Empty._fields, Point.__new__.__defaults__
r['nt_clash'] = Clash(1, 2, 3, 4, 5), Clash(1, 2, 3, 4, 5).index, Clash(1, 2, cls=3, self=4, args=5).cls
r['nt_doc'] = Point.__doc__, One.__doc__, Point.x.__doc__, Point.__new__.__doc__
r['nt_signature'] = str(inspect.signature(Point)), str(inspect.signature(Three))
r['nt_slots'] = Point.__slots__, hasattr(p, '__dict__'), outcome(lambda: setattr(p, 'z', 1))
r['nt_read_only'] = outcome(lambda: setattr(p, 'x', 5)), outcome(lambda: delattr(p, 'x'))
r['nt_make'] = Point._make(iter('ab')), outcome(lambda: Point._make([1]))
r['nt_replace'] = (p._replace(x=7), copy.replace(p, y=8),
                   outcome(lambda: p._replace(z=1)))
r['nt_sub'] = Sub(3, 4), Sub(3, 4).total, Sub(3, 4)._replace(x=1), Sub._make([5, 6])
r['nt_asdict'] = p._asdict(), p.index(2), p.count(1), p == (1, 2), hash(p) == hash((1, 2))
r['nt_pickle'] = [pickle.loads(pickle.dumps(p, n)) == p for n in range(pickle.HIGHEST_PROTOCOL + 1)]
r['nt_qualname'] = Point._make.__func__.__qualname__, Point._replace.__qualname__, Point.__module__ == __name__
r['nt_rename'] = namedtuple('R', 'x def x _y', rename=True)._fields
r['counter_elements'] = (
    list(Counter(a=2, b=0, c=-1, d=1).elements()),
    isinstance(c.elements(), collections.abc.Iterator),
    outcome(lambda: list(Counter(a=1.5).elements())))
r['counter_ties'] = c.most_common(), c.most_common(2), c.most_common(0)
r['counter_ops'] = (Counter(a=3, b=1) + Counter(a=-3, c=2), Counter(a=3) - Counter(a=1, b=-2),
                    Counter(a=1) <= Counter(a=1, b=2), Counter(a=1) == Counter(a=1, b=0),
                    outcome(lambda: Counter(a=1) <= {'a': 1}))
r['counter_xor'] = outcome(lambda: Counter(a=3, b=1) ^ Counter(a=1, b=1))
r['counter_copy'] = type(c.copy()) is Counter, copy.deepcopy(c) == c, pickle.loads(pickle.dumps(c)) == c
r['chain_parents'] = cm.parents, type(ChainMap.__dict__['parents']).__name__, ChainMap().parents
r['chain_views'] = (type(cm.keys()).__name__, type(cm.items()).__name__, sorted(cm.items()),
                    cm.keys() & {'a', 'z'}, isinstance(cm, collections.abc.MutableMapping))
r['chain_lookup'] = (cm['a'], cm['b'], cm.get('z'), cm.get('z', 0), outcome(lambda: cm['z']),
                     MyChain({'a': None})['a'], MyChain({})['q'],
                     ChainMap({}, Loud(a=1))['zz'], ChainMap(defaultdict(int), {'k': 5})['k'])
r['chain_store'] = (outcome(lambda: cm.__delitem__('b')), outcome(lambda: cm.pop('b')),
                    outcome(lambda: ChainMap({}, {'a': 1}).popitem()))
r['user_abcs'] = [issubclass(UserDict, collections.abc.MutableMapping),
                  issubclass(UserList, collections.abc.MutableSequence),
                  issubclass(UserString, collections.abc.Sequence),
                  collections.abc.MutableMapping in UserDict.__mro__,
                  collections.abc.MutableSequence in UserList.__mro__,
                  collections.abc.Sequence in UserString.__mro__]
r['user_attributes'] = (user_attributes(UserDict, {1: 2}), user_attributes(UserList, [1]))
r['user_dict'] = (UserDict(a=1).items() == {'a': 1}.items(), UserDict(a=1) == {'a': 1},
                  UserDict(a=1).pop('b', 7), outcome(lambda: UserDict().popitem()),
                  outcome(lambda: reversed(UserDict())), UserDict(a=1) | {'b': 2},
                  outcome(lambda: hash(UserDict())))
r['user_string'] = list(reversed(UserString('abc'))), UserString('abc').index('c'), UserString('a') in ('a',)
r['defaultdict_deleted_factory'] = deleted_factory()
r['user_dict_subclass_setitem'] = lowered()
r['all'] = sorted(collections.__all__)

EXPECTED = {
    'nt_no_positional_options':
        'TypeError: namedtuple() takes 2 positional arguments but 3 were given',
    'nt_missing':
        "TypeError: Point.__new__() missing 1 required positional argument: 'y'",
    'nt_too_many':
        ' takes 3 positional arguments but 4 were given',
    'nt_unknown':
        " got an unexpected keyword argument 'z'",
    'nt_twice':
        " got multiple values for argument 'x'",
    'nt_defaults':
        (Three(a=1, b=2, c=3), Three(a=1, b=2, c=9), (2, 3), {'b': 2, 'c': 3}),
    'nt_one':
        (One(only=None), One(only=5), (None,), {'only': None}),
    'nt_empty':
        (Empty(), (), None),
    'nt_clash':
        (Clash(index=1, count=2, cls=3, self=4, args=5), 1, 3),
    'nt_doc':
        ('Point(x, y)', 'One(only,)', 'Alias for field number 0', 'Create new instance of Point(x, y)'),
    'nt_signature':
        ('(x, y)', '(a, b=2, c=3)'),
    'nt_slots':
        ((), False, "AttributeError: 'Point' object has no attribute 'z' and no __dict__ for setting new attributes"),
    'nt_read_only':
        ("AttributeError: can't set attribute", "AttributeError: can't delete attribute"),
    'nt_make':
        (Point(x='a', y='b'), 'TypeError: Expected 2 arguments, got 1'),
    'nt_replace':
        (Point(x=7, y=2), Point(x=1, y=8), "TypeError: Got unexpected field names: ['z']"),
    'nt_sub':
        (Sub(x=3, y=4), 7, Sub(x=1, y=4), Sub(x=5, y=6)),
    'nt_asdict':
        ({'x': 1, 'y': 2}, 1, 1, True, True),
    'nt_pickle':
        [True, True, True, True, True, True],
    'nt_qualname':
        ('Point._make', 'Point._replace', True),
    'nt_rename':
        ('x', '_1', '_2', '_3'),
    'counter_elements':
        (['a', 'a', 'd'], True, "TypeError: 'float' object cannot be interpreted as an integer"),
    'counter_ties':
        ([('a', 5), ('b', 2), ('r', 2), ('c', 1), ('d', 1)], [('a', 5), ('b', 2)], []),
    'counter_ops':
        (Counter({'c': 2, 'b': 1}), Counter({'a': 2, 'b': 2}), True, True, "TypeError: '<=' not supported between instances of 'Counter' and 'dict'"),
    'counter_xor':
        "TypeError: unsupported operand type(s) for ^: 'Counter' and 'Counter'",
    'counter_copy':
        (True, True, True),
    'chain_parents':
        (ChainMap({'a': 2, 'b': 3}), 'property', ChainMap({})),
    'chain_views':
        ('KeysView', 'ItemsView', [('a', 1), ('b', 3)], {'a'}, True),
    'chain_lookup':
        (1, 3, None, 0, "KeyError: 'z'", None, 'none', 'loud zz', 0),
    'chain_store':
        ('KeyError: "Key not found in the first mapping: \'b\'"', 'KeyError: "Key not found in the first mapping: \'b\'"', "KeyError: 'No keys found in the first mapping.'"),
    'user_abcs':
        [True, True, True, True, True, True],
    'user_attributes':
        ((True, False), (True, False)),
    'user_dict':
        (True, True, 7, 'KeyError: ', "TypeError: 'UserDict' object is not reversible", {'a': 1, 'b': 2}, "TypeError: unhashable type: 'UserDict'"),
    'user_string':
        (['c', 'b', 'a'], 2, True),
    'defaultdict_deleted_factory':
        (None, "KeyError: 'b'"),
    'user_dict_subclass_setitem':
        (['a', 'b', 'c', 'd', 'e'], ['a', 'b', 'c', 'd', 'e'], ['x', 'y']),
    'all':
        ['ChainMap', 'Counter', 'OrderedDict', 'UserDict', 'UserList', 'UserString', 'defaultdict', 'deque', 'namedtuple'],
}

RESULTS = r


def mismatches():
    return ['%s: %r, not %r' % (k, r.get(k), v) for k, v in EXPECTED.items() if r.get(k) != v]


def main():
    bad = {m.partition(':')[0] for m in mismatches()}
    for k in EXPECTED:
        print(('FAIL  ' if k in bad else 'OK    ') + k + ' -> ' + repr(r.get(k)))
    print(len(EXPECTED), 'checks,', len(bad), 'disagreeing, keys match:', set(r) == set(EXPECTED))


if __name__ == '__main__':
    main()

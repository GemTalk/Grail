"""OrderedDict is CPython's pure-Python class, and a dict subclass's __new__ runs.

* collections.OrderedDict is CPython 3.14.8's pure-Python class, a dict
  subclass with a doubly linked list.  Grail's own kept its keys in a list:
  keys(), values() and items() answered lists, not live views; __init__ read
  a mapping through items() rather than keys(); and a subclass whose
  __init__ did not call OrderedDict's had no order at all.
* A dict subclass that defines __new__ runs it.  When the class statement
  named ``dict'' itself as its base, Grail allocated the instance without
  calling __new__, so the attributes __new__ set were missing in __init__.
  (The pure-Python OrderedDict builds its list in __new__.)
* dict.update with two positional arguments is a TypeError.  Grail used the
  first and dropped the rest.

These checks hold for CPython's C OrderedDict as well, so they run under any
CPython 3.14 (test_ordered_dict).
"""

import collections.abc
import copy
import pickle
from collections import OrderedDict

RESULTS = {}


def check(name, fn, want):
    got = outcome(fn)
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


# --- a dict subclass's own __new__ --------------------------------------------

class NewThenInit(dict):
    def __new__(cls, *args, **kwds):
        self = dict.__new__(cls)
        self.made_by = 'new'
        return self

    def __init__(self, *args, **kwds):
        self.seen_in_init = getattr(self, 'made_by', 'missing')


class NewOnly(dict):
    def __new__(cls, *args, **kwds):
        self = super().__new__(cls)
        self.made_by = 'new'
        return self


class NewReturnsOther(dict):
    def __new__(cls, *args, **kwds):
        return 42

    def __init__(self, *args, **kwds):
        raise AssertionError('__init__ must not run')


class InheritsNew(NewOnly):
    pass


check('a dict subclass runs its __new__ before its __init__',
      lambda: NewThenInit(a=1).seen_in_init, 'new')
check('with __init__ of its own, the arguments are not stored',
      lambda: dict(NewThenInit(a=1)), {})
check('without __init__, dict.__init__ stores them after __new__',
      lambda: (dict(NewOnly([(1, 2)], b=3)), NewOnly().made_by),
      ({1: 2, 'b': 3}, 'new'))
check('a __new__ answering a non-instance skips __init__',
      lambda: NewReturnsOther(a=1), 42)
check('a subclass of the subclass runs the inherited __new__',
      lambda: (dict(InheritsNew(x=1)), InheritsNew().made_by),
      ({'x': 1}, 'new'))
check('dict.update refuses a second positional argument',
      lambda: {}.update([('a', 1)], None),
      'TypeError: update expected at most 1 argument, got 2')


# --- OrderedDict --------------------------------------------------------------

class NoInit(OrderedDict):
    def __init__(*args, **kwargs):
        pass


def no_init():
    od = NoInit()
    od['b'] = 1
    od['a'] = 2
    od.move_to_end('b')
    return list(od), list(reversed(od))


check('an OrderedDict subclass that skips __init__ still keeps order',
      no_init, (['a', 'b'], ['b', 'a']))


def init_reads_keys():
    calls = []

    class Spam:
        def keys(self):
            calls.append('keys')
            return ()

        def items(self):
            calls.append('items')
            return ()

    OrderedDict(Spam())
    return calls


check('OrderedDict(mapping) reads the mapping through keys()',
      init_reads_keys, ['keys'])


def live_views():
    od = OrderedDict(a=1, b=2)
    keys, values, items = od.keys(), od.values(), od.items()
    od['c'] = 3
    del od['a']
    return (list(keys), list(values), list(items),
            isinstance(keys, collections.abc.KeysView),
            isinstance(items, collections.abc.ItemsView),
            isinstance(values, collections.abc.ValuesView),
            keys == {'b', 'c'})


check('keys(), values() and items() are live views',
      live_views, (['b', 'c'], [2, 3], [('b', 2), ('c', 3)],
                   True, True, True, True))


def reversed_views():
    od = OrderedDict.fromkeys('abc', 0)
    od.move_to_end('a')
    return (list(reversed(od.keys())), list(reversed(od.values())),
            list(reversed(od.items())))


check('the views reverse in the dict\'s order',
      reversed_views, (['a', 'c', 'b'], [0, 0, 0],
                       [('a', 0), ('c', 0), ('b', 0)]))


def move_and_pop():
    od = OrderedDict.fromkeys('abcde')
    od.move_to_end('a')
    od.move_to_end('e', last=False)
    order = ''.join(od)
    first = od.popitem(last=False)
    last = od.popitem()
    popped = od.pop('c')
    default = od.pop('zz', 'dflt')
    od.setdefault('b', 'kept')
    od.setdefault('n', 'new')
    return order, first, last, popped, default, list(od.items())


check('move_to_end, popitem, pop and setdefault keep the order',
      move_and_pop, ('ebcda', ('e', None), ('a', None), None, 'dflt',
                     [('b', None), ('d', None), ('n', 'new')]))
check('move_to_end of a missing key is a KeyError',
      lambda: OrderedDict().move_to_end('x'), "KeyError: 'x'")
check('popitem of an empty OrderedDict is a KeyError',
      lambda: OrderedDict().popitem(), "KeyError: 'dictionary is empty'")
check('pop of a missing key with no default is a KeyError',
      lambda: OrderedDict(a=1).pop('x'), "KeyError: 'x'")


def equality():
    p = OrderedDict(a=1, b=2)
    q = OrderedDict(b=2, a=1)
    return p == q, p != q, p == dict(q), p != dict(q), dict(q) == p


check('OrderedDicts compare in order, and with a dict without it',
      equality, (False, True, True, False, True))


def deletion_during_iteration():
    od = OrderedDict.fromkeys('abc')
    it = iter(od)
    del od[next(it)]
    try:
        next(it)
    except Exception:
        return 'raised'
    return 'continued'


check('deleting the current key stops an iteration',
      deletion_during_iteration, 'raised')


def recursive_repr():
    od = OrderedDict(a=1)
    od['self'] = od
    return repr(od)


check('an OrderedDict that holds itself prints ... for it',
      recursive_repr, "OrderedDict({'a': 1, 'self': ...})")


class Sub(OrderedDict):
    pass


def copies():
    od = Sub([('b', 1), ('a', 2)])
    od.extra = 'attr'
    shallow = copy.copy(od)
    deep = copy.deepcopy(od)
    pickled = pickle.loads(pickle.dumps(od))
    return [(type(c).__name__, list(c.items()), c.extra)
            for c in (shallow, deep, pickled)] + [type(od.copy()).__name__]


check('copy, deepcopy and pickle keep the class, order and attributes',
      copies, [('Sub', [('b', 1), ('a', 2)], 'attr')] * 3 + ['Sub'])


def update_keywords():
    od = OrderedDict()
    od.update(self=1, other=2)
    od.update([('c', 3)], d=4)
    return list(od.items())


check('update takes self= and other= as ordinary keys',
      update_keywords, [('self', 1), ('other', 2), ('c', 3), ('d', 4)])
# CPython names the C type 'collections.OrderedDict' in the message; Grail
# says 'OrderedDict' (#2835), so only the start is compared.
check('OrderedDict instances are unhashable',
      lambda: outcome(lambda: hash(OrderedDict())).startswith(
          'TypeError: unhashable type: '), True)
check('OrderedDict takes at most one positional argument',
      lambda: type(outcome(lambda: OrderedDict([], []))).__name__ == 'str'
      and outcome(lambda: OrderedDict([], [])).startswith('TypeError'), True)


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)

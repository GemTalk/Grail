"""Fixture: OrderedDict, its views and its iterator are CPython's C types.

Grail's OrderedDict was CPython's pure-Python class.  CPython runs that one only
when its C version is missing, and a program can tell the two apart: the names
and the repr of the views, an iterator that notices a key that came, went or
moved and that can be copied and pickled, an empty __dict__, and the order of a
subclass that overrides __iter__ (#4103).

Every expected value is CPython 3.14's.
"""

import collections.abc
import copy
import operator
import pickle
import sys
from collections import OrderedDict

r = {}


def check(name, f):
    try:
        r[name] = repr(f())
    except Exception as e:
        r[name] = '%s: %s' % (type(e).__name__, e)


class Sub(OrderedDict):
    pass


class Overriding(OrderedDict):
    def __iter__(self):
        return iter(['zz'])

    def __getitem__(self, key):
        return 'got'

    def keys(self):
        return ['k']

    def items(self):
        return [('i', 0)]


def views(od):
    return {v: getattr(OrderedDict, v)(od) for v in ('keys', 'values', 'items')}


od = OrderedDict([('a', 1), ('b', 2), ('c', 3)])

for label, d in ('exact', od), ('subclass', Sub(od)), ('overriding', Overriding(od)), ('empty', OrderedDict()):
    check('%s: iter' % label, lambda: (type(OrderedDict.__iter__(d)), list(OrderedDict.__iter__(d))))
    check('%s: reversed' % label, lambda: (type(OrderedDict.__reversed__(d)), list(OrderedDict.__reversed__(d))))
    check('%s: repr' % label, lambda: d)
    check('%s: copy' % label, lambda: d.copy())
    check('%s: vars' % label, lambda: vars(d))
    for v, view in views(d).items():
        check('%s: %s' % (label, v), lambda: (view, len(view), list(view), list(reversed(view))))

for v, view in views(od).items():
    t = type(view)
    check('%s: type' % v, lambda: (t, t.__name__, t.__module__, type(iter(view)), type(reversed(view))))
    check('%s: mapping' % v, lambda: view.mapping)
    check('%s: called' % v, lambda: t(od))
    check('%s: an attribute' % v, lambda: setattr(view, 'x', 1))
    check('%s: hash' % v, lambda: hash(view) and 1)
    check('%s: copied' % v, lambda: copy.copy(view))
    check('%s: pickled' % v, lambda: pickle.dumps(view))
    check('%s: ABCs' % v, lambda: [n for n in ('KeysView', 'ValuesView', 'ItemsView', 'Set', 'Reversible', 'Hashable')
                                   if isinstance(view, getattr(collections.abc, n))])
    check('%s: in' % v, lambda: ('a' in view, 1 in view, ('a', 1) in view, ('a', 2) in view))
    for op in 'and_', 'or_', 'sub', 'xor':
        check('%s: %s' % (v, op), lambda: sorted(getattr(operator, op)(view, [('a', 1), ('a', 2)]), key=str))
    check('%s: equal' % v, lambda: (view == getattr(od, v)(), view == set(view), view != set(view)))
    it = iter(view)
    check('%s: iterator, first' % v, lambda: next(it))
    check('%s: iterator, __reduce__' % v, lambda: it.__reduce__())
    check('%s: iterator, copied' % v, lambda: list(copy.copy(it)))
    check('%s: iterator, pickled' % v, lambda: list(pickle.loads(pickle.dumps(it))))
    check('%s: iterator, rest' % v, lambda: list(it))
    check('%s: iterator, spent' % v, lambda: (next(it, 'end'), it.__reduce__()))
    back = reversed(view)
    check('%s: reversed, __reduce__' % v, lambda: (next(back), back.__reduce__()))

check('iterator: called', lambda: type(iter(od))(od))
check('iterator: its own', lambda: (lambda i: iter(i) is i)(iter(od)))
check('iterator: a generator', lambda: isinstance(iter(od), collections.abc.Generator))
check('iterator: length_hint', lambda: operator.length_hint(iter(od), -1))


def stepping(change, start=iter, size=4):
    """What an iterator gives after change(the dict), to its end and beyond."""
    def f():
        d = OrderedDict((i, i) for i in range(size))
        it = start(d)
        out = [next(it)]
        change(d)
        for _ in range(size + 1):
            try:
                out.append(next(it))
            except (RuntimeError, StopIteration) as e:
                out.append('%s: %s' % (type(e).__name__, e))
        return out
    return f


CHANGES = {
    'nothing': lambda d: None,
    'an assignment to a key': lambda d: d.__setitem__(1, 5),
    'an update of a key': lambda d: d.update({2: 7}),
    'a setdefault of a key': lambda d: d.setdefault(1),
    'a pop of no key': lambda d: d.pop(9, None),
    'a move of the last key to the end': lambda d: d.move_to_end(3),
    'a move of the first key to the front': lambda d: d.move_to_end(0, last=False),
    'a new key': lambda d: d.__setitem__(9, 9),
    'a new key by setdefault': lambda d: d.setdefault(9),
    'a new key by update': lambda d: d.update({9: 9}),
    'a new key by |=': lambda d: d.__ior__({9: 9}),
    'a new key come and gone': lambda d: (d.__setitem__(9, 9), d.popitem()),
    'a deleted key': lambda d: d.__delitem__(3),
    'a key deleted, another added': lambda d: (d.__delitem__(3), d.__setitem__(8, 8)),
    'a popped key': lambda d: d.pop(2),
    'popitem': lambda d: d.popitem(),
    'popitem of the first': lambda d: d.popitem(last=False),
    'clear': lambda d: d.clear(),
    'a move to the end': lambda d: d.move_to_end(0),
    'a move to the front': lambda d: d.move_to_end(2, last=False),
}
for name, change in CHANGES.items():
    check('after %s' % name, stepping(change))
for v in 'keys', 'values', 'items':
    plain = getattr({'a': 1}, v)()
    check('dict.%s: an attribute' % v, lambda: setattr(plain, 'x', 1))
    check('dict.%s: copied' % v, lambda: copy.copy(plain))

for v in 'keys', 'values', 'items':
    check('%s after a move' % v, stepping(CHANGES['a move to the end'], lambda d: iter(getattr(d, v)())))
    check('reversed %s after an assignment' % v, stepping(CHANGES['an assignment to a key'],
                                                          lambda d: reversed(getattr(d, v)())))
check('reversed after a move', stepping(CHANGES['a move to the end'], reversed))
check('a change after the last entry', stepping(CHANGES['a new key'], size=1))


def added_to_an_empty_one():
    d = OrderedDict()
    it = iter(d)
    d['a'] = 1
    return list(it), list(d)


check('a key added to an empty one', added_to_an_empty_one)


def moves(*steps, n=6):
    d = OrderedDict.fromkeys(range(n))
    for step in steps:
        step(d)
    return list(d), list(reversed(d)), len(d)


check('a move to either end', lambda: moves(lambda d: d.move_to_end(2), lambda d: d.move_to_end(4, False)))
check('moves to the front after deletions',
      lambda: moves(lambda d: d.__delitem__(0), lambda d: d.__delitem__(1), lambda d: d.move_to_end(4, False),
                    lambda d: d.move_to_end(5, False), lambda d: d.move_to_end(3, False)))
check('one key, moved both ways', lambda: moves(lambda d: d.move_to_end(0), lambda d: d.move_to_end(0, False), n=1))
check('many moves', lambda: moves(*[lambda d, i=i: d.move_to_end(i % 5) for i in range(200)]))
check('a queue', lambda: moves(*[lambda d, i=i: (d.popitem(last=False), d.__setitem__(i, i)) for i in range(50, 250)]))
check('popitem both ways', lambda: (lambda d: [d.popitem(), d.popitem(False), d.popitem(last=0), d])(od.copy()))
check('a move of no key', lambda: OrderedDict(a=1).move_to_end('b'))
check('a move in an empty one', lambda: OrderedDict().move_to_end('b'))
check('a move of an unhashable', lambda: OrderedDict(a=1).move_to_end([]))
check('popitem of an empty one', lambda: OrderedDict().popitem())
check('popitem of the first of an empty one', lambda: OrderedDict().popitem(last=False))


def equal_key():
    d = OrderedDict([(1, 'x'), ('b', 'y'), ('c', 'z')])
    d.move_to_end(1.0)
    d.move_to_end('c', last=False)
    return d


check('a move by an equal key', equal_key)
check('a keyword key moved', lambda: (lambda d: (d.move_to_end('a'), d)[1])(OrderedDict(a=1, b=2)))

for name, args in {
    'two': (1, 2), 'an int': (5,), 'an empty pair': ([()],), 'a short pair': ([(1,)],), 'a long pair': ([(1, 2, 3)],),
    'a pair that is none': ([5],), 'strings': (['ab', 'cd'],), 'a dict': ({'x': 1},), 'None': (None,),
}.items():
    check('OrderedDict of %s' % name, lambda: OrderedDict(*args))
    check('update with %s' % name, lambda: (lambda d: (d.update(*args), d)[1])(OrderedDict(a=1)))


class OnlyItems:
    def items(self):
        return [('p', 1), ('q', 2)]


class OnlyKeys:
    def keys(self):
        return ['p', 'q']

    def __getitem__(self, key):
        return key * 2


class Logging(OrderedDict):
    log = []

    def __setitem__(self, key, value):
        self.log.append((key, value))
        super().__setitem__(key, value)

    def update(self, *args, **kwds):
        self.log.append('update')
        super().update(*args, **kwds)


check('update with items()', lambda: OrderedDict(OnlyItems()))
check('update with keys()', lambda: OrderedDict(OnlyKeys(), z=3))
check('update with itself', lambda: (lambda d: (d.update(d), d)[1])(OrderedDict(a=1, b=2)))


def logged():
    d = Logging({'a': 1}, b=2)
    d.setdefault('a')
    d.setdefault('c', 3)
    d |= {'d': 4}
    e = d.copy()
    f = d | {'e': 5}
    return d.log, e, f, {'z': 0} | d


check("a subclass's __setitem__ and update", logged)


class Missing(OrderedDict):
    def __missing__(self, key):
        return 'missing'


check('__missing__', lambda: (lambda d: (d['x'], d.pop('x', 1), d.setdefault('x', 2), d))(Missing()))
check('pop of no key with __missing__', lambda: Missing().pop('x'))
check('pop with keywords', lambda: (OrderedDict(a=1).pop(key='a'), OrderedDict(a=1).pop('b', default=5)))

x, y = OrderedDict([(1, 1), (2, 2)]), OrderedDict([(2, 2), (1, 1)])
check('comparisons', lambda: [x == y, x != y, x == dict(y), x != dict(y), dict(x) == y, x == x.copy(), x == 5, x != 5])


class Clearing:
    count = 0

    def __eq__(self, other):
        Clearing.count += 1
        if Clearing.count == 2:
            COMPARED[0].clear()
        return True

    def __hash__(self):
        return 7


COMPARED = [OrderedDict.fromkeys([0, Clearing(), 1]), OrderedDict.fromkeys([0, Clearing(), 1])]
check('a mutating comparison', lambda: COMPARED[0] == COMPARED[1])


def with_attributes():
    d = Sub(od)
    d.x = [1]
    d.self = d
    twin = pickle.loads(pickle.dumps(d))
    return twin.x, twin.self is twin, list(twin), d.__reduce__()[0] is Sub, sorted(vars(copy.copy(d)))


check('a subclass with attributes', with_attributes)
check('__reduce__', lambda: od.__reduce__()[:4] + (list(od.__reduce__()[4]),))
check('pickled and copied', lambda: [f(od) for f in (lambda o: pickle.loads(pickle.dumps(o)), copy.copy, copy.deepcopy)])
check('larger than a dict', lambda: sys.getsizeof(od) > sys.getsizeof(dict(od)))
check('fromkeys', lambda: (OrderedDict.fromkeys('ba', 1), Sub.fromkeys('ba')))
check('the order of dict()', lambda: (lambda d: (d.move_to_end('a'), dict(d), list(d.items()), {**d})[1:])(od.copy()))


EXPECTED = {
    'exact: iter':
        "(<class 'odict_iterator'>, ['a', 'b', 'c'])",
    'exact: reversed':
        "(<class 'odict_iterator'>, ['c', 'b', 'a'])",
    'exact: repr':
        "OrderedDict({'a': 1, 'b': 2, 'c': 3})",
    'exact: copy':
        "OrderedDict({'a': 1, 'b': 2, 'c': 3})",
    'exact: vars':
        '{}',
    'exact: keys':
        "(odict_keys(['a', 'b', 'c']), 3, ['a', 'b', 'c'], ['c', 'b', 'a'])",
    'exact: values':
        '(odict_values([1, 2, 3]), 3, [1, 2, 3], [3, 2, 1])',
    'exact: items':
        "(odict_items([('a', 1), ('b', 2), ('c', 3)]), 3, [('a', 1), ('b', 2), ('c', 3)], [('c', 3), ('b', 2), ('a', 1)])",
    'subclass: iter':
        "(<class 'odict_iterator'>, ['a', 'b', 'c'])",
    'subclass: reversed':
        "(<class 'odict_iterator'>, ['c', 'b', 'a'])",
    'subclass: repr':
        "Sub({'a': 1, 'b': 2, 'c': 3})",
    'subclass: copy':
        "Sub({'a': 1, 'b': 2, 'c': 3})",
    'subclass: vars':
        '{}',
    'subclass: keys':
        "(odict_keys(['a', 'b', 'c']), 3, ['a', 'b', 'c'], ['c', 'b', 'a'])",
    'subclass: values':
        '(odict_values([1, 2, 3]), 3, [1, 2, 3], [3, 2, 1])',
    'subclass: items':
        "(odict_items([('a', 1), ('b', 2), ('c', 3)]), 3, [('a', 1), ('b', 2), ('c', 3)], [('c', 3), ('b', 2), ('a', 1)])",
    'overriding: iter':
        "(<class 'odict_iterator'>, ['a', 'b', 'c'])",
    'overriding: reversed':
        "(<class 'odict_iterator'>, ['c', 'b', 'a'])",
    'overriding: repr':
        "Overriding({'k': 'got'})",
    'overriding: copy':
        "Overriding({'k': 'got'})",
    'overriding: vars':
        '{}',
    'overriding: keys':
        "(odict_keys(['a', 'b', 'c']), 3, ['a', 'b', 'c'], ['c', 'b', 'a'])",
    'overriding: values':
        '(odict_values([1, 2, 3]), 3, [1, 2, 3], [3, 2, 1])',
    'overriding: items':
        "(odict_items([('a', 1), ('b', 2), ('c', 3)]), 3, [('a', 1), ('b', 2), ('c', 3)], [('c', 3), ('b', 2), ('a', 1)])",
    'empty: iter':
        "(<class 'odict_iterator'>, [])",
    'empty: reversed':
        "(<class 'odict_iterator'>, [])",
    'empty: repr':
        'OrderedDict()',
    'empty: copy':
        'OrderedDict()',
    'empty: vars':
        '{}',
    'empty: keys':
        '(odict_keys([]), 0, [], [])',
    'empty: values':
        '(odict_values([]), 0, [], [])',
    'empty: items':
        '(odict_items([]), 0, [], [])',
    'keys: type':
        "(<class 'odict_keys'>, 'odict_keys', 'builtins', <class 'odict_iterator'>, <class 'odict_iterator'>)",
    'keys: mapping':
        "mappingproxy(OrderedDict({'a': 1, 'b': 2, 'c': 3}))",
    'keys: called':
        "TypeError: cannot create 'odict_keys' instances",
    'keys: an attribute':
        "AttributeError: 'odict_keys' object has no attribute 'x' and no __dict__ for setting new attributes",
    'keys: hash':
        "TypeError: unhashable type: 'odict_keys'",
    'keys: copied':
        "TypeError: cannot pickle 'odict_keys' object",
    'keys: pickled':
        "TypeError: cannot pickle 'odict_keys' object",
    'keys: ABCs':
        "['KeysView', 'Set', 'Reversible']",
    'keys: in':
        '(True, False, False, False)',
    'keys: and_':
        '[]',
    'keys: or_':
        "[('a', 1), ('a', 2), 'a', 'b', 'c']",
    'keys: sub':
        "['a', 'b', 'c']",
    'keys: xor':
        "[('a', 1), ('a', 2), 'a', 'b', 'c']",
    'keys: equal':
        '(True, True, False)',
    'keys: iterator, first':
        "'a'",
    'keys: iterator, __reduce__':
        "(<built-in function iter>, (['b', 'c'],))",
    'keys: iterator, copied':
        "['b', 'c']",
    'keys: iterator, pickled':
        "['b', 'c']",
    'keys: iterator, rest':
        "['b', 'c']",
    'keys: iterator, spent':
        "('end', (<built-in function iter>, ([],)))",
    'keys: reversed, __reduce__':
        "('c', (<built-in function iter>, (['b', 'a'],)))",
    'values: type':
        "(<class 'odict_values'>, 'odict_values', 'builtins', <class 'odict_iterator'>, <class 'odict_iterator'>)",
    'values: mapping':
        "mappingproxy(OrderedDict({'a': 1, 'b': 2, 'c': 3}))",
    'values: called':
        "TypeError: cannot create 'odict_values' instances",
    'values: an attribute':
        "AttributeError: 'odict_values' object has no attribute 'x' and no __dict__ for setting new attributes",
    'values: hash':
        '1',
    'values: copied':
        "TypeError: cannot pickle 'odict_values' object",
    'values: pickled':
        "TypeError: cannot pickle 'odict_values' object",
    'values: ABCs':
        "['ValuesView', 'Reversible', 'Hashable']",
    'values: in':
        '(False, True, False, False)',
    'values: and_':
        "TypeError: unsupported operand type(s) for &: 'odict_values' and 'list'",
    'values: or_':
        "TypeError: unsupported operand type(s) for |: 'odict_values' and 'list'",
    'values: sub':
        "TypeError: unsupported operand type(s) for -: 'odict_values' and 'list'",
    'values: xor':
        "TypeError: unsupported operand type(s) for ^: 'odict_values' and 'list'",
    'values: equal':
        '(False, False, True)',
    'values: iterator, first':
        '1',
    'values: iterator, __reduce__':
        '(<built-in function iter>, ([2, 3],))',
    'values: iterator, copied':
        '[2, 3]',
    'values: iterator, pickled':
        '[2, 3]',
    'values: iterator, rest':
        '[2, 3]',
    'values: iterator, spent':
        "('end', (<built-in function iter>, ([],)))",
    'values: reversed, __reduce__':
        '(3, (<built-in function iter>, ([2, 1],)))',
    'items: type':
        "(<class 'odict_items'>, 'odict_items', 'builtins', <class 'odict_iterator'>, <class 'odict_iterator'>)",
    'items: mapping':
        "mappingproxy(OrderedDict({'a': 1, 'b': 2, 'c': 3}))",
    'items: called':
        "TypeError: cannot create 'odict_items' instances",
    'items: an attribute':
        "AttributeError: 'odict_items' object has no attribute 'x' and no __dict__ for setting new attributes",
    'items: hash':
        "TypeError: unhashable type: 'odict_items'",
    'items: copied':
        "TypeError: cannot pickle 'odict_items' object",
    'items: pickled':
        "TypeError: cannot pickle 'odict_items' object",
    'items: ABCs':
        "['ItemsView', 'Set', 'Reversible']",
    'items: in':
        '(False, False, True, False)',
    'items: and_':
        "[('a', 1)]",
    'items: or_':
        "[('a', 1), ('a', 2), ('b', 2), ('c', 3)]",
    'items: sub':
        "[('b', 2), ('c', 3)]",
    'items: xor':
        "[('a', 2), ('b', 2), ('c', 3)]",
    'items: equal':
        '(True, True, False)',
    'items: iterator, first':
        "('a', 1)",
    'items: iterator, __reduce__':
        "(<built-in function iter>, ([('b', 2), ('c', 3)],))",
    'items: iterator, copied':
        "[('b', 2), ('c', 3)]",
    'items: iterator, pickled':
        "[('b', 2), ('c', 3)]",
    'items: iterator, rest':
        "[('b', 2), ('c', 3)]",
    'items: iterator, spent':
        "('end', (<built-in function iter>, ([],)))",
    'items: reversed, __reduce__':
        "(('c', 3), (<built-in function iter>, ([('b', 2), ('a', 1)],)))",
    'iterator: called':
        "TypeError: cannot create 'odict_iterator' instances",
    'iterator: its own':
        'True',
    'iterator: a generator':
        'False',
    'iterator: length_hint':
        '-1',
    'after nothing':
        "[0, 1, 2, 3, 'StopIteration: ', 'StopIteration: ']",
    'after an assignment to a key':
        "[0, 1, 2, 3, 'StopIteration: ', 'StopIteration: ']",
    'after an update of a key':
        "[0, 1, 2, 3, 'StopIteration: ', 'StopIteration: ']",
    'after a setdefault of a key':
        "[0, 1, 2, 3, 'StopIteration: ', 'StopIteration: ']",
    'after a pop of no key':
        "[0, 1, 2, 3, 'StopIteration: ', 'StopIteration: ']",
    'after a move of the last key to the end':
        "[0, 1, 2, 3, 'StopIteration: ', 'StopIteration: ']",
    'after a move of the first key to the front':
        "[0, 1, 2, 3, 'StopIteration: ', 'StopIteration: ']",
    'after a new key':
        "[0, 'RuntimeError: OrderedDict mutated during iteration', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ']",
    'after a new key by setdefault':
        "[0, 'RuntimeError: OrderedDict mutated during iteration', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ']",
    'after a new key by update':
        "[0, 'RuntimeError: OrderedDict mutated during iteration', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ']",
    'after a new key by |=':
        "[0, 'RuntimeError: OrderedDict mutated during iteration', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ']",
    'after a new key come and gone':
        "[0, 'RuntimeError: OrderedDict mutated during iteration', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ']",
    'after a deleted key':
        "[0, 'RuntimeError: OrderedDict mutated during iteration', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ']",
    'after a key deleted, another added':
        "[0, 'RuntimeError: OrderedDict mutated during iteration', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ']",
    'after a popped key':
        "[0, 'RuntimeError: OrderedDict mutated during iteration', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ']",
    'after popitem':
        "[0, 'RuntimeError: OrderedDict mutated during iteration', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ']",
    'after popitem of the first':
        "[0, 'RuntimeError: OrderedDict mutated during iteration', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ']",
    'after clear':
        "[0, 'RuntimeError: OrderedDict mutated during iteration', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ']",
    'after a move to the end':
        "[0, 'RuntimeError: OrderedDict mutated during iteration', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ']",
    'after a move to the front':
        "[0, 'RuntimeError: OrderedDict mutated during iteration', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ']",
    'keys after a move':
        "[0, 'RuntimeError: OrderedDict mutated during iteration', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ']",
    'reversed keys after an assignment':
        "[3, 2, 1, 0, 'StopIteration: ', 'StopIteration: ']",
    'values after a move':
        "[0, 'RuntimeError: OrderedDict mutated during iteration', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ']",
    'reversed values after an assignment':
        "[3, 2, 5, 0, 'StopIteration: ', 'StopIteration: ']",
    'items after a move':
        "[(0, 0), 'RuntimeError: OrderedDict mutated during iteration', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ']",
    'reversed items after an assignment':
        "[(3, 3), (2, 2), (1, 5), (0, 0), 'StopIteration: ', 'StopIteration: ']",
    'reversed after a move':
        "[3, 'RuntimeError: OrderedDict mutated during iteration', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ', 'StopIteration: ']",
    'a change after the last entry':
        "[0, 'StopIteration: ', 'StopIteration: ']",
    'a key added to an empty one':
        "([], ['a'])",
    'a move to either end':
        '([4, 0, 1, 3, 5, 2], [2, 5, 3, 1, 0, 4], 6)',
    'moves to the front after deletions':
        '([3, 5, 4, 2], [2, 4, 5, 3], 4)',
    'one key, moved both ways':
        '([0], [0], 1)',
    'many moves':
        '([5, 0, 1, 2, 3, 4], [4, 3, 2, 1, 0, 5], 6)',
    'a queue':
        '([244, 245, 246, 247, 248, 249], [249, 248, 247, 246, 245, 244], 6)',
    'popitem both ways':
        "[('c', 3), ('a', 1), ('b', 2), OrderedDict()]",
    'a move of no key':
        "KeyError: 'b'",
    'a move in an empty one':
        "KeyError: 'b'",
    'a move of an unhashable':
        "TypeError: unhashable type: 'list'",
    'popitem of an empty one':
        "KeyError: 'dictionary is empty'",
    'popitem of the first of an empty one':
        "KeyError: 'dictionary is empty'",
    'a move by an equal key':
        "OrderedDict({'c': 'z', 'b': 'y', 1: 'x'})",
    'a keyword key moved':
        "OrderedDict({'b': 2, 'a': 1})",
    'OrderedDict of two':
        'TypeError: expected at most 1 argument, got 2',
    'update with two':
        'TypeError: update() takes at most 1 positional argument (2 given)',
    'OrderedDict of an int':
        "TypeError: 'int' object is not iterable",
    'update with an int':
        "TypeError: 'int' object is not iterable",
    'OrderedDict of an empty pair':
        'ValueError: need more than 0 values to unpack',
    'update with an empty pair':
        'ValueError: need more than 0 values to unpack',
    'OrderedDict of a short pair':
        'ValueError: need more than 1 value to unpack',
    'update with a short pair':
        'ValueError: need more than 1 value to unpack',
    'OrderedDict of a long pair':
        'ValueError: too many values to unpack (expected 2)',
    'update with a long pair':
        'ValueError: too many values to unpack (expected 2)',
    'OrderedDict of a pair that is none':
        "TypeError: 'int' object is not iterable",
    'update with a pair that is none':
        "TypeError: 'int' object is not iterable",
    'OrderedDict of strings':
        "OrderedDict({'a': 'b', 'c': 'd'})",
    'update with strings':
        "OrderedDict({'a': 'b', 'c': 'd'})",
    'OrderedDict of a dict':
        "OrderedDict({'x': 1})",
    'update with a dict':
        "OrderedDict({'a': 1, 'x': 1})",
    'OrderedDict of None':
        "TypeError: 'NoneType' object is not iterable",
    'update with None':
        "TypeError: 'NoneType' object is not iterable",
    'update with items()':
        "OrderedDict({'p': 1, 'q': 2})",
    'update with keys()':
        "OrderedDict({'p': 'pp', 'q': 'qq', 'z': 3})",
    'update with itself':
        "OrderedDict({'a': 1, 'b': 2})",
    "a subclass's __setitem__ and update":
        "([('a', 1), ('b', 2), ('c', 3), ('d', 4), ('a', 1), ('b', 2), ('c', 3), ('d', 4), ('a', 1), ('b', 2), ('c', 3), ('d', 4), ('e', 5), ('z', 0), ('a', 1), ('b', 2), ('c', 3), ('d', 4)], Logging({'a': 1, 'b': 2, 'c': 3, 'd': 4}), Logging({'a': 1, 'b': 2, 'c': 3, 'd': 4, 'e': 5}), Logging({'z': 0, 'a': 1, 'b': 2, 'c': 3, 'd': 4}))",
    '__missing__':
        "('missing', 1, 2, Missing({'x': 2}))",
    'pop of no key with __missing__':
        "KeyError: 'x'",
    'pop with keywords':
        '(1, 5)',
    'comparisons':
        '[False, True, True, False, True, True, False, True]',
    'a mutating comparison':
        'RuntimeError: OrderedDict mutated during iteration',
    'a subclass with attributes':
        "([1], True, ['a', 'b', 'c'], True, ['self', 'x'])",
    '__reduce__':
        "(<class 'collections.OrderedDict'>, (), None, None, [('a', 1), ('b', 2), ('c', 3)])",
    'pickled and copied':
        "[OrderedDict({'a': 1, 'b': 2, 'c': 3}), OrderedDict({'a': 1, 'b': 2, 'c': 3}), OrderedDict({'a': 1, 'b': 2, 'c': 3})]",
    'larger than a dict':
        'True',
    'fromkeys':
        "(OrderedDict({'b': 1, 'a': 1}), Sub({'b': None, 'a': None}))",
    'the order of dict()':
        "({'b': 2, 'c': 3, 'a': 1}, [('b', 2), ('c', 3), ('a', 1)], {'b': 2, 'c': 3, 'a': 1})",
    'dict.keys: an attribute':
        "AttributeError: 'dict_keys' object has no attribute 'x' and no __dict__ for setting new attributes",
    'dict.keys: copied':
        "TypeError: cannot pickle 'dict_keys' object",
    'dict.values: an attribute':
        "AttributeError: 'dict_values' object has no attribute 'x' and no __dict__ for setting new attributes",
    'dict.values: copied':
        "TypeError: cannot pickle 'dict_values' object",
    'dict.items: an attribute':
        "AttributeError: 'dict_items' object has no attribute 'x' and no __dict__ for setting new attributes",
    'dict.items: copied':
        "TypeError: cannot pickle 'dict_items' object",
}


def mismatches():
    return [k for k in sorted(set(r) | set(EXPECTED)) if r.get(k) != EXPECTED.get(k)]


if __name__ == '__main__':
    import sys
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)

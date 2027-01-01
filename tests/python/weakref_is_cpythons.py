"""weakref answers as CPython's does (#3866).

Grail's weakref.py was a stand-in: a WeakSet had no set operations, references
compared by identity and hashed to a number of their own, a proxy forwarded no
arithmetic, and getweakrefs() raised NotImplementedError.  Every value here was
printed by CPython.
"""

import collections.abc
import copy
import gc
import operator
import pickle
import weakref
from weakref import (WeakKeyDictionary, WeakMethod, WeakSet,
                     WeakValueDictionary, finalize, getweakrefcount,
                     getweakrefs, proxy, ref)


class A:
    def __init__(self, n=0):
        self.n = n

    def m(self, *args):
        return ('m', self.n) + args

    def other(self):
        return self

    def __repr__(self):
        return 'A(%r)' % (self.n,)


class K:
    """Equal by value."""

    def __init__(self, v):
        self.v = v

    def __eq__(self, other):
        return isinstance(other, K) and self.v == other.v

    def __hash__(self):
        return hash(self.v)

    def __repr__(self):
        return 'K(%r)' % (self.v,)


class NoHash:
    __hash__ = None


class Number:
    def __init__(self, v):
        self.v = v

    def __add__(self, o):
        return ('add', self.v, o)

    def __radd__(self, o):
        return ('radd', o, self.v)

    def __iadd__(self, o):
        self.v += o
        return self

    def __matmul__(self, o):
        return ('matmul', o)

    def __pow__(self, o, m=None):
        return ('pow', o, m)

    def __divmod__(self, o):
        return ('divmod', o)

    def __neg__(self):
        return 'neg'

    def __invert__(self):
        return 'invert'

    def __index__(self):
        return self.v

    def __lt__(self, o):
        return ('lt', o)

    def __bytes__(self):
        return b'bytes'

    def __reversed__(self):
        return iter('cba')

    def __len__(self):
        return 3


def outcome(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


RESULTS = {}


def row(name, f):
    RESULTS[name] = outcome(f)


# --- references ------------------------------------------------------------

def references():
    a, b = A(1), A(2)
    k1, k2, k3 = K(1), K(1), K(2)
    row('refs_to_equal_objects', lambda: (
        ref(k1) == ref(k2), ref(k1) != ref(k2), ref(k1) == ref(k3),
        ref(k1) != ref(k3), ref(a) == ref(b), ref(a) == ref(a)))
    row('ref_and_its_object', lambda: (ref(k1) == k1, ref(k1) != k1))
    row('hash_is_the_objects', lambda: (hash(ref(k1)) == hash(k1),
                                        hash(ref(a)) == hash(a)))
    nohash = NoHash()
    row('hash_of_an_unhashable_objects_ref', lambda: hash(ref(nohash)))
    row('refs_have_no_order', lambda: ref(k1) < ref(k2))
    row('callback_attribute', lambda: (
        ref(a).__callback__, ref(a, len).__callback__ is len))

    def set_callback():
        ref(a).__callback__ = 1
    row('callback_attribute_is_readonly', set_callback)
    row('values_take_no_reference', lambda: [
        outcome(lambda: ref(v))
        for v in (1, 1 << 80, 1.5, 'a', b'a', (1,), 1j, None, True, range(3),
                  ...)])
    row('ref_takes_no_keywords', lambda: ref(a, callback=None))
    row('init_counts_its_arguments', lambda: ref(a).__init__(0, 0, 0))

    class Annotated(ref):
        def __init__(self, ob, callback=None, **notes):
            super().__init__(ob, callback)
            self.notes = notes

        def __call__(self):
            ob = super().__call__()
            return ob, self.notes
    row('subclass_with_keywords', lambda: (Annotated(a, x=1)()[0] is a,
                                           Annotated(a, x=1)()[1]))


def after_death():
    hashed, unhashed = K(5), K(5)
    r1, r2, r3 = ref(hashed), ref(unhashed), ref(hashed, lambda r: None)
    hash(r1)
    row('live_refs_are_equal', lambda: (r1 == r2, r1 == r3))
    del hashed, unhashed
    gc.collect()
    row('dead_refs', lambda: (r1(), r1 == r2, r1 != r2, r1 == r3, r1 == r1,
                              r3.__callback__))
    row('dead_ref_keeps_its_hash', lambda: hash(r1) == hash(5))
    row('dead_ref_never_hashed', lambda: hash(r2))


def callback_order():
    log = []
    a = A()
    refs = []
    for i in range(4):
        def note(r, i=i):
            log.append((i, [x() for x in refs]))
        refs.append(ref(a, note))
    del a
    gc.collect()
    row('callbacks_run_newest_first_and_see_every_ref_dead', lambda: log)


def listing():
    a = A()

    class Sub(ref):
        pass
    row('no_refs', lambda: (getweakrefcount(a), getweakrefs(a)))
    first = ref(a, len)
    second = Sub(a)
    p = proxy(a)
    basic = ref(a)
    row('getweakrefs_order', lambda: [
        {id(first): 'first', id(second): 'second', id(p): 'proxy',
         id(basic): 'basic'}[id(x)] for x in getweakrefs(a)])
    row('getweakrefcount', lambda: getweakrefcount(a))
    row('still_shared', lambda: (ref(a) is basic, proxy(a) is p))
    del first, p
    gc.collect()
    row('getweakrefcount_after_dropping_two', lambda: getweakrefcount(a))
    row('getweakrefs_of_a_number', lambda: (getweakrefcount(1), getweakrefs(1)))


# --- methods ---------------------------------------------------------------

def methods():
    a, k1, k2 = A(7), K(1), K(1)
    called = []
    w = WeakMethod(a.m, called.append)
    row('weakmethod_is_a_ref', lambda: (
        isinstance(w, ref), issubclass(WeakMethod, ref), w() == a.m, w()(1)))
    row('weakmethod_equality', lambda: (
        WeakMethod(a.m) == WeakMethod(a.m), WeakMethod(a.m) == WeakMethod(a.other),
        WeakMethod(a.m) == ref(a), hash(w) == hash(ref(a))))
    row('weakmethod_name', lambda: (WeakMethod.__name__, WeakMethod.__module__,
                                    WeakMethod.__qualname__))
    row('weakmethod_of_a_function', lambda: WeakMethod(len))
    del a
    gc.collect()
    row('weakmethod_dead', lambda: (w(), called == [w]))


# --- proxies ---------------------------------------------------------------

def proxies():
    a, n, two = A(3), Number(10), Number(2)
    p, pn = proxy(a), proxy(n)

    def call(*args):
        return args
    pc = proxy(call)
    row('proxy_types', lambda: (
        type(p) is weakref.ProxyType, type(pc) is weakref.CallableProxyType,
        type(p).__name__, type(pc).__name__, repr(type(p)), p.__class__ is A,
        isinstance(p, A)))
    row('proxies_are_shared', lambda: (proxy(a) is p, proxy(a, None) is p,
                                       proxy(a, len) is p))
    row('proxy_attributes', lambda: (p.n, p.m(1), p.other() is a,
                                     hasattr(p, 'zz'), p.__dict__ == {'n': 3}))

    def store():
        p.n = 4
        p.extra = 1
        del p.extra
        return a.n, hasattr(a, 'extra')
    row('proxy_store_and_delete', store)
    row('proxy_missing_attribute', lambda: p.zz)
    row('proxy_hash', lambda: hash(p))
    row('proxy_binary', lambda: (pn + 1, 1 + pn, pn @ 2, pn ** 3,
                                 pow(pn, 3, 5), divmod(pn, 4)))
    row('proxy_with_a_proxy', lambda: (pn + proxy(two))[2] is two)
    row('proxy_binary_unsupported', lambda: pn * 2)
    row('proxy_unary', lambda: (-pn, ~pn, operator.index(pn), bytes(pn),
                                ''.join(reversed(pn)), len(pn), bool(pn)))
    row('proxy_compare', lambda: (p == a, p != a, p == proxy(a), pn < 5))

    def inplace():
        q = proxy(n)
        q += 5
        return q is n, n.v
    row('proxy_inplace', inplace)
    row('proxy_call', lambda: pc(1, 2))
    row('plain_proxy_is_not_callable', lambda: callable(p))

    def not_an_iterator():
        class Over:
            def __iter__(self):
                return proxy(call)
        return list(Over())
    row('proxy_of_a_non_iterator', not_an_iterator)

    def iterates():
        g = (i * i for i in range(4))
        q = proxy(g)
        return next(q), list(q)
    row('proxy_of_a_generator', iterates)
    row('proxy_type_makes_no_instances', lambda: weakref.ProxyType())
    called = []
    b = A()
    pb = proxy(b, lambda r: called.append(r is pb))
    del b
    gc.collect()
    row('dead_proxy', lambda: (outcome(lambda: pb.n), outcome(lambda: bool(pb)),
                               outcome(lambda: str(pb)), called,
                               repr(pb).endswith('; dead>')))


# --- containers ------------------------------------------------------------

def sets():
    a, b, c = A(1), A(2), A(3)
    items = [a, b, c]

    def names(s):
        return sorted(x.n for x in s)
    s, t = WeakSet([a, b]), WeakSet([b, c])
    row('weakset_operations', lambda: [names(x) for x in (
        s | t, s & t, s - t, s ^ t, s.union([c]), s.intersection([a, c]),
        s.difference([a]), s.symmetric_difference([a, c]), s.copy())])
    row('weakset_comparisons', lambda: (
        s == WeakSet([b, a]), s == t, s != t, s <= s | t, s < s, s >= t,
        s.issubset(items), s.issuperset([a]), s.isdisjoint([c]), s == {a, b}))
    row('weakset_is_a_set', lambda: (
        isinstance(s, collections.abc.Set),
        isinstance(s, collections.abc.MutableSet),
        issubclass(WeakSet, collections.abc.MutableSet)))

    def inplace():
        u = WeakSet([a])
        u |= t
        first = names(u)
        u &= [a, b]
        second = names(u)
        u -= [a]
        third = names(u)
        u ^= [b, c]
        return first, second, third, names(u)
    row('weakset_inplace', inplace)
    row('weakset_pop', lambda: (WeakSet([a]).pop() is a,
                                outcome(lambda: WeakSet().pop())))
    row('weakset_by_equality', lambda: (
        K(1) in WeakSet([keep_1]), len(WeakSet([keep_1, keep_2]))))
    row('weakset_unhashable', lambda: WeakSet([NoHash()]))
    row('weakset_membership_of_a_value', lambda: (1 in s, 'x' in s, None in s))
    row('weakset_remove', lambda: outcome(lambda: s.remove(c))[:18])
    row('weakset_repr', lambda: repr(s) == repr(s.data))


keep_1, keep_2 = K(1), K(1)


def value_dicts():
    a, b = A(1), A(2)
    d = WeakValueDictionary({1: a}, x=b)
    row('wvd_is_a_mapping', lambda: (
        isinstance(d, collections.abc.MutableMapping),
        issubclass(WeakValueDictionary, collections.abc.Mapping)))
    row('wvd_reads', lambda: (d[1] is a, d.get(9, 'none'), 1 in d, 9 in d,
                              len(d), list(d), sorted(map(str, d.keys())),
                              [v.n for v in d.values()],
                              [(k, v.n) for k, v in d.items()]))
    row('wvd_union', lambda: (
        [(k, v.n) for k, v in (d | {2: b}).items()], type(d | {2: b}) is type(d),
        [(k, v.n) for k, v in ({2: b} | d).items()]))
    row('wvd_union_with_a_list', lambda: d | [1])
    row('wvd_popitem', lambda: (d.copy().popitem()[0],
                                outcome(lambda: WeakValueDictionary().popitem())))
    row('wvd_pop', lambda: (d.copy().pop(1) is a, d.pop(9, 'default'),
                            outcome(lambda: d.pop(9))))
    row('wvd_equality', lambda: (d == d.copy(), d == {1: a, 'x': b}, d == {1: a},
                                 d == 5, d != d.copy()))
    row('wvd_valuerefs', lambda: (
        [r().n for r in d.valuerefs()], [r.key for r in d.itervaluerefs()],
        isinstance(d.valuerefs()[0], weakref.KeyedRef)))
    row('wvd_setdefault', lambda: (d.setdefault(1, b) is a,
                                   d.setdefault('new', b) is b, len(d)))
    row('wvd_reversed', lambda: reversed(d))
    row('wvd_of_a_number', lambda: d.__setitem__(1, 2))


def key_dicts():
    a, b, k = A(1), A(2), K('k')
    d = WeakKeyDictionary({a: 'a', k: 'k'})
    row('wkd_by_equality', lambda: (d[K('k')], K('k') in d, d.get(K('z'), 0)))
    row('wkd_reads', lambda: (len(d), list(d.values()), 5 in d,
                              [r() for r in d.keyrefs()] == [a, k]))
    row('wkd_union', lambda: (list((d | {b: 'b'}).values()),
                              list(({b: 'b'} | d).values())))
    row('wkd_popitem', lambda: d.copy().popitem()[1])
    row('wkd_equality', lambda: (d == d.copy(), d == {a: 'a', K('k'): 'k'},
                                 d == {a: 'a'}))
    row('wkd_bad_key', lambda: d.__delitem__(13))
    row('wkd_missing_key', lambda: outcome(lambda: d[b])[:8])
    row('wkd_deepcopy', lambda: (
        lambda e: (e == d, e[a] is d[a]))(copy.deepcopy(d)))


def entries_vanish():
    objs = [A(i) for i in range(5)]
    s = WeakSet(objs)
    d = WeakValueDictionary(enumerate(objs))
    w = WeakKeyDictionary((o, o.n) for o in objs)
    del objs[1:3]
    gc.collect()
    row('entries_vanish', lambda: (
        len(s), len(d), len(w), sorted(o.n for o in s), list(d), list(w.values()),
        len(s.data), len(d.data), len(w.data), 1 in d, outcome(lambda: d[2])))
    live = [A(9)]
    s.add(live[0])
    d[1] = live[0]
    w[live[0]] = 9
    row('and_new_ones_take_their_place', lambda: (len(s), len(d), len(w), d[1].n))

    # A chain: each key is held only by the entry before it.
    chain = WeakKeyDictionary()
    first = key = A(0)
    for i in range(1, 6):
        nxt = A(i)
        chain[key] = nxt
        key = nxt
    del key, nxt
    before = len(chain)
    del first
    for _ in range(8):
        gc.collect()
    row('a_chain_of_keys_goes', lambda: (before, len(chain)))


# --- finalizers ------------------------------------------------------------

def finalizers():
    a = A()
    log = []

    def note(*args, **kwargs):
        log.append((args, kwargs))
        return len(log)
    f = finalize(a, note, 1, func=2, obj=3)
    row('finalize_peek', lambda: (f.peek() == (a, note, (1,), {'func': 2, 'obj': 3}),
                                  f.alive, f.atexit, repr(f).count("for 'A'")))
    row('finalize_call', lambda: (f(), f(), log, f.alive, f.peek(), f.detach(),
                                  repr(f).endswith('; dead>')))
    g = finalize(a, note)
    row('finalize_detach', lambda: (g.detach() == (a, note, (), {}), g.alive,
                                    g()))
    row('finalize_arguments', lambda: (
        outcome(lambda: finalize(a))[:9], outcome(lambda: finalize())[:9],
        outcome(lambda: finalize(a, func=note))[:9]))
    order = []
    for i in range(4):
        finalize(a, order.append, i).atexit = False
    del a
    f = g = None
    gc.collect()
    row('finalizers_run_newest_first', lambda: order)


# --- names and copies ------------------------------------------------------

def names():
    row('all', lambda: weakref.__all__)
    row('type_names', lambda: [
        (c.__module__, c.__name__, c.__qualname__)
        for c in (weakref.ReferenceType, weakref.ProxyType,
                  weakref.CallableProxyType, WeakKeyDictionary,
                  WeakValueDictionary, weakref.KeyedRef, finalize)])
    import _weakrefset
    row('weakrefset', lambda: (_weakrefset.WeakSet is WeakSet,
                               _weakrefset.__all__))
    row('generic', lambda: [str(c[int]) for c in (WeakKeyDictionary, ref)])
    a = A(5)
    d = WeakValueDictionary({1: a})

    def copied():
        e = copy.copy(d)
        del e[1]
        return len(d), len(e)
    row('copy_is_its_own', copied)

    def set_copied():
        b, c = A(6), A(7)
        s = WeakSet([a, b])
        s.note = ['n']
        deep = copy.deepcopy(s)
        deep.add(c)
        shallow = copy.copy(s)
        return (deep == WeakSet([a, b, c]), len(s), len(deep),
                deep.note == s.note, deep.note is s.note, shallow.note is s.note,
                shallow == s, shallow is s)
    row('set_copied', set_copied)

    def union_in_place():
        b = A(8)
        values, keys = WeakValueDictionary({1: a}), WeakKeyDictionary({a: 1})
        same = values, keys
        values |= [(2, b), (1, b)]
        keys |= {b: 2, a: 3}
        return (values is same[0], keys is same[1],
                [(k, v is b) for k, v in values.items()],
                keys[a], keys[b], len(keys))
    row('union_in_place', union_in_place)
    row('pickle_a_ref', lambda: outcome(lambda: pickle.dumps(ref(a)))[:9])


for part in (references, after_death, callback_order, listing, methods, proxies,
             sets, value_dicts, key_dicts, entries_vanish, finalizers, names):
    part()

EXPECTED = {
    'refs_to_equal_objects':
        (True, False, False, True, False, True),
    'ref_and_its_object':
        (False, True),
    'hash_is_the_objects':
        (True, True),
    'hash_of_an_unhashable_objects_ref':
        "TypeError: unhashable type: 'NoHash'",
    'refs_have_no_order':
        "TypeError: '<' not supported between instances of 'weakref.ReferenceType' and 'weakref.ReferenceType'",
    'callback_attribute':
        (None, True),
    'callback_attribute_is_readonly':
        'AttributeError: readonly attribute',
    'values_take_no_reference':
        ["TypeError: cannot create weak reference to 'int' object", "TypeError: cannot create weak reference to 'int' object", "TypeError: cannot create weak reference to 'float' object", "TypeError: cannot create weak reference to 'str' object", "TypeError: cannot create weak reference to 'bytes' object", "TypeError: cannot create weak reference to 'tuple' object", "TypeError: cannot create weak reference to 'complex' object", "TypeError: cannot create weak reference to 'NoneType' object", "TypeError: cannot create weak reference to 'bool' object", "TypeError: cannot create weak reference to 'range' object", "TypeError: cannot create weak reference to 'ellipsis' object"],
    'ref_takes_no_keywords':
        'TypeError: ref() takes no keyword arguments',
    'init_counts_its_arguments':
        'TypeError: __init__ expected at most 2 arguments, got 3',
    'subclass_with_keywords':
        (True, {'x': 1}),
    'live_refs_are_equal':
        (True, True),
    'dead_refs':
        (None, False, True, False, True, None),
    'dead_ref_keeps_its_hash':
        True,
    'dead_ref_never_hashed':
        'TypeError: weak object has gone away',
    'callbacks_run_newest_first_and_see_every_ref_dead':
        [(3, [None, None, None, None]), (2, [None, None, None, None]), (1, [None, None, None, None]), (0, [None, None, None, None])],
    'no_refs':
        (0, []),
    'getweakrefs_order':
        ['basic', 'proxy', 'second', 'first'],
    'getweakrefcount':
        4,
    'still_shared':
        (True, True),
    'getweakrefcount_after_dropping_two':
        2,
    'getweakrefs_of_a_number':
        (0, []),
    'weakmethod_is_a_ref':
        (True, True, True, ('m', 7, 1)),
    'weakmethod_equality':
        (True, False, True, True),
    'weakmethod_name':
        ('WeakMethod', 'weakref', 'WeakMethod'),
    'weakmethod_of_a_function':
        "TypeError: argument should be a bound method, not <class 'builtin_function_or_method'>",
    'weakmethod_dead':
        (None, True),
    'proxy_types':
        (True, True, 'ProxyType', 'CallableProxyType', "<class 'weakref.ProxyType'>", True, True),
    'proxies_are_shared':
        (True, True, False),
    'proxy_attributes':
        (3, ('m', 3, 1), True, False, True),
    'proxy_store_and_delete':
        (4, False),
    'proxy_missing_attribute':
        "AttributeError: 'A' object has no attribute 'zz'",
    'proxy_hash':
        "TypeError: unhashable type: 'weakref.ProxyType'",
    'proxy_binary':
        (('add', 10, 1), ('radd', 1, 10), ('matmul', 2), ('pow', 3, None), ('pow', 3, 5), ('divmod', 4)),
    'proxy_with_a_proxy':
        True,
    'proxy_binary_unsupported':
        "TypeError: unsupported operand type(s) for *: 'Number' and 'int'",
    'proxy_unary':
        ('neg', 'invert', 10, b'bytes', 'cba', 3, True),
    'proxy_compare':
        (True, False, True, ('lt', 5)),
    'proxy_inplace':
        (True, 15),
    'proxy_call':
        (1, 2),
    'plain_proxy_is_not_callable':
        False,
    'proxy_of_a_non_iterator':
        "TypeError: Weakref proxy referenced a non-iterator 'function' object",
    'proxy_of_a_generator':
        (0, [1, 4, 9]),
    'proxy_type_makes_no_instances':
        "TypeError: cannot create 'weakref.ProxyType' instances",
    'dead_proxy':
        ('ReferenceError: weakly-referenced object no longer exists', 'ReferenceError: weakly-referenced object no longer exists', 'ReferenceError: weakly-referenced object no longer exists', [True], True),
    'weakset_operations':
        [[1, 2, 3], [2], [1], [1, 3], [1, 2, 3], [1], [2], [2, 3], [1, 2]],
    'weakset_comparisons':
        (True, False, True, True, False, False, True, True, True, False),
    'weakset_is_a_set':
        (True, True, True),
    'weakset_inplace':
        ([1, 2, 3], [1, 2], [2], [3]),
    'weakset_pop':
        (True, "KeyError: 'pop from empty WeakSet'"),
    'weakset_by_equality':
        (True, 1),
    'weakset_unhashable':
        "TypeError: cannot use 'weakref.ReferenceType' as a set element (unhashable type: 'NoHash')",
    'weakset_membership_of_a_value':
        (False, False, False),
    'weakset_remove':
        'KeyError: <weakref',
    'weakset_repr':
        True,
    'wvd_is_a_mapping':
        (True, True),
    'wvd_reads':
        (True, 'none', True, False, 2, [1, 'x'], ['1', 'x'], [1, 2], [(1, 1), ('x', 2)]),
    'wvd_union':
        ([(1, 1), ('x', 2), (2, 2)], True, [(2, 2), (1, 1), ('x', 2)]),
    'wvd_union_with_a_list':
        "TypeError: unsupported operand type(s) for |: 'WeakValueDictionary' and 'list'",
    'wvd_popitem':
        ('x', "KeyError: 'popitem(): dictionary is empty'"),
    'wvd_pop':
        (True, 'default', 'KeyError: 9'),
    'wvd_equality':
        (True, True, False, False, False),
    'wvd_valuerefs':
        ([1, 2], [1, 'x'], True),
    'wvd_setdefault':
        (True, True, 3),
    'wvd_reversed':
        "TypeError: 'WeakValueDictionary' object is not reversible",
    'wvd_of_a_number':
        "TypeError: cannot create weak reference to 'int' object",
    'wkd_by_equality':
        ('k', True, 0),
    'wkd_reads':
        (2, ['a', 'k'], False, True),
    'wkd_union':
        (['a', 'k', 'b'], ['b', 'a', 'k']),
    'wkd_popitem':
        'k',
    'wkd_equality':
        (True, True, False),
    'wkd_bad_key':
        "TypeError: cannot create weak reference to 'int' object",
    'wkd_missing_key':
        'KeyError',
    'wkd_deepcopy':
        (True, True),
    'entries_vanish':
        (3, 3, 3, [0, 3, 4], [0, 3, 4], [0, 3, 4], 3, 3, 3, False, 'KeyError: 2'),
    'and_new_ones_take_their_place':
        (4, 4, 4, 9),
    'a_chain_of_keys_goes':
        (5, 0),
    'finalize_peek':
        (True, True, True, 1),
    'finalize_call':
        (1, None, [((1,), {'func': 2, 'obj': 3})], False, None, None, True),
    'finalize_detach':
        (True, False, None),
    'finalize_arguments':
        ('TypeError', 'TypeError', 'TypeError'),
    'finalizers_run_newest_first':
        [3, 2, 1, 0],
    'all':
        ['ref', 'proxy', 'getweakrefcount', 'getweakrefs', 'WeakKeyDictionary', 'ReferenceType', 'ProxyType', 'CallableProxyType', 'ProxyTypes', 'WeakValueDictionary', 'WeakSet', 'WeakMethod', 'finalize'],
    'type_names':
        [('weakref', 'ReferenceType', 'ReferenceType'), ('weakref', 'ProxyType', 'ProxyType'), ('weakref', 'CallableProxyType', 'CallableProxyType'), ('weakref', 'WeakKeyDictionary', 'WeakKeyDictionary'), ('weakref', 'WeakValueDictionary', 'WeakValueDictionary'), ('weakref', 'KeyedRef', 'KeyedRef'), ('weakref', 'finalize', 'finalize')],
    'weakrefset':
        (True, ['WeakSet']),
    'generic':
        ['weakref.WeakKeyDictionary[int]', 'weakref.ReferenceType[int]'],
    'copy_is_its_own':
        (1, 0),
    'set_copied':
        (True, 2, 3, True, False, True, True, False),
    'union_in_place':
        (True, True, [(1, True), (2, True)], 3, 2, 2),
    'pickle_a_ref':
        'TypeError',
}


def mismatches():
    return ['%s: got %r, CPython has %r' % (k, RESULTS.get(k), EXPECTED[k])
            for k in EXPECTED if RESULTS.get(k) != EXPECTED[k]]


if __name__ == '__main__':
    for _name in EXPECTED:
        _ok = RESULTS.get(_name) == EXPECTED[_name]
        print('%-4s %s' % ('OK' if _ok else 'FAIL', _name),
              '' if _ok else 'got %r, want %r' % (RESULTS.get(_name),
                                                  EXPECTED[_name]))

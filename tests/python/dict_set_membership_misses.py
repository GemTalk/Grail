"""A missed ``in'' on a dict or set is one hash probe, and the stored object
itself is still found by identity (#2946).

dict and set __contains__ walked every stored key after a hash miss,
comparing by identity, so that ``nan in {nan: 1}'' is True as in CPython (a
NaN is not equal to itself, so the hash lookup cannot find it).  The walk
ran on EVERY miss, whatever the key: 225us for a miss on 10,000 int keys.
It now runs only for a key that is not equal to itself, the one kind the
hash lookup can miss while the object is stored.

What must not change is every answer below: the stored NaN, a tuple holding
it, and an object whose __eq__ answers False for itself are found by
identity in a dict, its keys view, a set and a frozenset, a NaN that is a
different object is not, and an unhashable probe is still refused.
The last rows time a miss against a hit on the same 20,000-entry table:
about the same in CPython, and no longer hundreds of times slower here.

EXPECTED is CPython 3.14's output, printed by ``--emit''; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import sys
import time

r = {}


def t(label, thunk):
    try:
        r[label] = repr(thunk())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


nan = float('nan')
other_nan = float('inf') - float('inf')   # a NaN, and not the object above


class Never:
    """Unequal to everything, itself included."""

    def __eq__(self, other):
        return False

    __hash__ = object.__hash__


class Declines:
    """Has no answer for any comparison, itself included."""

    def __eq__(self, other):
        return NotImplemented

    __hash__ = object.__hash__


never, declines = Never(), Declines()
holding_nan = (nan,)
STORED = (nan, never, declines, holding_nan, 1, 'one', (1, 'one'))

d = {k: i for i, k in enumerate(STORED)}
s = set(STORED)
fs = frozenset(STORED)

PROBES = (('the stored nan', nan), ('another nan', other_nan), ('the stored Never', never),
          ('another Never', Never()), ('the stored Declines', declines),
          ('the stored tuple holding nan', holding_nan), ('a new tuple holding nan', (nan,)),
          ('a tuple holding another nan', (other_nan,)), ('1', 1), ('1.0', 1.0), ("'one'", 'one'),
          ('2', 2), ("'two'", 'two'), ('(1, 2)', (1, 2)), ('None', None))

for label, table in (('dict', d), ('set', s), ('frozenset', fs), ('dict keys view', d.keys())):
    t('%s membership' % label,
      lambda table=table: ['%s %s' % (name, probe in table) for name, probe in PROBES])
    t('%s refuses a list' % label, lambda table=table: [] in table)
    t('%s refuses a dict' % label, lambda table=table: {} in table)

t('a set is looked up as a frozenset', lambda: (set() in {frozenset()}, {1} in {frozenset({1})},
                                                {2} in {frozenset({1})}))
t('get finds the stored nan', lambda: (d.get(nan), d.get(other_nan), d.get(never), d.get(Never())))
t('__contains__ called directly', lambda: (d.__contains__(nan), d.__contains__(2),
                                           s.__contains__(never), s.__contains__(Never())))
t('not in', lambda: (nan not in d, other_nan not in d, 2 not in s, never not in fs))


def per_lookup(table, keys):
    """The best of five timings of one ``in'' per key, in seconds per key."""
    best = None
    for _ in range(5):
        start = time.perf_counter()
        for k in keys:
            k in table
        took = time.perf_counter() - start
        best = took if best is None else min(best, took)
    return best / len(keys)


def miss_costs_about_a_hit(table, present, absent):
    # Hundreds of times a hit while every miss walked the table; a few
    # times at most once it does not.  Hit and miss share the table, so
    # the machine's speed cancels out.
    return per_lookup(table, absent) < 20 * per_lookup(table, present)


BIG = 20000
big_dict = {k: k for k in range(BIG)}
big_set = set(range(BIG))
present = list(range(0, BIG, 10))
absent = [k + 10 ** 9 for k in present]
t('a miss on a 20,000-key dict costs about what a hit does',
  lambda: miss_costs_about_a_hit(big_dict, present, absent))
t('a miss on a 20,000-element set costs about what a hit does',
  lambda: miss_costs_about_a_hit(big_set, present, absent))
t('a miss on a 20,000-element frozenset costs about what a hit does',
  lambda: miss_costs_about_a_hit(frozenset(big_set), present, absent))


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


EXPECTED = {
    '__contains__ called directly': '(True, False, True, False)',
    'a miss on a 20,000-element frozenset costs about what a hit does': 'True',
    'a miss on a 20,000-element set costs about what a hit does': 'True',
    'a miss on a 20,000-key dict costs about what a hit does': 'True',
    'a set is looked up as a frozenset': '(True, True, False)',
    'dict keys view membership': '[\'the stored nan True\', \'another nan False\', \'the stored Never True\', \'another Never False\', \'the stored Declines True\', \'the stored tuple holding nan True\', \'a new tuple holding nan True\', \'a tuple holding another nan False\', \'1 True\', \'1.0 True\', "\'one\' True", \'2 False\', "\'two\' False", \'(1, 2) False\', \'None False\']',
    'dict keys view refuses a dict': "TypeError: cannot use 'dict' as a dict key (unhashable type: 'dict')",
    'dict keys view refuses a list': "TypeError: cannot use 'list' as a dict key (unhashable type: 'list')",
    'dict membership': '[\'the stored nan True\', \'another nan False\', \'the stored Never True\', \'another Never False\', \'the stored Declines True\', \'the stored tuple holding nan True\', \'a new tuple holding nan True\', \'a tuple holding another nan False\', \'1 True\', \'1.0 True\', "\'one\' True", \'2 False\', "\'two\' False", \'(1, 2) False\', \'None False\']',
    'dict refuses a dict': "TypeError: cannot use 'dict' as a dict key (unhashable type: 'dict')",
    'dict refuses a list': "TypeError: cannot use 'list' as a dict key (unhashable type: 'list')",
    'frozenset membership': '[\'the stored nan True\', \'another nan False\', \'the stored Never True\', \'another Never False\', \'the stored Declines True\', \'the stored tuple holding nan True\', \'a new tuple holding nan True\', \'a tuple holding another nan False\', \'1 True\', \'1.0 True\', "\'one\' True", \'2 False\', "\'two\' False", \'(1, 2) False\', \'None False\']',
    'frozenset refuses a dict': "TypeError: cannot use 'dict' as a set element (unhashable type: 'dict')",
    'frozenset refuses a list': "TypeError: cannot use 'list' as a set element (unhashable type: 'list')",
    'get finds the stored nan': '(0, None, 1, None)',
    'not in': '(False, True, True, False)',
    'set membership': '[\'the stored nan True\', \'another nan False\', \'the stored Never True\', \'another Never False\', \'the stored Declines True\', \'the stored tuple holding nan True\', \'a new tuple holding nan True\', \'a tuple holding another nan False\', \'1 True\', \'1.0 True\', "\'one\' True", \'2 False\', "\'two\' False", \'(1, 2) False\', \'None False\']',
    'set refuses a dict': "TypeError: cannot use 'dict' as a set element (unhashable type: 'dict')",
    'set refuses a list': "TypeError: cannot use 'list' as a set element (unhashable type: 'list')",
}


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

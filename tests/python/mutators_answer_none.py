"""Fixture: a method that changes its object in place answers None.

set.add answered the element it was given, set.clear the set, and set.discard
and set.remove a Smalltalk nil, which left ``r = s.remove(1)'' with r unbound.
The usual way to drop duplicates tests what add answers, so it kept nothing:
``[x for x in xs if not (x in seen or seen.add(x))]''.  dict.__delitem__, a
store through globals() or an instance's __dict__, struct.pack_into, json.dump
and a sequence iterator's __setstate__ had the same fault.  Every check here
holds under CPython 3.14, which is what makes it evidence.
"""
import collections
import io
import json
import struct

r = {}


class SubSet(set):
    pass


class SubDict(dict):
    pass


class Plain:
    pass


def answers(make, *calls):
    """What each call answers, made directly, bound first, and unbound."""
    out = []
    for name, *args in calls:
        obj = make()
        bound = getattr(make(), name)
        out.append(getattr(obj, name)(*args))
        out.append(bound(*args))
        out.append(getattr(type(obj), name)(make(), *args))
    return out


def all_none(values):
    return [v for v in values if v is not None]


SET_CALLS = [
    ('add', 3), ('add', 1), ('add', None), ('add', frozenset([1])),
    ('discard', 1), ('discard', 9), ('discard', {1}),
    ('remove', 1), ('clear',),
    ('update', [3]), ('update', [3], [4]), ('update',),
    ('difference_update', [1]), ('intersection_update', [1]),
    ('symmetric_difference_update', [1, 5]),
]
r['set'] = all_none(answers(lambda: {1, 2}, *SET_CALLS))
r['set_subclass'] = all_none(answers(lambda: SubSet([1, 2]), *SET_CALLS))

seen = set()
r['drop_duplicates'] = [x for x in [3, 1, 3, 2, 1] if not (x in seen or seen.add(x))]
seen = set()
r['drop_duplicates_and'] = [x for x in ['a', '', 'a', ''] if x not in seen and not seen.add(x)]


def statement_forms():
    s = {1, 2, 3}
    added = s.add(4)
    discarded = s.discard(1)
    removed = s.remove(2)
    contents = sorted(s)
    cleared = s.clear()
    return [added, discarded, removed, cleared, contents, len(s)]


r['assigned_in_a_function'] = statement_forms()

s = {1, 2}
r['mapped'] = [list(map(s.add, [3, 4])), list(map(s.discard, [3, 9])),
               list(map(s.remove, [4])), sorted(s)]


def missing(element):
    try:
        {1, 2}.remove(element)
    except KeyError as e:
        return e.args


r['remove_missing'] = [missing(9), missing('x'), missing({7})]

DICT_CALLS = [('__setitem__', 5, 6), ('__delitem__', 1), ('clear',),
              ('update', {3: 4}), ('update', [(3, 4)]), ('update',)]
r['dict'] = all_none(answers(lambda: {1: 2}, *DICT_CALLS))
r['dict_subclass'] = all_none(answers(lambda: SubDict({1: 2}), *DICT_CALLS))
r['defaultdict'] = all_none(answers(
    lambda: collections.defaultdict(int, {1: 2}), *DICT_CALLS))
r['ordered_dict'] = all_none(answers(
    lambda: collections.OrderedDict({1: 2}), *DICT_CALLS))

plain = Plain()
r['instance_dict'] = [plain.__dict__.__setitem__('a', 1), plain.a,
                      plain.__dict__.update(b=2), plain.b, plain.__dict__.clear()]
r['globals'] = [globals().__setitem__('made_here', 1), globals()['made_here'],
                globals().__delitem__('made_here'), 'made_here' in globals()]

buf = bytearray(4)
r['struct'] = [struct.pack_into('>i', buf, 0, 7), bytes(buf),
               struct.Struct('>h').pack_into(buf, 0, 1), bytes(buf),
               struct.pack_into('>h', memoryview(buf), 2, 9), bytes(buf),
               struct.Struct('>h').__init__('>i')]

out = io.StringIO()
r['json_dump'] = [json.dump([1, 'a'], out), out.getvalue()]


class Countdown:
    def __getitem__(self, index):
        if index > 2:
            raise IndexError(index)
        return 30 - 10 * index


it = iter(Countdown())
r['iterator_setstate'] = [it.__setstate__(1), list(it), it.__setstate__(0), list(it)]

EXPECTED = {
    'set': [],
    'set_subclass': [],
    'drop_duplicates': [3, 1, 2],
    'drop_duplicates_and': ['a', ''],
    'assigned_in_a_function': [None, None, None, None, [3, 4], 0],
    'mapped': [[None, None], [None, None], [None], [1, 2]],
    'remove_missing': [(9,), ('x',), ({7},)],
    'dict': [],
    'dict_subclass': [],
    'defaultdict': [],
    'ordered_dict': [],
    'instance_dict': [None, 1, None, 2, None],
    'globals': [None, 1, None, False],
    'struct': [None, b'\0\0\0\7', None, b'\0\1\0\7', None, b'\0\1\0\t', None],
    'json_dump': [None, '[1, "a"]'],
    'iterator_setstate': [None, [20, 10], None, []],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        ok = r[key] == EXPECTED[key]
        print('%-24s %s' % (key, 'OK' if ok else 'FAIL'))
        if not ok:
            print('    got  %r' % (r[key],))
            print('    want %r' % (EXPECTED[key],))
    print(SUMMARY)

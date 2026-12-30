"""A class listed before a built-in collection comes first in the MRO, so its
methods hide the built-in's (#2832); and an ``__init__`` inherited from a Python
class runs instead of the built-in's.

mixin_before_dict_storage.py has more on dict.
"""


class Mixin:
    def __init__(self, *a): self.args = a
    def __getitem__(self, k): return 'getitem'
    def __repr__(self): return 'repr'
    def __len__(self): return 99
    def __contains__(self, k): return True
    def __iter__(self): return iter(['iter'])
    def __hash__(self): return 7
    def __eq__(self, o): return 'eq'
    def __lt__(self, o): return 'lt'
    def __add__(self, o): return 'add'
    def __setitem__(self, k, v): self.seen = (k, v)
    def count(self, *a): return 'count'
    def index(self, x): return 'index'
    def pop(self, *a): return 'pop'
    def copy(self): return 'copy'
    def upper(self): return 'upper'


class Chaining:
    def __len__(self): return super().__len__() + 100
    def __repr__(self): return 'S:' + super().__repr__()
    def __iter__(self): return iter([('S', x) for x in super().__iter__()])


class Alternatives:
    @classmethod
    def fromhex(cls, x): return cls.__name__
    @staticmethod
    def maketrans(*a): return 'maketrans'


class Plain:
    count = 'a value'

    def __len__(self): return 42


class Deeper(Plain):
    pass


def stored(o):
    o['k'] = 1
    return o.seen


ANSWERS = {
    'init': (lambda o: len(o.args), 1),
    'getitem': (lambda o: o[0], 'getitem'),
    'repr': (repr, 'repr'),
    'len': (len, 99),
    'in': (lambda o: 'zz' in o, True),
    'iter': (lambda o: [x for x in o], ['iter']),
    'hash': (hash, 7),
    'eq': (lambda o: o == 3, 'eq'),
    'lt': (lambda o: o < 3, 'lt'),
    'add': (lambda o: o + o, 'add'),
    'setitem': (stored, ('k', 1)),
    'count': (lambda o: o.count(1), 'count'),
    'index': (lambda o: o.index(1), 'index'),
    'pop': (lambda o: o.pop(), 'pop'),
    'copy': (lambda o: o.copy(), 'copy'),
    'upper': (lambda o: o.upper(), 'upper'),
}

VALUES = {
    list: [1, 2], set: [1, 2], frozenset: [1, 2], tuple: [1, 2],
    str: 'ab', bytes: b'ab', bytearray: b'ab', dict: [(1, 2), (3, 4)],
}


def first(base):
    class C(Mixin, base): pass
    return C(VALUES[base])


def first_by_type(base):
    return type('C', (Mixin, base), {})(VALUES[base])


def last(base):
    class C(base, Plain): pass
    return len(C(VALUES[base]))


def through_a_parent(base):
    class C(Deeper, base): pass
    class D(C): pass
    o = D(VALUES[base])
    return len(o), o.count


def chaining(base):
    class C(Chaining, base): pass
    o = C(VALUES[base])
    plain = base(VALUES[base])
    return len(o), repr(o).startswith('S:'), sorted(o) == sorted(('S', x) for x in plain)


def still_the_builtin(base):
    # The built-in's own method, asked for by name, and the storage under it.
    o = first(base) if base in (tuple, frozenset, str, bytes) else last_storage(base)
    return base.__len__(o), isinstance(o, base)


def last_storage(base):
    class C(Plain, base): pass
    return C(VALUES[base])


def class_side(base):
    class C(Alternatives, base): pass
    return C.fromhex('00'), C.maketrans({}), C().fromhex('00'), C().maketrans({})


def inherited(base, params, *args, **kw):
    ns = {'calls': [], 'base': base}
    exec('class P(base):\n'
         '    def __init__(self, %s): calls.append((x, y))\n' % params, ns)
    class C(ns['P']): pass
    return len(C(*args, **kw)), ns['calls']


def mixed_in(base, *args, **kw):
    class M:
        def __init__(self, size=None): self.size = size
    class C(M, base): pass
    class D(C): pass
    return C(*args, **kw).size, D(*args, **kw).size, len(D(*args, **kw))


def calling_super(base):
    class P(base):
        def __init__(self, x, y):
            super().__init__(x)
            self.y = y
    class C(P): pass
    o = C([1, 2], y=3)
    return sorted(o), o.y


def assigned(base):
    class P(base): pass
    P.__init__ = lambda self, x: None
    class C(P): pass
    return len(P([1, 2])), len(C([1, 2]))


def refused(base):
    class C(base): pass
    answers = []
    for args, kw in (([1], [2]), {}), ((), {'x': 1}):
        try:
            answers.append(C(*args, **kw))
        except TypeError:
            answers.append('TypeError')
    return answers


def value(check, *args, **kw):
    try:
        return check(*args, **kw)
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


ROWS = []
for _base in VALUES:
    _n = _base.__name__
    for _how in (first, first_by_type):
        _o = value(_how, _base)
        for _name, (_ask, _want) in ANSWERS.items():
            ROWS.append((_n + ' ' + _how.__name__ + ' ' + _name, value(_ask, _o), _want))
    ROWS.append((_n + ' last', value(last, _base), 2))
    ROWS.append((_n + ' through a parent', value(through_a_parent, _base), (42, 'a value')))
    ROWS.append((_n + ' chaining', value(chaining, _base), (102, True, True)))
    ROWS.append((_n + ' still the builtin', value(still_the_builtin, _base), (2, True)))
for _base in (str, bytes, bytearray):
    ROWS.append((_base.__name__ + ' class side', value(class_side, _base),
                 ('C', 'maketrans', 'C', 'maketrans')))
for _base in (list, set, dict):
    _n = _base.__name__ + ' '
    _x = [(1, 2), (3, 4)]
    ROWS += [
        (_n + 'inherited init', value(inherited, _base, 'x, y', _x, 3), (0, [(_x, 3)])),
        (_n + 'inherited init by keyword', value(inherited, _base, 'x, y', _x, y=3), (0, [(_x, 3)])),
        (_n + 'inherited init with defaults', value(inherited, _base, 'x=1, y=2', _x), (0, [(_x, 2)])),
        (_n + 'inherited init with nothing', value(inherited, _base, 'x=1, y=2'), (0, [(1, 2)])),
        (_n + 'mixed-in init', value(mixed_in, _base, 7), (7, 7, 0)),
        (_n + 'mixed-in init by keyword', value(mixed_in, _base, size=7), (7, 7, 0)),
    ]
for _base in (list, set):
    _n = _base.__name__ + ' '
    ROWS += [
        (_n + 'init calling super', value(calling_super, _base), ([1, 2], 3)),
        (_n + 'assigned init', value(assigned, _base), (0, 0)),
        (_n + 'its own init still refuses', value(refused, _base), ['TypeError', 'TypeError']),
    ]

RESULTS = {}
for _name, _got, _want in ROWS:
    RESULTS[_name] = (_got == _want and type(_got) is type(_want)) or (
        'got: ' + ascii(_got)[:200] + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', name, '' if got is True else got)

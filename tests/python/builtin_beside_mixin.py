"""A class with a built-in type and a plain class as its bases gets each name from the
one that comes first, and super() in the plain class reaches the built-in (#3660,
#3663).
"""


def outcome(f, *args):
    try:
        return f(*args)
    except (TypeError, AttributeError, ValueError) as e:
        return type(e).__name__


VALUES = {int: 5, float: 1.5, str: 'ab', bytes: b'ab', bytearray: b'ab', tuple: (1, 2), list: [1, 2],
          dict: {1: 2}, set: {1, 2}, frozenset: {1}, complex: 2j}


def super_reaches_the_builtin():
    class Mixin:
        def __repr__(self):
            return 'S:' + super().__repr__()

        def __str__(self):
            return 'T:' + super().__str__()

        def __eq__(self, other):
            return 'E', super().__eq__(other)

        def __lt__(self, other):
            return 'L', super().__lt__(other)

        def __format__(self, spec):
            return 'F:' + super().__format__(spec)

        def __add__(self, other):
            return 'A', super().__add__(other)

        def __hash__(self):
            return super().__hash__()

    class Between(Mixin):
        pass
    out = {}
    for base, value in VALUES.items():
        class C(Mixin, base):
            pass

        class D(Between, base):
            pass
        other = {str: 'a', bytes: b'a', bytearray: b'a', tuple: (1,), list: [1]}.get(base, 1)
        # CPython calls list's __hash__, which is None: a TypeError with either message.
        out[base.__name__] = [
            [outcome(repr, o), outcome(str, o), o == value, o < value, outcome(format, o, ''),
             outcome(lambda: o + other), base in (dict, set, frozenset) or outcome(hash, o) ==
             (hash(value) if base.__hash__ else 'TypeError')]
            for o in (C(value), D(value))]
    return out


def super_finds_no_earlier_builtin():
    """int comes before Mixin, so nothing of it is left for Mixin's super()."""
    class Mixin:
        def ask(self, name):
            return getattr(super(), name)

    out = []
    for base in int, float:
        class C(base, Mixin):
            pass

        class D(Mixin, base):
            pass
        for cls in C, D:
            out.append([callable(outcome(cls(5).ask, n)) for n in ('__add__', 'conjugate', '__repr__')])
    return out


def first_base_wins():
    class Mixin:
        @classmethod
        def fromkeys(cls, *args):
            return 'mixin'

        @staticmethod
        def maketrans(*args):
            return 'mixin'

        @classmethod
        def fromhex(cls, *args):
            return 'mixin'

        @classmethod
        def from_bytes(cls, *args):
            return 'mixin'

        @classmethod
        def own(cls):
            return 'mixin'

        def hex(self, *args):
            return 'mixin'

        def count(self, *args):
            return 'mixin'

        def pop(self, *args):
            return 'mixin'

        def get(self, *args):
            return 'mixin'

        def bit_length(self):
            return 'mixin'

        def conjugate(self):
            return 'mixin'
    out = {}
    for base, value in VALUES.items():
        class First(base, Mixin):
            pass

        class Second(Mixin, base):
            pass
        out[base.__name__] = [
            [outcome(getattr(x, n), *args) != 'mixin' and n
             for x, n, args in ((cls, 'fromkeys', ([1],)), (cls, 'maketrans', (b'a', b'b')),
                                (cls, 'fromhex', ('61',)), (cls, 'from_bytes', (b'a',)), (cls, 'own', ()),
                                (cls(value), 'hex', ()), (cls(value), 'count', (1,)),
                                (cls(value), 'pop', ()), (cls(value), 'get', (1,)),
                                (cls(value), 'bit_length', ()), (cls(value), 'conjugate', ()))]
            for cls in (First, Second)]
    return out


RESULTS = {
    'super_reaches_the_builtin': {'bytearray': [["S:C(b'ab')", "T:C(b'ab')", ('E', True), ('L', False), "F:T:C(b'ab')",
                                                ('A', bytearray(b'aba')), True],
                                               ["S:D(b'ab')", "T:D(b'ab')", ('E', True), ('L', False), "F:T:D(b'ab')",
                                                ('A', bytearray(b'aba')), True]],
                                 'bytes': [["S:b'ab'", "T:b'ab'", ('E', True), ('L', False), "F:T:b'ab'", ('A', b'aba'),
                                            True],
                                           ["S:b'ab'", "T:b'ab'", ('E', True), ('L', False), "F:T:b'ab'", ('A', b'aba'),
                                            True]],
                                 'complex': [['S:2j', 'T:S:2j', ('E', True), ('L', NotImplemented), 'F:T:S:2j',
                                              ('A', (1+2j)), True],
                                             ['S:2j', 'T:S:2j', ('E', True), ('L', NotImplemented), 'F:T:S:2j',
                                              ('A', (1+2j)), True]],
                                 'dict': [['S:{1: 2}', 'T:S:{1: 2}', ('E', True), ('L', NotImplemented), 'F:T:S:{1: 2}',
                                           'AttributeError', True],
                                          ['S:{1: 2}', 'T:S:{1: 2}', ('E', True), ('L', NotImplemented), 'F:T:S:{1: 2}',
                                           'AttributeError', True]],
                                 'float': [['S:1.5', 'T:S:1.5', ('E', True), ('L', False), 'F:T:S:1.5', ('A', 2.5),
                                            True],
                                           ['S:1.5', 'T:S:1.5', ('E', True), ('L', False), 'F:T:S:1.5', ('A', 2.5),
                                            True]],
                                 'frozenset': [['S:C({1})', 'T:S:C({1})', ('E', True), ('L', False), 'F:T:S:C({1})',
                                                'AttributeError', True],
                                               ['S:D({1})', 'T:S:D({1})', ('E', True), ('L', False), 'F:T:S:D({1})',
                                                'AttributeError', True]],
                                 'int': [['S:5', 'T:S:5', ('E', True), ('L', False), 'F:T:S:5', ('A', 6), True],
                                         ['S:5', 'T:S:5', ('E', True), ('L', False), 'F:T:S:5', ('A', 6), True]],
                                 'list': [['S:[1, 2]', 'T:S:[1, 2]', ('E', True), ('L', False), 'F:T:S:[1, 2]',
                                           ('A', [1, 2, 1]), True],
                                          ['S:[1, 2]', 'T:S:[1, 2]', ('E', True), ('L', False), 'F:T:S:[1, 2]',
                                           ('A', [1, 2, 1]), True]],
                                 'set': [['S:C({1, 2})', 'T:S:C({1, 2})', ('E', True), ('L', False), 'F:T:S:C({1, 2})',
                                          'AttributeError', True],
                                         ['S:D({1, 2})', 'T:S:D({1, 2})', ('E', True), ('L', False), 'F:T:S:D({1, 2})',
                                          'AttributeError', True]],
                                 'str': [["S:'ab'", 'T:ab', ('E', True), ('L', False), 'F:T:ab', ('A', 'aba'), True],
                                         ["S:'ab'", 'T:ab', ('E', True), ('L', False), 'F:T:ab', ('A', 'aba'), True]],
                                 'tuple': [['S:(1, 2)', 'T:S:(1, 2)', ('E', True), ('L', False), 'F:T:S:(1, 2)',
                                            ('A', (1, 2, 1)), True],
                                           ['S:(1, 2)', 'T:S:(1, 2)', ('E', True), ('L', False), 'F:T:S:(1, 2)',
                                            ('A', (1, 2, 1)), True]]},
    'super_finds_no_earlier_builtin': [[False, False, True], [True, True, True], [False, False, True], [True, True, True]],
    'first_base_wins': {'bytearray': [[False, 'maketrans', 'fromhex', False, False, 'hex', 'count', 'pop',
                                      False, False, False],
                                     [False, False, False, False, False, False, False, False, False, False,
                                      False]],
                       'bytes': [[False, 'maketrans', 'fromhex', False, False, 'hex', 'count', False, False,
                                  False, False],
                                 [False, False, False, False, False, False, False, False, False, False,
                                  False]],
                       'complex': [[False, False, False, False, False, False, False, False, False, False,
                                    'conjugate'],
                                   [False, False, False, False, False, False, False, False, False, False,
                                    False]],
                       'dict': [['fromkeys', False, False, False, False, False, False, 'pop', 'get', False,
                                 False],
                                [False, False, False, False, False, False, False, False, False, False,
                                 False]],
                       'float': [[False, False, 'fromhex', False, False, 'hex', False, False, False, False,
                                  'conjugate'],
                                 [False, False, False, False, False, False, False, False, False, False,
                                  False]],
                       'frozenset': [[False, False, False, False, False, False, False, False, False, False,
                                      False],
                                     [False, False, False, False, False, False, False, False, False, False,
                                      False]],
                       'int': [[False, False, False, 'from_bytes', False, False, False, False, False,
                                'bit_length', 'conjugate'],
                               [False, False, False, False, False, False, False, False, False, False, False]],
                       'list': [[False, False, False, False, False, False, 'count', 'pop', False, False,
                                 False],
                                [False, False, False, False, False, False, False, False, False, False,
                                 False]],
                       'set': [[False, False, False, False, False, False, False, 'pop', False, False, False],
                               [False, False, False, False, False, False, False, False, False, False, False]],
                       'str': [[False, 'maketrans', False, False, False, False, 'count', False, False, False,
                                False],
                               [False, False, False, False, False, False, False, False, False, False, False]],
                       'tuple': [[False, False, False, False, False, False, 'count', False, False, False,
                                  False],
                                 [False, False, False, False, False, False, False, False, False, False,
                                  False]]},
}


def actual():
    return {f.__name__: f() for f in (
        super_reaches_the_builtin, super_finds_no_earlier_builtin, first_base_wins)}


def mismatches():
    return ['%s: %r is not %r' % (name, got, RESULTS[name])
            for name, got in actual().items() if got != RESULTS[name]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))

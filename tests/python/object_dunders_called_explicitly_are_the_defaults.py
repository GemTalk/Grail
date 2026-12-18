"""Fixture: object's dunders, called explicitly, are object's defaults (#2427).

``object.__repr__(x)'' and ``super().__repr__()'' run object's slot in
CPython: they never read the class dict, so a ``__repr__'' the class was
given after it was built -- ``C.__repr__ = f'', or @dataclass, which installs
its methods with setattr -- does not answer them.  Grail's object >> __repr__
was both the default and the virtual entry that forwards to such a method, so
both explicit forms gave the dataclass's repr.  The same held for __str__,
__format__, __hash__, __ne__ and the orderings; __eq__ had been fixed alone.

The virtual paths -- repr(), str(), format(), ``!r'', ``%r'', an f-string,
and an attribute read of ``__repr__'' -- must still reach the installed one.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

from dataclasses import dataclass

r = {}


def default(x):
    """object_repr's form for an instance of a class of this module."""
    return '<%s.%s object at %s>' % (__name__, type(x).__qualname__, hex(id(x)))


class A:
    def __repr__(self):
        return 'A!'


class B:
    pass


B.__repr__ = lambda self: 'B!'


class B2(B):
    pass


@dataclass
class P:
    x: int = 0

    def zero_arg_super(self):
        return super().__repr__()

    def two_arg_super(self):
        return super(P, self).__repr__()

    def super_eq(self, other):
        return super().__eq__(other)

    def super_hash(self):
        return super().__hash__()

    def super_str(self):
        return super().__str__()


class S(P):
    pass


class T(P):
    def __repr__(self):
        return 'T:' + super().__repr__()


class U(T):
    pass


class V(P):
    def __repr__(self):
        return 'V:' + object.__repr__(self)


a, b, b2, p, s, t, u, v = A(), B(), B2(), P(), S(), T(), U(), V()

r['explicit_object_repr'] = [object.__repr__(o) == default(o) for o in (a, b, b2, p, s)]
r['super_repr_in_a_dataclass'] = [
    p.zero_arg_super() == default(p),
    p.two_arg_super() == default(p),
    s.zero_arg_super() == default(s),
]
r['super_chain_reaches_the_dataclass_repr'] = [repr(t), repr(u)]
r['explicit_default_inside_an_override'] = repr(v) == 'V:' + default(v)

r['virtual_repr_still_forwards'] = [
    repr(b), repr(b2), repr(p), repr(s),
    '%r' % (p,), f'{p!r}', f'{b}', str(b2), format(p),
    b.__repr__(), type(p).__repr__(p),
]

r['str_falls_back_to_the_installed_repr'] = [str(p), object.__str__(p), p.super_str()]


class C:
    pass


C.__str__ = lambda self: 'Cs'
C.__format__ = lambda self, spec: 'Cf'
C.__hash__ = lambda self: 42
C.__eq__ = lambda self, other: 'Ceq'
C.__ne__ = lambda self, other: 'Cne'
C.__lt__ = lambda self, other: 'Clt'
c = C()

r['explicit_str_ignores_an_installed_str'] = [str(c), object.__str__(c) == default(c)]
r['explicit_format_ignores_an_installed_format'] = [
    format(c), f'{c}', object.__format__(c, ''),
]
r['explicit_hash_ignores_an_installed_hash'] = [hash(c), object.__hash__(c) == 42]
r['explicit_eq_ne_ignore_installed_ones'] = [
    c == 1, c != 1, object.__eq__(c, 1), object.__ne__(c, 1),
]
r['explicit_orderings_answer_not_implemented'] = [
    c < 1,
    object.__lt__(c, 1) is NotImplemented,
    object.__le__(c, 1) is NotImplemented,
    object.__gt__(c, 1) is NotImplemented,
    object.__ge__(c, 1) is NotImplemented,
]
r['dataclass_super_eq_and_hash'] = [
    p.super_eq(P()) is NotImplemented,
    p.super_eq(p),
    isinstance(p.super_hash(), int),
    P.__hash__ is None,
]


class NonBoolEq:
    def __eq__(self, other):
        return 'truthy'


r['ne_negates_the_truth_of_eq'] = [NonBoolEq() != 1, object.__ne__(NonBoolEq(), 1)]


class D:
    pass


D.__repr__ = object.__repr__
d = D()
r['assigning_object_repr_is_the_default'] = [repr(d) == default(d), object.__repr__(d) == default(d)]

EXPECTED = {
    'explicit_object_repr': [True, True, True, True, True],
    'super_repr_in_a_dataclass': [True, True, True],
    'super_chain_reaches_the_dataclass_repr': ['T:T(x=0)', 'T:U(x=0)'],
    'explicit_default_inside_an_override': True,
    'virtual_repr_still_forwards': [
        'B!', 'B!', 'P(x=0)', 'S(x=0)',
        'P(x=0)', 'P(x=0)', 'B!', 'B!', 'P(x=0)',
        'B!', 'P(x=0)',
    ],
    'str_falls_back_to_the_installed_repr': ['P(x=0)', 'P(x=0)', 'P(x=0)'],
    'explicit_str_ignores_an_installed_str': ['Cs', True],
    'explicit_format_ignores_an_installed_format': ['Cf', 'Cf', 'Cs'],
    'explicit_hash_ignores_an_installed_hash': [42, False],
    'explicit_eq_ne_ignore_installed_ones': ['Ceq', 'Cne', NotImplemented, False],
    'explicit_orderings_answer_not_implemented': ['Clt', True, True, True, True],
    'dataclass_super_eq_and_hash': [True, True, True, True],
    'ne_negates_the_truth_of_eq': [False, False],
    'assigning_object_repr_is_the_default': [True, True],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-46s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)

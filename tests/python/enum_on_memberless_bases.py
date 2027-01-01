# An enum with a data type and no members is a base for others.  The functional
# API and a class statement make it and its subclasses alike (#3922).
#
# Each row of ``r'' is compared with what CPython answers (EXPECTED).

import enum
from datetime import date, timedelta
from enum import Enum, ReprEnum, auto

r = {}

DATA = (
    (int, 5), (str, 'q'), (float, 1.5), (bytes, b'x'), (tuple, (1,)),
    (date, (2026, 1, 2)), (timedelta, 3), (list, ([1],)), (set, ({1},)),
    (dict, ({1: 2},)), (frozenset, ([1],)), (complex, 2),
)


@enum.property
def first(self):
    return 'first is ' + self.name


def show(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def functional(t):
    # A member named as its base's property: the class answers the member, and
    # a member answers the property.
    base = Enum('Base', {'first': first}, type=t)
    sub = base('Sub', {'first': VALUE, 'other': VALUE})
    return (sub.first.first, sub.first is sub.other, repr(sub.first))


def statement(t):
    class Base(t, Enum):
        @enum.property
        def first(self):
            return 'first is ' + self.name

    class Sub(Base):
        first = VALUE
        other = VALUE
    return (Sub.first.first, Sub.first is Sub.other, repr(Sub.first))


def statement_on_functional(t):
    class Sub(Enum('Base', {'first': first}, type=t)):
        first = VALUE
        other = VALUE
    return (Sub.first.first, Sub.first is Sub.other, repr(Sub.first))


def allocated(t):
    class Base(t, Enum):
        pass
    made = t.__new__(Base)
    return (type(made) is Base, t.__eq__(made, t()))


for t, VALUE in DATA:
    for f in (functional, statement, statement_on_functional):
        r['%s %s' % (f.__name__, t.__name__)] = show(lambda: f(t))
    if t is not date:
        r['allocated %s' % t.__name__] = show(lambda: allocated(t))


# --- _generate_next_value_ given to the functional API -----------------------

def dates(name, start, count, last_values):
    return [(2026, 1, 2), (2025, 3, 4), (2024, 5, 6)][count]


def numbered(kind, gnv):
    base = kind('Base', {'_generate_next_value_': gnv}, type=date)

    class Sub(base):
        A = auto()
        B = auto()
    made = base('Made', 'C D')
    third = auto()
    named = base('Named', dict(E=auto(), F=third, G=third))
    return ([repr(m) for m in Sub], [repr(m) for m in made],
            [repr(m) for m in named], named.G is named.F)


r['dates, Enum'] = show(lambda: numbered(Enum, dates))
r['dates, ReprEnum'] = show(lambda: numbered(ReprEnum, staticmethod(dates)))


def nearer():
    base = Enum('Base', {'_generate_next_value_': lambda n, s, c, v: n})

    class Same(base):
        A = auto()

    class Own(base):
        def _generate_next_value_(name, start, count, last_values):
            return name * 2
        A = auto()
    return (Same.A.value, Own.A.value)


r['a nearer _generate_next_value_'] = show(nearer)

EXPECTED = {
    'functional int':
        ('first is first', True, '<Sub.first: 5>'),
    'statement int':
        ('first is first', True, '<Sub.first: 5>'),
    'statement_on_functional int':
        ('first is first', True, '<Sub.first: 5>'),
    'allocated int':
        (True, True),
    'functional str':
        ('first is first', True, "<Sub.first: 'q'>"),
    'statement str':
        ('first is first', True, "<Sub.first: 'q'>"),
    'statement_on_functional str':
        ('first is first', True, "<Sub.first: 'q'>"),
    'allocated str':
        (True, True),
    'functional float':
        ('first is first', True, '<Sub.first: 1.5>'),
    'statement float':
        ('first is first', True, '<Sub.first: 1.5>'),
    'statement_on_functional float':
        ('first is first', True, '<Sub.first: 1.5>'),
    'allocated float':
        (True, True),
    'functional bytes':
        ('first is first', True, "<Sub.first: b'x'>"),
    'statement bytes':
        ('first is first', True, "<Sub.first: b'x'>"),
    'statement_on_functional bytes':
        ('first is first', True, "<Sub.first: b'x'>"),
    'allocated bytes':
        (True, True),
    'functional tuple':
        ('first is first', True, '<Sub.first: (1,)>'),
    'statement tuple':
        ('first is first', True, '<Sub.first: (1,)>'),
    'statement_on_functional tuple':
        ('first is first', True, '<Sub.first: (1,)>'),
    'allocated tuple':
        (True, True),
    'functional date':
        ('first is first', True, '<Sub.first: datetime.date(2026, 1, 2)>'),
    'statement date':
        ('first is first', True, '<Sub.first: datetime.date(2026, 1, 2)>'),
    'statement_on_functional date':
        ('first is first', True, '<Sub.first: datetime.date(2026, 1, 2)>'),
    'functional timedelta':
        ('first is first', True, '<Sub.first: datetime.timedelta(days=3)>'),
    'statement timedelta':
        ('first is first', True, '<Sub.first: datetime.timedelta(days=3)>'),
    'statement_on_functional timedelta':
        ('first is first', True, '<Sub.first: datetime.timedelta(days=3)>'),
    'allocated timedelta':
        (True, True),
    'functional list':
        ('first is first', True, '<Sub.first: [1]>'),
    'statement list':
        ('first is first', True, '<Sub.first: [1]>'),
    'statement_on_functional list':
        ('first is first', True, '<Sub.first: [1]>'),
    'allocated list':
        (True, True),
    'functional set':
        ('first is first', True, '<Sub.first: {1}>'),
    'statement set':
        ('first is first', True, '<Sub.first: {1}>'),
    'statement_on_functional set':
        ('first is first', True, '<Sub.first: {1}>'),
    'allocated set':
        (True, True),
    'functional dict':
        ('first is first', True, '<Sub.first: {1: 2}>'),
    'statement dict':
        ('first is first', True, '<Sub.first: {1: 2}>'),
    'statement_on_functional dict':
        ('first is first', True, '<Sub.first: {1: 2}>'),
    'allocated dict':
        (True, True),
    'functional frozenset':
        ('first is first', True, '<Sub.first: frozenset({1})>'),
    'statement frozenset':
        ('first is first', True, '<Sub.first: frozenset({1})>'),
    'statement_on_functional frozenset':
        ('first is first', True, '<Sub.first: frozenset({1})>'),
    'allocated frozenset':
        (True, True),
    'functional complex':
        ('first is first', True, '<Sub.first: (2+0j)>'),
    'statement complex':
        ('first is first', True, '<Sub.first: (2+0j)>'),
    'statement_on_functional complex':
        ('first is first', True, '<Sub.first: (2+0j)>'),
    'allocated complex':
        (True, True),
    'dates, Enum':
        (['<Sub.A: datetime.date(2026, 1, 2)>', '<Sub.B: datetime.date(2025, 3, 4)>'], ['<Made.C: datetime.date(2026, 1, 2)>', '<Made.D: datetime.date(2025, 3, 4)>'], ['<Named.E: datetime.date(2026, 1, 2)>', '<Named.F: datetime.date(2025, 3, 4)>'], True),
    'dates, ReprEnum':
        (['<Sub.A: datetime.date(2026, 1, 2)>', '<Sub.B: datetime.date(2025, 3, 4)>'], ['<Made.C: datetime.date(2026, 1, 2)>', '<Made.D: datetime.date(2025, 3, 4)>'], ['<Named.E: datetime.date(2026, 1, 2)>', '<Named.F: datetime.date(2025, 3, 4)>'], True),
    'a nearer _generate_next_value_':
        ('A', 'AA'),
}


def mismatches():
    return ['%s: %r, expected %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v] + [
            'unexpected row ' + k for k in r if k not in EXPECTED]


if __name__ == '__main__':
    bad = mismatches()
    for k in EXPECTED:
        print('FAIL' if any(b.startswith(k + ':') for b in bad) else 'OK  ', k)
    for b in bad:
        print(b)

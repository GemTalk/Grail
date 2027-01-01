"""An enum of dates, times or timedeltas: its members are those objects (#3912).

They have the type's attributes, methods and operators, and take part in
arithmetic with members and with plain values.

Run it under CPython to check the expected values.
"""
import copy
import pickle
from datetime import date, datetime, time, timedelta, timezone
from enum import Enum, ReprEnum

r = {}


def show(f):
    try:
        return repr(f())
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


class P(timedelta, Enum):
    WEEK = 7
    DAY = 1
    ALSO_DAY = 1


class D(date, Enum):
    A = 2026, 1, 2
    B = 2026, 1, 3


class T(time, Enum):
    NOON = 12
    TEA = 16, 30


class S(datetime, Enum):
    A = 2026, 1, 2, 3, 4
    U = 2026, 1, 2, 3, 4, 5, 6, timezone.utc


class Shown(date, ReprEnum):
    A = 2026, 1, 2


class Plain:
    def label(self):
        return self.name.lower()


class Mixed(Plain, date, Enum):
    A = 2026, 1, 2


class MyDate(date):
    def quarter(self):
        return (self.month - 1) // 3 + 1


class Own(MyDate, Enum):
    A = 2026, 5, 2


class Period(timedelta, Enum):
    def __new__(cls, value, period):
        o = timedelta.__new__(cls, value)
        o._value_ = value
        o.period = period
        return o

    month_1 = 30, 'month'
    day_30 = 30, 'day'
    day_1 = 1, 'day'


class Base(date, Enum):
    def label(self):
        return 'label of ' + self.name


class Child(Base):
    A = 2026, 1, 2


F = Enum('F', {'A': (2026, 1, 2), 'B': (2026, 1, 3)}, type=date, module=__name__)

r['timedelta operators'] = (
    P.WEEK + P.DAY, timedelta(1) + P.WEEK, P.WEEK - timedelta(1), -P.DAY, P.DAY * 3, 3 * P.DAY,
    P.WEEK / P.DAY, P.WEEK // P.DAY, P.WEEK / 2, abs(P.DAY), divmod(P.WEEK, P.DAY),
    P.DAY < P.WEEK, P.DAY == timedelta(1), timedelta(1) == P.DAY, P.DAY != P.WEEK, bool(P.DAY))
r['timedelta attributes'] = (P.WEEK.days, P.WEEK.seconds, P.WEEK.total_seconds())
r['timedelta member'] = (P.WEEK, str(P.WEEK), P.WEEK.name, P.WEEK.value, P.ALSO_DAY is P.DAY,
                         P(timedelta(7)) is P.WEEK, list(P), len(P), '%s' % P.DAY,
                         isinstance(P.WEEK, timedelta), type(P.WEEK).__mro__[1].__name__)
r['date operators'] = (D.B - D.A, D.A < D.B,
                       D.A == date(2026, 1, 2), date(2026, 1, 2) == D.A, max(D), D.A - date(2026, 1, 1))
r['date attributes'] = (D.A.year, D.A.month, D.A.day, D.A.isoformat(), D.A.weekday(),
                        D.A.strftime('%d/%m'), D.A.toordinal(), D.A.timetuple()[:3],
                        tuple(D.A.isocalendar()))
r['date member'] = (D.A, str(D.A), D.A.name, D.A.value, type(D.A.value).__name__,
                    D(date(2026, 1, 2)) is D.A, D['B'] is D.B, D.A in D, format(D.A), list(D))
# The sum is made with the member's own type, which looks for a member
r['date sum'] = [show(lambda: D.A + timedelta(1)), show(lambda: D.B - timedelta(1)),
                 show(lambda: timedelta(1) + D.A)]
r['date replace'] = show(lambda: D.A.replace(day=3))
r['date today'] = show(lambda: D.today()).split(':')[0]
r['time'] = (T.NOON, T.NOON.hour, T.TEA.minute, T.TEA.isoformat(), T.NOON < T.TEA,
             T.TEA == time(16, 30), T.TEA.value, T(time(12)) is T.NOON)
r['datetime'] = (S.A, S.A.hour, S.A.date(), S.A.time(), S.A == datetime(2026, 1, 2, 3, 4),
                 S.U.tzinfo, S.U.utcoffset(), S.A - datetime(2026, 1, 1), S.A.isoformat())
r['datetime sum'] = show(lambda: S.A + timedelta(1))
r['hash'] = (hash(D.A) == hash(date(2026, 1, 2)), {D.A: 1}[D.A], D.A in {D.A, D.B}, P.DAY in {P.DAY: 1})
r['ReprEnum'] = (Shown.A, str(Shown.A), format(Shown.A), '{:%d/%m}'.format(Shown.A), Shown.A.year)
r['a mixin'] = (Mixed.A, Mixed.A.label(), Mixed.A.year, Mixed.A > date(2026, 1, 1))
r['a subclass of date'] = (Own.A, Own.A.quarter(), type(Own.A.value).__name__, Own.A.month)
r['a __new__'] = (Period.month_1.period, Period.day_30 is Period.month_1, Period.day_1.value,
                  Period.day_1.days, Period.month_1 + Period.day_1, [m.name for m in Period], Period(30).period)
r['an enum subclass'] = (Child.A, Child.A.label(), Child.A.day, Child.A - date(2026, 1, 1))
r['the functional API'] = (F.A, F.B - F.A, F.A.year, F(date(2026, 1, 3)) is F.B, str(F.A))
r['copies'] = [copy.copy(m) is m and copy.deepcopy(m) is m for m in (P.DAY, D.A, T.TEA, S.U)]
r['pickles'] = [pickle.loads(pickle.dumps(m, p)) is m
                for m in (P.DAY, D.A, T.TEA, S.U, Child.A, F.A)
                for p in range(pickle.HIGHEST_PROTOCOL + 1)]


class OwnReduce(time):
    def __reduce_ex__(self, protocol):
        return 'of the data type'


class Reduced(OwnReduce, Enum):
    A = 1, 2


class KeepsOwn(time, Enum):
    def __reduce_ex__(self, protocol):
        return 'of the enum'
    A = 1, 2


class Assigned(time, Enum):
    A = 1, 2


Assigned.__reduce_ex__ = lambda self, protocol: 'assigned'
r['reduce'] = [show(lambda: m.__reduce_ex__(2)) for m in
               (T.TEA, S.U, Reduced.A, KeepsOwn.A, Assigned.A)]
r['member type'] = [t._member_type_.__name__ for t in (P, D, T, S, Shown, Mixed, Own, Child, F)]
r['bases'] = [[b.__name__ for b in t.__mro__] for t in (P, S, Mixed, Child)]
r['no such attribute'] = (show(lambda: D.A.hour), show(lambda: D.A.nothing))
r['refused'] = (show(lambda: P.WEEK + 1), show(lambda: D.A + D.B), show(lambda: D.A < 1),
                show(lambda: D(5)), show(lambda: D.A == 1))

r = {k: v if isinstance(v, str) else repr(v) for k, v in r.items()}

EXPECTED = {
    'reduce':
        '["(<enum \'T\'>, (datetime.time(16, 30),))", "(<enum \'S\'>, (datetime.datetime(2026, 1, 2, 3, 4, 5, 6, tzinfo=datetime.timezone.utc),))", "(<enum \'Reduced\'>, (OwnReduce(1, 2),))", "\'of the enum\'", "\'assigned\'"]',
    'timedelta operators':
        '(datetime.timedelta(days=8), datetime.timedelta(days=8), datetime.timedelta(days=6), datetime.timedelta(days=-1), datetime.timedelta(days=3), datetime.timedelta(days=3), 7.0, 7, datetime.timedelta(days=3, seconds=43200), datetime.timedelta(days=1), (7, datetime.timedelta(0)), True, True, True, True, True)',
    'timedelta attributes':
        '(7, 0, 604800.0)',
    'timedelta member':
        "(<P.WEEK: datetime.timedelta(days=7)>, 'P.WEEK', 'WEEK', datetime.timedelta(days=7), True, True, [<P.WEEK: datetime.timedelta(days=7)>, <P.DAY: datetime.timedelta(days=1)>], 2, 'P.DAY', True, 'timedelta')",
    'date operators':
        '(datetime.timedelta(days=1), True, True, True, <D.B: datetime.date(2026, 1, 3)>, datetime.timedelta(days=1))',
    'date attributes':
        "(2026, 1, 2, '2026-01-02', 4, '02/01', 739618, (2026, 1, 2), (2026, 1, 5))",
    'date member':
        "(<D.A: datetime.date(2026, 1, 2)>, 'D.A', 'A', datetime.date(2026, 1, 2), 'date', True, True, True, 'D.A', [<D.A: datetime.date(2026, 1, 2)>, <D.B: datetime.date(2026, 1, 3)>])",
    'date sum':
        "['ValueError: (2026, 1, 3) is not a valid D', 'ValueError: (2026, 1, 2) is not a valid D', 'ValueError: (2026, 1, 3) is not a valid D']",
    'date replace':
        'ValueError: (2026, 1, 3) is not a valid D',
    'date today':
        'ValueError',
    'time':
        "(<T.NOON: datetime.time(12, 0)>, 12, 30, '16:30:00', True, True, datetime.time(16, 30), True)",
    'datetime':
        "(<S.A: datetime.datetime(2026, 1, 2, 3, 4)>, 3, datetime.date(2026, 1, 2), datetime.time(3, 4), True, datetime.timezone.utc, datetime.timedelta(0), datetime.timedelta(days=1, seconds=11040), '2026-01-02T03:04:00')",
    'datetime sum':
        'ValueError: (2026, 1, 3, 3, 4, 0, 0, None) is not a valid S',
    'hash':
        '(True, 1, True, True)',
    'ReprEnum':
        "(<Shown.A: datetime.date(2026, 1, 2)>, '2026-01-02', '2026-01-02', '02/01', 2026)",
    'a mixin':
        "(<Mixed.A: datetime.date(2026, 1, 2)>, 'a', 2026, True)",
    'a subclass of date':
        "(<Own.A: MyDate(2026, 5, 2)>, 2, 'MyDate', 5)",
    'a __new__':
        "('month', True, 1, 1, datetime.timedelta(days=31), ['month_1', 'day_1'], 'month')",
    'an enum subclass':
        "(<Child.A: datetime.date(2026, 1, 2)>, 'label of A', 2, datetime.timedelta(days=1))",
    'the functional API':
        "(<F.A: datetime.date(2026, 1, 2)>, datetime.timedelta(days=1), 2026, True, 'F.A')",
    'copies':
        '[True, True, True, True]',
    'pickles':
        '[True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True, True]',
    'member type':
        "['timedelta', 'date', 'time', 'datetime', 'date', 'date', 'MyDate', 'date', 'date']",
    'bases':
        "[['P', 'timedelta', 'Enum', 'object'], ['S', 'datetime', 'date', 'Enum', 'object'], ['Mixed', 'Plain', 'date', 'Enum', 'object'], ['Child', 'Base', 'date', 'Enum', 'object']]",
    'no such attribute':
        '("AttributeError: \'D\' object has no attribute \'hour\'", "AttributeError: \'D\' object has no attribute \'nothing\'")',
    'refused':
        '("TypeError: unsupported operand type(s) for +: \'P\' and \'int\'", "TypeError: unsupported operand type(s) for +: \'D\' and \'D\'", "TypeError: \'<\' not supported between instances of \'D\' and \'int\'", \'ValueError: 5 is not a valid D\', \'False\')',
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

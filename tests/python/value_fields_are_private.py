"""The fields of a date, time, datetime, timedelta and Struct are out of a
subclass's reach (GemTalk/Grail#3952).

CPython keeps them in C fields. Grail kept them in attributes, _year to
_microseconds and _format, so a subclass that stored a name of its own there
changed the value of the object, and nothing was raised.

RESULTS maps each check to True, or to what came back instead;
ValueFieldsArePrivateTestCase asserts that mismatches() is empty.
"""
import copy
import datetime
import enum
import pickle
import struct

FIELDS = ('_year', '_month', '_day', '_hour', '_minute', '_second',
          '_microsecond', '_tzinfo', '_fold', '_days', '_seconds',
          '_microseconds', '_format')
UTC = datetime.timezone.utc
TD = datetime.timedelta

RESULTS = {}


def check(what, got, want):
    assert what not in RESULTS, what
    RESULTS[what] = got == want or 'got %r, CPython %r' % (got, want)


def mismatches():
    return ['%s: %s' % (k, v) for k, v in RESULTS.items() if v is not True]


class Takes:
    """Stores its own value under every one of the names."""

    def take(self):
        for name in FIELDS:
            setattr(self, name, 'mine')
        return self


class D(Takes, datetime.date):
    pass


class DT(Takes, datetime.datetime):
    pass


class T(Takes, datetime.time):
    pass


class Delta(Takes, datetime.timedelta):
    pass


class S(Takes, struct.Struct):
    pass


MINE = dict.fromkeys(FIELDS, 'mine')

d = D(2020, 1, 2).take()
check('a date keeps its value', (d.year, d.month, d.day, str(d), d.weekday()),
      (2020, 1, 2, '2020-01-02', 3))
check('a date is equal and hashes alike', (d == datetime.date(2020, 1, 2),
      hash(d) == hash(datetime.date(2020, 1, 2)), d < datetime.date(2020, 1, 3)),
      (True, True, True))
check('a date adds', str(d + TD(30)), '2020-02-01')
check('a date is replaced', str(d.replace(day=9)), '2020-01-09')
check("a date's own attributes", vars(d), MINE)

dt = DT(2021, 5, 6, 7, 8, 9, 10, UTC, fold=1).take()
check('a datetime keeps its value', (str(dt), dt.tzinfo is UTC, dt.fold),
      ('2021-05-06 07:08:09.000010+00:00', True, 1))
check('a datetime subtracts', str(dt - datetime.datetime(2021, 5, 6, tzinfo=UTC)),
      '7:08:09.000010')
check('a datetime splits', (str(dt.date()), str(dt.timetz())),
      ('2021-05-06', '07:08:09.000010+00:00'))
check('a datetime changes zone', str(dt.astimezone(datetime.timezone(TD(hours=2)))),
      '2021-05-06 09:08:09.000010+02:00')
check("a datetime's own attributes", vars(dt), MINE)
naive = DT(2021, 5, 6).take()
check('a naive datetime stays naive', (naive.tzinfo, naive.fold, naive.isoformat()),
      (None, 0, '2021-05-06T00:00:00'))

t = T(7, 8, 9, 10).take()
check('a time keeps its value', (str(t), t.tzinfo, t.fold), ('07:08:09.000010', None, 0))
check('a time is equal and hashes alike', (t == datetime.time(7, 8, 9, 10),
      hash(t) == hash(datetime.time(7, 8, 9, 10))), (True, True))
check("a time's own attributes", vars(t), MINE)
t = T(7, tzinfo=UTC, fold=1).take()
check('a time keeps its zone and fold', (str(t), t.tzinfo is UTC, t.fold),
      ('07:00:00+00:00', True, 1))

delta = Delta(3, 4, 5).take()
check('a timedelta keeps its value', (delta.days, delta.seconds, delta.microseconds,
      str(delta), delta.total_seconds()), (3, 4, 5, '3 days, 0:00:04.000005', 259204.000005))
check('a timedelta multiplies and compares', (str(delta * 2), delta == TD(3, 4, 5), bool(delta)),
      ('6 days, 0:00:08.000010', True, True))
check("a timedelta's own attributes", vars(delta), MINE)

s = S('<ih').take()
check('a Struct keeps its format', (s.format, s.size, s.pack(1, 2)),
      ('<ih', 6, b'\x01\0\0\0\x02\0'))
check("a Struct's own attributes", vars(s), MINE)


class Early(struct.Struct):
    def __init__(self, fmt):
        self._format = 'mine'
        try:
            self.before = self.size, self.pack(1)
        except RuntimeError as e:
            self.before = self.size, str(e)
        super().__init__(fmt)


s = Early('b')
check('a Struct with no format yet', s.before, (-1, 'Struct object is not initialized'))
check('and then with one', (s.format, s.size, s._format), ('b', 1, 'mine'))
s.__init__('h')
check('a Struct given another format', (s.format, s.size, s._format), ('h', 2, 'mine'))

for value in (d, dt, naive, T(1, 2, tzinfo=UTC, fold=1).take(), delta):
    name = 'naive DT' if value is naive else type(value).__name__
    for how, made in (('copy', copy.copy(value)), ('deepcopy', copy.deepcopy(value)),
                      ('pickle', pickle.loads(pickle.dumps(value)))):
        check('%s of a %s' % (how, name),
              (type(made) is type(value), made == value, str(made) == str(value),
               getattr(made, 'fold', 0) == getattr(value, 'fold', 0), vars(made)),
              (True, True, True, True, {}))

for value in (datetime.date(2020, 1, 2), datetime.datetime(2020, 1, 2, tzinfo=UTC, fold=1),
              datetime.time(1, tzinfo=UTC, fold=1), TD(1, 2, 3), struct.Struct('i')):
    name = type(value).__name__
    check('a plain %s has none of the names' % name,
          ([n for n in FIELDS if hasattr(value, n)], [n for n in FIELDS if n in dir(value)]),
          ([], []))


class Day(datetime.date, enum.Enum):
    FIRST = 2020, 1, 1
    LAST = 2020, 12, 31

    def __init__(self, *a):
        self._day = 'mine'


class Span(datetime.timedelta, enum.Enum):
    WEEK = 7

    def __init__(self, *a):
        self._days = 'mine'


check('an enum of dates', (Day.LAST.day, Day.LAST._day, str(Day.LAST - Day.FIRST)),
      (31, 'mine', '365 days, 0:00:00'))
check('an enum of timedeltas', (Span.WEEK.days, Span.WEEK._days, Span.WEEK.total_seconds()),
      (7, 'mine', 604800.0))


if __name__ == '__main__':
    for k, v in RESULTS.items():
        print('%-4s %s: %s' % ('OK' if v is True else 'FAIL', k, v))

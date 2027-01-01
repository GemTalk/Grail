"""A date, datetime or time made from a subclass's instance, or by one of its
alternate constructors, is made by calling the subclass (#3912).

Each row lists the calls its __new__ and __init__ see.  Every expected answer is
CPython 3.14's.
"""
from datetime import date, datetime, time, timedelta, timezone

r = {}
calls = []


def recording(base):
    class C(base):
        def __new__(cls, *args, **kw):
            calls.append(('new', args, kw))
            return super().__new__(cls, *args, **kw)

        def __init__(self, *args, **kw):
            calls.append(('init', args, kw))
    C.__name__ = C.__qualname__ = base.__name__.upper()
    return C


D, DT, T = recording(date), recording(datetime), recording(time)
d, dt, t = D(2026, 1, 2), DT(2026, 1, 2, 3, 4, 5, 6), T(1, 2)
aware = DT(2026, 1, 2, tzinfo=timezone.utc)
day, noon = timedelta(1), timezone(timedelta(hours=12))


def seen(f):
    del calls[:]
    try:
        answer = f()
        answer = (type(answer).__name__, str(answer))
    except Exception as e:
        answer = (type(e).__name__, str(e))
    return repr((answer, calls[:]))


r['date + day'] = seen(lambda: d + day)
r['day + date'] = seen(lambda: day + d)
r['date - day'] = seen(lambda: d - day)
r['date - date'] = seen(lambda: d - date(2026, 1, 1))
r['date too late'] = seen(lambda: D(9999, 12, 31) + day)
r['date.replace'] = seen(lambda: d.replace(day=3))
r['date.fromordinal'] = seen(lambda: D.fromordinal(3))
r['date.fromisoformat'] = seen(lambda: D.fromisoformat('2026-01-02'))
r['datetime + day'] = seen(lambda: dt + day)
r['datetime - day'] = seen(lambda: dt - day)
r['datetime.replace'] = seen(lambda: dt.replace(day=3))
r['datetime.replace fold'] = seen(lambda: dt.replace(fold=1))
r['datetime.fromordinal'] = seen(lambda: DT.fromordinal(3))
r['datetime.combine'] = seen(lambda: DT.combine(date(2026, 1, 1), time(1)))
r['datetime.combine zone'] = seen(lambda: DT.combine(date(2026, 1, 1), time(1), timezone.utc))
r['datetime.fromisoformat'] = seen(lambda: DT.fromisoformat('2026-01-02'))
r['datetime.fromisoformat zone'] = seen(lambda: DT.fromisoformat('2026-01-02T03:04+00:00'))
r['datetime.fromtimestamp zone'] = seen(lambda: DT.fromtimestamp(0, timezone.utc))
r['datetime.astimezone'] = seen(lambda: aware.astimezone(noon))
r['datetime.astimezone same'] = (aware.astimezone(timezone.utc) is aware)
r['datetime.date'] = seen(dt.date)
r['datetime.time'] = seen(dt.time)
r['time.replace'] = seen(lambda: t.replace(hour=3))
r['time.fromisoformat'] = seen(lambda: T.fromisoformat('01:02'))


class Needs(date):
    def __init__(self, year, month, day):
        self.label = 'day %d' % day


r['an __init__ that stores'] = [x.label for x in (
    Needs(2026, 1, 2) + day, Needs(2026, 1, 2).replace(day=9), Needs.fromordinal(40),
    Needs.fromisoformat('2026-01-05'))]


class TwoArguments(date):
    def __new__(cls, year, month):
        return super().__new__(cls, year, month, 1)


r['a constructor that cannot take the fields'] = type(TwoArguments(2026, 1)).__name__, seen(
    lambda: TwoArguments(2026, 1) + day)[:13]


class Delta(timedelta):
    pass


r['timedelta operators'] = [type(x).__name__ for x in (
    +Delta(1), abs(Delta(1)), abs(Delta(-1)), -Delta(1), Delta(1) + Delta(1), Delta(1) * 2)]
r['plain'] = repr((+day, abs(day), abs(-day), +day == day))

EXPECTED = {
    'date + day':
        "(('DATE', '2026-01-03'), [('new', (2026, 1, 3), {}), ('init', (2026, 1, 3), {})])",
    'day + date':
        "(('DATE', '2026-01-03'), [('new', (2026, 1, 3), {}), ('init', (2026, 1, 3), {})])",
    'date - day':
        "(('DATE', '2026-01-01'), [('new', (2026, 1, 1), {}), ('init', (2026, 1, 1), {})])",
    'date - date':
        "(('timedelta', '1 day, 0:00:00'), [])",
    'date too late':
        "(('OverflowError', 'date value out of range'), [('new', (9999, 12, 31), {}), ('init', (9999, 12, 31), {})])",
    'date.replace':
        "(('DATE', '2026-01-03'), [('new', (2026, 1, 3), {}), ('init', (2026, 1, 3), {})])",
    'date.fromordinal':
        "(('DATE', '0001-01-03'), [('new', (1, 1, 3), {}), ('init', (1, 1, 3), {})])",
    'date.fromisoformat':
        "(('DATE', '2026-01-02'), [('new', (2026, 1, 2), {}), ('init', (2026, 1, 2), {})])",
    'datetime + day':
        "(('DATETIME', '2026-01-03 03:04:05.000006'), [('new', (2026, 1, 3, 3, 4, 5, 6, None), {}), ('init', (2026, 1, 3, 3, 4, 5, 6, None), {})])",
    'datetime - day':
        "(('DATETIME', '2026-01-01 03:04:05.000006'), [('new', (2026, 1, 1, 3, 4, 5, 6, None), {}), ('init', (2026, 1, 1, 3, 4, 5, 6, None), {})])",
    'datetime.replace':
        "(('DATETIME', '2026-01-03 03:04:05.000006'), [('new', (2026, 1, 3, 3, 4, 5, 6, None), {}), ('init', (2026, 1, 3, 3, 4, 5, 6, None), {})])",
    'datetime.replace fold':
        "(('DATETIME', '2026-01-02 03:04:05.000006'), [('new', (2026, 1, 2, 3, 4, 5, 6, None), {'fold': 1}), ('init', (2026, 1, 2, 3, 4, 5, 6, None), {'fold': 1})])",
    'datetime.fromordinal':
        "(('DATETIME', '0001-01-03 00:00:00'), [('new', (1, 1, 3), {}), ('init', (1, 1, 3), {})])",
    'datetime.combine':
        "(('DATETIME', '2026-01-01 01:00:00'), [('new', (2026, 1, 1, 1, 0, 0, 0, None), {}), ('init', (2026, 1, 1, 1, 0, 0, 0, None), {})])",
    'datetime.combine zone':
        "(('DATETIME', '2026-01-01 01:00:00+00:00'), [('new', (2026, 1, 1, 1, 0, 0, 0, datetime.timezone.utc), {}), ('init', (2026, 1, 1, 1, 0, 0, 0, datetime.timezone.utc), {})])",
    'datetime.fromisoformat':
        "(('DATETIME', '2026-01-02 00:00:00'), [('new', (2026, 1, 2, 0, 0, 0, 0, None), {}), ('init', (2026, 1, 2, 0, 0, 0, 0, None), {})])",
    'datetime.fromisoformat zone':
        "(('DATETIME', '2026-01-02 03:04:00+00:00'), [('new', (2026, 1, 2, 3, 4, 0, 0, datetime.timezone.utc), {}), ('init', (2026, 1, 2, 3, 4, 0, 0, datetime.timezone.utc), {})])",
    'datetime.fromtimestamp zone':
        "(('DATETIME', '1970-01-01 00:00:00+00:00'), [('new', (1970, 1, 1, 0, 0, 0, 0, datetime.timezone.utc), {}), ('init', (1970, 1, 1, 0, 0, 0, 0, datetime.timezone.utc), {}), ('new', (1970, 1, 1, 0, 0, 0, 0, datetime.timezone.utc), {}), ('init', (1970, 1, 1, 0, 0, 0, 0, datetime.timezone.utc), {})])",
    'datetime.astimezone':
        "(('DATETIME', '2026-01-02 12:00:00+12:00'), [('new', (2026, 1, 2, 0, 0, 0, 0, datetime.timezone.utc), {}), ('init', (2026, 1, 2, 0, 0, 0, 0, datetime.timezone.utc), {}), ('new', (2026, 1, 2, 12, 0, 0, 0, datetime.timezone(datetime.timedelta(seconds=43200))), {}), ('init', (2026, 1, 2, 12, 0, 0, 0, datetime.timezone(datetime.timedelta(seconds=43200))), {})])",
    'datetime.astimezone same':
        True,
    'datetime.date':
        "(('date', '2026-01-02'), [])",
    'datetime.time':
        "(('time', '03:04:05.000006'), [])",
    'time.replace':
        "(('TIME', '03:02:00'), [('new', (3, 2, 0, 0, None), {}), ('init', (3, 2, 0, 0, None), {})])",
    'time.fromisoformat':
        "(('TIME', '01:02:00'), [('new', (1, 2, 0, 0, None), {}), ('init', (1, 2, 0, 0, None), {})])",
    'an __init__ that stores':
        ['day 3', 'day 9', 'day 9', 'day 5'],
    'a constructor that cannot take the fields':
        ('TwoArguments', "(('TypeError'"),
    'timedelta operators':
        ['timedelta', 'timedelta', 'timedelta', 'timedelta', 'timedelta', 'timedelta'],
    'plain':
        '(datetime.timedelta(days=1), datetime.timedelta(days=1), datetime.timedelta(days=1), True)',
}


def mismatches():
    return ['%s: %r, CPython %r' % (k, r.get(k), EXPECTED.get(k))
            for k in sorted(set(r) | set(EXPECTED)) if r.get(k) != EXPECTED.get(k)]


if __name__ == '__main__':
    for k in sorted(set(r) | set(EXPECTED)):
        print('OK  ' if r.get(k) == EXPECTED.get(k) else 'FAIL', k)
    for line in mismatches():
        print(line)

"""datetime's + and - answer NotImplemented for an operand they do not
handle, so the right operand's reflected method is tried (#3223).

CPython's date, datetime and timedelta are C types whose arithmetic slots
return NotImplemented for an operand they do not handle.  Python then tries
the right operand's __radd__ or __rsub__, and when that declines too the
operator raises a TypeError naming both types.  Grail's raised its own
TypeError at once, so the reflected method never ran.

One C slot answers an operator and its reflection, so CPython's types also
have the reflected names Grail's lacked: date's and datetime's __rsub__,
timedelta's __rtruediv__, __rfloordiv__, __rmod__ and __rdivmod__.  Its
timezone has __getinitargs__ and ordering comparisons that answer
NotImplemented.

EXPECTED is CPython 3.14's output, printed by ``--emit''; mismatches() is
what the Smalltalk test case asserts is empty.
"""

import sys
from datetime import date, datetime, timedelta, timezone

r = {}


def err(thunk):
    try:
        v = thunk()
        return (type(v).__name__, ascii(v))
    except Exception as e:
        return '%s: %s' % (type(e).__name__, ascii(str(e)))


class X:
    def __radd__(self, other):
        return 'X.__radd__'

    def __rsub__(self, other):
        return 'X.__rsub__'


d = date(2000, 1, 2)
dt = datetime(2000, 1, 2, 3)
td = timedelta(1)

# --- the right operand's reflected method runs
r['date + X'] = err(lambda: d + X())
r['date - X'] = err(lambda: d - X())
r['datetime + X'] = err(lambda: dt + X())
r['datetime - X'] = err(lambda: dt - X())
r['timedelta - X'] = err(lambda: td - X())
r['timedelta + X'] = err(lambda: td + X())

# --- when nobody handles it, the operator's TypeError names both types
r['date + 1'] = err(lambda: d + 1)
r['date - 1'] = err(lambda: d - 1)
r['datetime + 1'] = err(lambda: dt + 1)
r['datetime - 1'] = err(lambda: dt - 1)
r['timedelta - 1'] = err(lambda: td - 1)
r['1 - timedelta'] = err(lambda: 1 - td)
r['timedelta - date'] = err(lambda: td - d)
r['timedelta - datetime'] = err(lambda: td - dt)
r['date + date'] = err(lambda: d + d)
r['date - datetime'] = err(lambda: d - dt)
r['datetime - date'] = err(lambda: dt - d)

# --- the dunders themselves
r['date.__add__(1)'] = err(lambda: d.__add__(1))
r['date.__radd__(1)'] = err(lambda: d.__radd__(1))
r['date.__sub__(1)'] = err(lambda: d.__sub__(1))
r['date.__rsub__(1)'] = err(lambda: d.__rsub__(1))
r['date.__rsub__(date)'] = err(lambda: d.__rsub__(date(2000, 1, 5)))
r['date.__rsub__(timedelta)'] = err(lambda: d.__rsub__(td))
r['date.__rsub__(datetime)'] = err(lambda: d.__rsub__(dt))
r['date.__sub__(datetime)'] = err(lambda: d.__sub__(dt))
r['datetime.__add__(1)'] = err(lambda: dt.__add__(1))
r['datetime.__radd__(1)'] = err(lambda: dt.__radd__(1))
r['datetime.__sub__(1)'] = err(lambda: dt.__sub__(1))
r['datetime.__rsub__(1)'] = err(lambda: dt.__rsub__(1))
r['datetime.__rsub__(datetime)'] = err(lambda: dt.__rsub__(datetime(2000, 1, 3)))
r['datetime.__rsub__(timedelta)'] = err(lambda: dt.__rsub__(td))
r['datetime.__rsub__(date)'] = err(lambda: dt.__rsub__(d))
r['datetime.__sub__(date)'] = err(lambda: dt.__sub__(d))
r['timedelta.__add__(1)'] = err(lambda: td.__add__(1))
r['timedelta.__radd__(1)'] = err(lambda: td.__radd__(1))
r['timedelta.__sub__(1)'] = err(lambda: td.__sub__(1))
r['timedelta.__rsub__(1)'] = err(lambda: td.__rsub__(1))
r['timedelta.__rsub__(timedelta)'] = err(lambda: td.__rsub__(timedelta(3)))

# --- timedelta's reflected division
r['timedelta.__rtruediv__(timedelta)'] = err(lambda: td.__rtruediv__(timedelta(3)))
r['timedelta.__rfloordiv__(timedelta)'] = err(lambda: td.__rfloordiv__(timedelta(3)))
r['timedelta.__rmod__(timedelta)'] = err(lambda: td.__rmod__(timedelta(3)))
r['timedelta.__rdivmod__(timedelta)'] = err(lambda: td.__rdivmod__(timedelta(3)))
r['timedelta.__rtruediv__(2)'] = err(lambda: td.__rtruediv__(2))
r['timedelta.__rfloordiv__(2)'] = err(lambda: td.__rfloordiv__(2))
r['timedelta.__rmod__(2)'] = err(lambda: td.__rmod__(2))
r['timedelta.__rdivmod__(2)'] = err(lambda: td.__rdivmod__(2))
r['2 / timedelta'] = err(lambda: 2 / td)
r['2 // timedelta'] = err(lambda: 2 // td)
r['2 % timedelta'] = err(lambda: 2 % td)
r['divmod(2, timedelta)'] = err(lambda: divmod(2, td))
r['timedelta / timedelta still works'] = err(lambda: timedelta(3) / td)

# --- the names the types have
r['date and datetime have __rsub__'] = (
    hasattr(date, '__rsub__'), hasattr(datetime, '__rsub__'))
r['timedelta has the reflected divisions'] = [
    hasattr(timedelta, n)
    for n in ('__rdivmod__', '__rfloordiv__', '__rmod__', '__rtruediv__')]
r['__rsub__ in vars(date)'] = '__rsub__' in vars(date)
r['timezone.utc.__getinitargs__()'] = err(lambda: timezone.utc.__getinitargs__())
r['named timezone __getinitargs__()'] = err(
    lambda: timezone(timedelta(hours=1), 'X').__getinitargs__())
r["timezone(timedelta(0), 'UTC').__getinitargs__()"] = err(
    lambda: timezone(timedelta(0), 'UTC').__getinitargs__())
r["timezone(timedelta(0), 'UTC') is not utc"] = err(
    lambda: timezone(timedelta(0), 'UTC') is not timezone.utc)
r['timezone comparisons in vars(timezone)'] = [
    n for n in ('__lt__', '__le__', '__gt__', '__ge__') if n in vars(timezone)]
r['timezone.utc.__lt__(utc)'] = err(lambda: timezone.utc.__lt__(timezone.utc))
r['timezone.utc < timezone.utc'] = err(lambda: timezone.utc < timezone.utc)
r['timezone.utc >= timezone.utc'] = err(lambda: timezone.utc >= timezone.utc)


EXPECTED = {
    'date + X': ('str', "'X.__radd__'"),
    'date - X': ('str', "'X.__rsub__'"),
    'datetime + X': ('str', "'X.__radd__'"),
    'datetime - X': ('str', "'X.__rsub__'"),
    'timedelta - X': ('str', "'X.__rsub__'"),
    'timedelta + X': ('str', "'X.__radd__'"),
    'date + 1': 'TypeError: "unsupported operand type(s) for +: \'datetime.date\' and \'int\'"',
    'date - 1': 'TypeError: "unsupported operand type(s) for -: \'datetime.date\' and \'int\'"',
    'datetime + 1': 'TypeError: "unsupported operand type(s) for +: \'datetime.datetime\' and \'int\'"',
    'datetime - 1': 'TypeError: "unsupported operand type(s) for -: \'datetime.datetime\' and \'int\'"',
    'timedelta - 1': 'TypeError: "unsupported operand type(s) for -: \'datetime.timedelta\' and \'int\'"',
    '1 - timedelta': 'TypeError: "unsupported operand type(s) for -: \'int\' and \'datetime.timedelta\'"',
    'timedelta - date': 'TypeError: "unsupported operand type(s) for -: \'datetime.timedelta\' and \'datetime.date\'"',
    'timedelta - datetime': 'TypeError: "unsupported operand type(s) for -: \'datetime.timedelta\' and \'datetime.datetime\'"',
    'date + date': 'TypeError: "unsupported operand type(s) for +: \'datetime.date\' and \'datetime.date\'"',
    'date - datetime': 'TypeError: "unsupported operand type(s) for -: \'datetime.date\' and \'datetime.datetime\'"',
    'datetime - date': 'TypeError: "unsupported operand type(s) for -: \'datetime.datetime\' and \'datetime.date\'"',
    'date.__add__(1)': ('NotImplementedType', 'NotImplemented'),
    'date.__radd__(1)': ('NotImplementedType', 'NotImplemented'),
    'date.__sub__(1)': ('NotImplementedType', 'NotImplemented'),
    'date.__rsub__(1)': ('NotImplementedType', 'NotImplemented'),
    'date.__rsub__(date)': ('timedelta', 'datetime.timedelta(days=3)'),
    'date.__rsub__(timedelta)': ('NotImplementedType', 'NotImplemented'),
    'date.__rsub__(datetime)': ('NotImplementedType', 'NotImplemented'),
    'date.__sub__(datetime)': ('NotImplementedType', 'NotImplemented'),
    'datetime.__add__(1)': ('NotImplementedType', 'NotImplemented'),
    'datetime.__radd__(1)': ('NotImplementedType', 'NotImplemented'),
    'datetime.__sub__(1)': ('NotImplementedType', 'NotImplemented'),
    'datetime.__rsub__(1)': ('NotImplementedType', 'NotImplemented'),
    'datetime.__rsub__(datetime)': ('timedelta', 'datetime.timedelta(seconds=75600)'),
    'datetime.__rsub__(timedelta)': ('NotImplementedType', 'NotImplemented'),
    'datetime.__rsub__(date)': ('NotImplementedType', 'NotImplemented'),
    'datetime.__sub__(date)': ('NotImplementedType', 'NotImplemented'),
    'timedelta.__add__(1)': ('NotImplementedType', 'NotImplemented'),
    'timedelta.__radd__(1)': ('NotImplementedType', 'NotImplemented'),
    'timedelta.__sub__(1)': ('NotImplementedType', 'NotImplemented'),
    'timedelta.__rsub__(1)': ('NotImplementedType', 'NotImplemented'),
    'timedelta.__rsub__(timedelta)': ('timedelta', 'datetime.timedelta(days=2)'),
    'timedelta.__rtruediv__(timedelta)': ('float', '3.0'),
    'timedelta.__rfloordiv__(timedelta)': ('int', '3'),
    'timedelta.__rmod__(timedelta)': ('timedelta', 'datetime.timedelta(0)'),
    'timedelta.__rdivmod__(timedelta)': ('tuple', '(3, datetime.timedelta(0))'),
    'timedelta.__rtruediv__(2)': ('NotImplementedType', 'NotImplemented'),
    'timedelta.__rfloordiv__(2)': ('NotImplementedType', 'NotImplemented'),
    'timedelta.__rmod__(2)': ('NotImplementedType', 'NotImplemented'),
    'timedelta.__rdivmod__(2)': ('NotImplementedType', 'NotImplemented'),
    '2 / timedelta': 'TypeError: "unsupported operand type(s) for /: \'int\' and \'datetime.timedelta\'"',
    '2 // timedelta': 'TypeError: "unsupported operand type(s) for //: \'int\' and \'datetime.timedelta\'"',
    '2 % timedelta': 'TypeError: "unsupported operand type(s) for %: \'int\' and \'datetime.timedelta\'"',
    'divmod(2, timedelta)': 'TypeError: "unsupported operand type(s) for divmod(): \'int\' and \'datetime.timedelta\'"',
    'timedelta / timedelta still works': ('float', '3.0'),
    'date and datetime have __rsub__': (True, True),
    'timedelta has the reflected divisions': [True, True, True, True],
    '__rsub__ in vars(date)': True,
    'timezone.utc.__getinitargs__()': ('tuple', '(datetime.timedelta(0),)'),
    'named timezone __getinitargs__()': ('tuple', "(datetime.timedelta(seconds=3600), 'X')"),
    "timezone(timedelta(0), 'UTC').__getinitargs__()": ('tuple', "(datetime.timedelta(0), 'UTC')"),
    "timezone(timedelta(0), 'UTC') is not utc": ('bool', 'True'),
    'timezone comparisons in vars(timezone)': ['__lt__', '__le__', '__gt__', '__ge__'],
    'timezone.utc.__lt__(utc)': ('NotImplementedType', 'NotImplemented'),
    'timezone.utc < timezone.utc': 'TypeError: "\'<\' not supported between instances of \'datetime.timezone\' and \'datetime.timezone\'"',
    'timezone.utc >= timezone.utc': 'TypeError: "\'>=\' not supported between instances of \'datetime.timezone\' and \'datetime.timezone\'"',
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in r.items()}


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k, v in RESULTS.items():
            print('%-4s %s' % ('OK' if v is True else 'FAIL', k), '' if v is True else v)

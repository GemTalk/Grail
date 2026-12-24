"""zoneinfo is CPython's, and reads the system's tz database as CPython does.

Grail's zoneinfo was a UTC-only stub: ZoneInfo was not a tzinfo subclass, so
no datetime could hold one, every key but UTC and GMT raised, and TZPATH was
empty.  It is now CPython 3.14.8's pure-Python package, which finds the tz
database through sysconfig's TZPATH, CPython's configure default.

The zones are ones whose answers have not moved in years: New York in 2024,
Tehran's local mean time in 1935 (tzfile_history.py reads it too), and Lord
Howe's half-hour daylight saving.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import os
import sys
import zoneinfo
from datetime import datetime, timedelta, timezone, tzinfo

r = {}


def offset(dt):
    return dt.utcoffset() / timedelta(seconds=1)


def raised(f, *args):
    try:
        f(*args)
    except Exception as e:
        return type(e).__name__
    return 'nothing raised'


NY = zoneinfo.ZoneInfo('America/New_York')

r['ZoneInfo is a tzinfo'] = issubclass(zoneinfo.ZoneInfo, tzinfo)
r['New York, summer'] = (offset(datetime(2024, 7, 1, 12, tzinfo=NY)),
                         datetime(2024, 7, 1, 12, tzinfo=NY).tzname(),
                         datetime(2024, 7, 1, 12, tzinfo=NY).dst() / timedelta(seconds=1))
r['New York, winter'] = (offset(datetime(2024, 1, 1, 12, tzinfo=NY)),
                         datetime(2024, 1, 1, 12, tzinfo=NY).tzname())
r['a UTC instant across spring-forward'] = datetime(
    2024, 3, 10, 7, tzinfo=timezone.utc).astimezone(NY).isoformat()
r['an ambiguous wall time, fold 0 and 1'] = (
    offset(datetime(2024, 11, 3, 1, 30, tzinfo=NY)),
    offset(datetime(2024, 11, 3, 1, 30, fold=1, tzinfo=NY)))
r['local mean time, Tehran 1935'] = offset(
    datetime(1935, 6, 11, 8, tzinfo=zoneinfo.ZoneInfo('Asia/Tehran')))
r['half-hour daylight saving, Lord Howe'] = (
    offset(datetime(2024, 1, 1, 12, tzinfo=zoneinfo.ZoneInfo('Australia/Lord_Howe'))),
    offset(datetime(2024, 7, 1, 12, tzinfo=zoneinfo.ZoneInfo('Australia/Lord_Howe'))))
r['a key is cached'] = zoneinfo.ZoneInfo('Asia/Tokyo') is zoneinfo.ZoneInfo('Asia/Tokyo')
r['no_cache answers a new instance'] = (
    zoneinfo.ZoneInfo.no_cache('Asia/Tokyo') is not zoneinfo.ZoneInfo('Asia/Tokyo'))
# The repr is not pinned: CPython's C module answers 'zoneinfo.ZoneInfo(...)'
# and its pure-Python one, Grail's, 'ZoneInfo(...)'.  test_zoneinfo's
# test_repr asks only that it name the class.
r['str, and a repr naming the class and key'] = (
    str(zoneinfo.ZoneInfo('Asia/Tokyo')),
    "ZoneInfo(key='Asia/Tokyo')" in repr(zoneinfo.ZoneInfo('Asia/Tokyo')))
r['UTC'] = offset(datetime(2024, 7, 1, tzinfo=zoneinfo.ZoneInfo('UTC')))
r['a missing key'] = raised(zoneinfo.ZoneInfo, 'Nowhere/Atlantis')
r['ZoneInfoNotFoundError is a KeyError'] = issubclass(
    zoneinfo.ZoneInfoNotFoundError, KeyError)
r['a key that climbs out of the database'] = raised(zoneinfo.ZoneInfo, '../zoneinfo/UTC')
r['TZPATH is absolute directories'] = (
    len(zoneinfo.TZPATH) > 0 and all(os.path.isabs(p) for p in zoneinfo.TZPATH))
r['available_timezones'] = (
    {'America/New_York', 'Asia/Tokyo', 'UTC'} <= zoneinfo.available_timezones())


EXPECTED = {
    'New York, summer': (-14400.0, 'EDT', 3600.0),
    'New York, winter': (-18000.0, 'EST'),
    'TZPATH is absolute directories': True,
    'UTC': 0.0,
    'ZoneInfo is a tzinfo': True,
    'ZoneInfoNotFoundError is a KeyError': True,
    'a UTC instant across spring-forward': '2024-03-10T03:00:00-04:00',
    'a key is cached': True,
    'a key that climbs out of the database': 'ValueError',
    'a missing key': 'ZoneInfoNotFoundError',
    'an ambiguous wall time, fold 0 and 1': (-14400.0, -18000.0),
    'available_timezones': True,
    'half-hour daylight saving, Lord Howe': (39600.0, 37800.0),
    'local mean time, Tehran 1935': 12344.0,
    'no_cache answers a new instance': True,
    'str, and a repr naming the class and key': ('Asia/Tokyo', True),
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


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

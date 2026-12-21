"""time.mktime reads tm_isdst as the C library's mktime does (#2907).

A struct tm whose tm_isdst is 0 or 1 says which kind of local time its
fields are.  In the hour the clocks go back, that chooses between the two
instants the fields name; where no instant of that kind has those fields --
the hour skipped when the clocks go forward, or daylight time given for a
winter date -- the fields are read with that kind's offset.  Grail's mktime
ignored the field and always took the first instant it found, so
mktime(localtime(t)) was an hour out for every t in the repeated hour.

The zones are a zone file in each hemisphere, one with no daylight time,
and a POSIX rule (#2898).  tm_isdst -1 is checked only where the answer is
unambiguous: inside the repeated or skipped hour the C libraries disagree
with one another (glibc's answer even depends on its previous call).  A
positive tm_isdst is not checked in the zone with no daylight time either:
glibc refuses it (mktime answers -1, so OverflowError) and macOS reads the
fields as standard time.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit''), not written by hand.
"""

import os
import sys
import time

EXPECTED = {
    'denver_fold_0100': '[1035705600.0, 1035702000.0, 1035702000.0]',
    'denver_fold_0130': '[1035707400.0, 1035703800.0, 1035703800.0]',
    'denver_gap_0230': '[1018171800.0, 1018168200.0, 1018168200.0]',
    'denver_winter_noon': '[1040842800.0, 1040839200.0, 1040839200.0, 1040842800.0, 1040842800.0]',
    'denver_summer_noon': '[1025809200.0, 1025805600.0, 1025805600.0, 1025805600.0, 1025805600.0]',
    'denver_fold_2024': '[1730621700.0, 1730618100.0, 1730618100.0]',
    'posix_mountain_fold_0130': '[1035707400.0, 1035703800.0, 1035703800.0]',
    'posix_mountain_gap_0230': '[1018171800.0, 1018168200.0, 1018168200.0]',
    'posix_mountain_winter_noon': '[1040842800.0, 1040839200.0, 1040839200.0, 1040842800.0, 1040842800.0]',
    'posix_mountain_summer_noon': '[1025809200.0, 1025805600.0, 1025805600.0, 1025805600.0, 1025805600.0]',
    'melbourne_fold_0230': '[1017505800.0, 1017502200.0, 1017502200.0]',
    'melbourne_gap_0230': '[1035649800.0, 1035646200.0, 1035646200.0]',
    'melbourne_summer_noon': '[1040781600.0, 1040778000.0, 1040778000.0, 1040778000.0, 1040778000.0]',
    'melbourne_winter_noon': '[1025748000.0, 1025744400.0, 1025744400.0, 1025748000.0, 1025748000.0]',
    'london_fold_0100': '[1035680400.0, 1035676800.0, 1035676800.0]',
    'london_fold_0130': '[1035682200.0, 1035678600.0, 1035678600.0]',
    'london_gap_0130': '[1017538200.0, 1017534600.0, 1017534600.0]',
    'london_winter_noon': '[1040817600.0, 1040814000.0, 1040814000.0, 1040817600.0, 1040817600.0]',
    'london_summer_noon': '[1025784000.0, 1025780400.0, 1025780400.0, 1025780400.0, 1025780400.0]',
    'utc_noon': '[1025784000.0, 1025784000.0, 1025784000.0]',
    'denver_round_trip_misses': '[]',
    'posix_mountain_round_trip_misses': '[]',
    'melbourne_round_trip_misses': '[]',
    'london_round_trip_misses': '[]',
}

_ZONES = {
    'denver': ('America/Denver', [
        ('fold_0100', (2002, 10, 27, 1, 0, 0)),
        ('fold_0130', (2002, 10, 27, 1, 30, 0)),
        ('gap_0230', (2002, 4, 7, 2, 30, 0)),
        ('winter_noon', (2002, 12, 25, 12, 0, 0)),
        ('summer_noon', (2002, 7, 4, 12, 0, 0)),
        ('fold_2024', (2024, 11, 3, 1, 15, 0)),
    ]),
    'posix_mountain': ('MST+07MDT,M4.1.0,M10.5.0', [
        ('fold_0130', (2002, 10, 27, 1, 30, 0)),
        ('gap_0230', (2002, 4, 7, 2, 30, 0)),
        ('winter_noon', (2002, 12, 25, 12, 0, 0)),
        ('summer_noon', (2002, 7, 4, 12, 0, 0)),
    ]),
    'melbourne': ('Australia/Melbourne', [
        ('fold_0230', (2002, 3, 31, 2, 30, 0)),
        ('gap_0230', (2002, 10, 27, 2, 30, 0)),
        ('summer_noon', (2002, 12, 25, 12, 0, 0)),
        ('winter_noon', (2002, 7, 4, 12, 0, 0)),
    ]),
    'london': ('Europe/London', [
        ('fold_0100', (2002, 10, 27, 1, 0, 0)),
        ('fold_0130', (2002, 10, 27, 1, 30, 0)),
        ('gap_0130', (2002, 3, 31, 1, 30, 0)),
        ('winter_noon', (2002, 12, 25, 12, 0, 0)),
        ('summer_noon', (2002, 7, 4, 12, 0, 0)),
    ]),
    'utc': ('UTC', [
        ('noon', (2002, 7, 4, 12, 0, 0)),
    ]),
}

# Unambiguous times, where tm_isdst -1 has one answer everywhere.
_PLAIN = ('winter_noon', 'summer_noon', 'noon')

# Zones with no daylight time, where a positive tm_isdst has none.
_NO_DST = ('utc',)

# The hours the clocks go back, every 15 minutes: mktime(localtime(t)) is t.
_FOLDS = {
    'denver': ('America/Denver', 1035698400),
    'posix_mountain': ('MST+07MDT,M4.1.0,M10.5.0', 1035698400),
    'melbourne': ('Australia/Melbourne', 1017496800),
    'london': ('Europe/London', 1035673200),
}


def _under(spec, func):
    saved = os.environ.get('TZ')
    os.environ['TZ'] = spec
    try:
        time.tzset()
        return func()
    finally:
        if saved is None:
            os.environ.pop('TZ', None)
        else:
            os.environ['TZ'] = saved
        time.tzset()


def _mktimes(fields, flags):
    return [time.mktime(fields + (0, 0, flag)) for flag in flags]


def _round_trip_misses(start):
    misses = []
    for k in range(4 * 4):
        t = start + k * 900
        if time.mktime(time.localtime(t)) != t:
            misses.append(t)
    return misses


CHECKS = []
for _zone, (_spec, _cases) in _ZONES.items():
    for _label, _fields in _cases:
        if _zone in _NO_DST:
            _flags = (0, -1, -7)
        elif _label in _PLAIN:
            _flags = (0, 1, 2, -1, -7)
        else:
            _flags = (0, 1, 2)
        CHECKS.append(('%s_%s' % (_zone, _label),
                       lambda s=_spec, f=_fields, fl=_flags: _under(s, lambda: _mktimes(f, fl))))
for _zone, (_spec, _start) in _FOLDS.items():
    CHECKS.append(('%s_round_trip_misses' % _zone,
                   lambda s=_spec, t=_start: _under(s, lambda: _round_trip_misses(t))))


def _results():
    out = {}
    for key, check in CHECKS:
        try:
            out[key] = repr(check())
        except BaseException as exc:
            out[key] = 'raised %s: %s' % (type(exc).__name__, exc)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)

"""zoneinfo finds the tz database that ships with GemStone.

A small container has no /usr/share/zoneinfo, and there zoneinfo knew no zone
but UTC.  The product's copy is now the last directory of TZPATH (#1453).  This
reads that directory alone, so the answers cannot come from the host's.

There is no such directory for CPython to read, so this does not run under it.
GemStoneTzDatabaseTestCase asserts that mismatches() is empty.
"""

import os
import sysconfig
import zoneinfo
from datetime import datetime, timedelta

TZPATH = sysconfig.get_config_var('TZPATH').split(os.pathsep)


def answers():
    old = zoneinfo.TZPATH
    zoneinfo.reset_tzpath([TZPATH[-1]])
    try:
        # no_cache: a zone another test read is not to answer for this one.
        zone = zoneinfo.ZoneInfo.no_cache('America/New_York')
        summer = datetime(2024, 7, 1, 12, tzinfo=zone)
        winter = datetime(2024, 1, 1, 12, tzinfo=zone)
        return {
            'the directory': TZPATH[-1] == os.environ['GEMSTONE'] + '/pub/timezone/usr/share/zoneinfo',
            "the host's come first": TZPATH[0] == '/usr/share/zoneinfo',
            'summer': (summer.tzname(), summer.utcoffset() == timedelta(hours=-4)),
            'winter': (winter.tzname(), winter.utcoffset() == timedelta(hours=-5)),
            'zones': len(zoneinfo.available_timezones()) > 400,
        }
    finally:
        zoneinfo.reset_tzpath(old)


EXPECTED = {
    'the directory': True,
    "the host's come first": True,
    'summer': ('EDT', True),
    'winter': ('EST', True),
    'zones': True,
}


def mismatches():
    r = answers()
    return ['%s: got %r' % (k, r.get(k)) for k in EXPECTED if r.get(k) != EXPECTED[k]]

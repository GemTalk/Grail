"""time.tzset() keeps the rule a POSIX TZ string writes (#2898).

``STD offset [DST [offset] [,start[/time],end[/time]]]'' names no zone
file; the C library under CPython reads the rule from the string itself.
Grail translated the string to a zone-database name instead -- EST5EDT for
``EST+05EDT,M3.2.0,M11.1.0'' -- which carried the United States' history
rather than the rule written, and had no name at all for a zone east of
UTC with daylight time, so ``AEST-10AEDT-11,M10.5.0,M3.5.0'' (Victoria,
daylight time across the new year) made tzset raise.

Each check sets TZ, calls tzset and reads the module's globals, localtime
on both sides of the changes, mktime's inverse and datetime.fromtimestamp,
which reads local time through the session zone.  Only instants
after 1970 are used: macOS's C library reads standard time before its first
change in 1970 and glibc applies the rule to every year, as Grail does.  A
string with no dates is left out too: both C libraries then take them from
the machine's posixrules file.  The repeated hour when the clocks go back is
left out (mktime ignores tm_isdst, #2907).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit''), not written by hand.
"""

import datetime
import os
import sys
import time

EXPECTED = {
    'test_time_test_tzset': "[(True, 0, 0, 0), (True, ('EST', 'EDT'), 1, 18000, 14400, 0), (True, ('AEST', 'AEDT'), 1, -36000, -39600, 1)]",
    'restored': 'True',
    'eastern_april_globals': "(('EST', 'EDT'), 18000, 14400, 1)",
    'eastern_april_localtime': "[(1999, 12, 31, 19, 0, 0, 4, 365, 0, 'EST', -18000), (2000, 2, 28, 19, 0, 0, 0, 59, 0, 'EST', -18000), (2002, 3, 30, 19, 0, 0, 5, 89, 0, 'EST', -18000), (2002, 3, 30, 20, 59, 59, 5, 89, 0, 'EST', -18000), (2002, 3, 30, 21, 0, 0, 5, 89, 0, 'EST', -18000), (2002, 10, 27, 2, 0, 0, 6, 300, 0, 'EST', -18000), (2002, 10, 27, 4, 0, 0, 6, 300, 0, 'EST', -18000), (2002, 12, 24, 19, 0, 0, 1, 358, 0, 'EST', -18000), (2020, 9, 13, 8, 26, 40, 6, 257, 1, 'EDT', -14400), (2024, 3, 30, 11, 0, 0, 5, 90, 0, 'EST', -18000), (2024, 9, 28, 19, 0, 0, 5, 272, 1, 'EDT', -14400), (2036, 7, 18, 9, 20, 0, 4, 200, 1, 'EDT', -14400)]",
    'eastern_april_mktime_misses': '[]',
    'eastern_april_fromtimestamp': "['1999-12-31T19:00:00', '2000-02-28T19:00:00', '2002-03-30T19:00:00', '2002-03-30T20:59:59', '2002-03-30T21:00:00', '2002-10-27T02:00:00', '2002-10-27T04:00:00', '2002-12-24T19:00:00', '2020-09-13T08:26:40', '2024-03-30T11:00:00', '2024-09-28T19:00:00', '2036-07-18T09:20:00']",
    'victoria_globals': "(('AEST', 'AEDT'), -36000, -39600, 1)",
    'victoria_localtime': "[(2000, 1, 1, 11, 0, 0, 5, 1, 1, 'AEDT', 39600), (2000, 2, 29, 11, 0, 0, 1, 60, 1, 'AEDT', 39600), (2002, 3, 31, 10, 0, 0, 6, 90, 0, 'AEST', 36000), (2002, 3, 31, 11, 59, 59, 6, 90, 0, 'AEST', 36000), (2002, 3, 31, 12, 0, 0, 6, 90, 0, 'AEST', 36000), (2002, 10, 27, 18, 0, 0, 6, 300, 1, 'AEDT', 39600), (2002, 10, 27, 20, 0, 0, 6, 300, 1, 'AEDT', 39600), (2002, 12, 25, 11, 0, 0, 2, 359, 1, 'AEDT', 39600), (2020, 9, 13, 22, 26, 40, 6, 257, 0, 'AEST', 36000), (2024, 3, 31, 2, 0, 0, 6, 91, 0, 'AEST', 36000), (2024, 9, 29, 9, 0, 0, 6, 273, 0, 'AEST', 36000), (2036, 7, 18, 23, 20, 0, 4, 200, 0, 'AEST', 36000)]",
    'victoria_mktime_misses': '[]',
    'victoria_fromtimestamp': "['2000-01-01T11:00:00', '2000-02-29T11:00:00', '2002-03-31T10:00:00', '2002-03-31T11:59:59', '2002-03-31T12:00:00', '2002-10-27T18:00:00', '2002-10-27T20:00:00', '2002-12-25T11:00:00', '2020-09-13T22:26:40', '2024-03-31T02:00:00', '2024-09-29T09:00:00', '2036-07-18T23:20:00']",
    'utc_plus_0_globals': "(('UTC', 'UTC'), 0, 0, 0)",
    'utc_plus_0_localtime': "[(2000, 1, 1, 0, 0, 0, 5, 1, 0, 'UTC', 0), (2000, 2, 29, 0, 0, 0, 1, 60, 0, 'UTC', 0), (2002, 3, 31, 0, 0, 0, 6, 90, 0, 'UTC', 0), (2002, 3, 31, 1, 59, 59, 6, 90, 0, 'UTC', 0), (2002, 3, 31, 2, 0, 0, 6, 90, 0, 'UTC', 0), (2002, 10, 27, 7, 0, 0, 6, 300, 0, 'UTC', 0), (2002, 10, 27, 9, 0, 0, 6, 300, 0, 'UTC', 0), (2002, 12, 25, 0, 0, 0, 2, 359, 0, 'UTC', 0), (2020, 9, 13, 12, 26, 40, 6, 257, 0, 'UTC', 0), (2024, 3, 30, 16, 0, 0, 5, 90, 0, 'UTC', 0), (2024, 9, 28, 23, 0, 0, 5, 272, 0, 'UTC', 0), (2036, 7, 18, 13, 20, 0, 4, 200, 0, 'UTC', 0)]",
    'utc_plus_0_mktime_misses': '[]',
    'utc_plus_0_fromtimestamp': "['2000-01-01T00:00:00', '2000-02-29T00:00:00', '2002-03-31T00:00:00', '2002-03-31T01:59:59', '2002-03-31T02:00:00', '2002-10-27T07:00:00', '2002-10-27T09:00:00', '2002-12-25T00:00:00', '2020-09-13T12:26:40', '2024-03-30T16:00:00', '2024-09-28T23:00:00', '2036-07-18T13:20:00']",
    'eastern_2007_rule_globals': "(('EST', 'EDT'), 18000, 14400, 1)",
    'eastern_2007_rule_localtime': "[(1999, 12, 31, 19, 0, 0, 4, 365, 0, 'EST', -18000), (2000, 2, 28, 19, 0, 0, 0, 59, 0, 'EST', -18000), (2002, 3, 30, 20, 0, 0, 5, 89, 1, 'EDT', -14400), (2002, 3, 30, 21, 59, 59, 5, 89, 1, 'EDT', -14400), (2002, 3, 30, 22, 0, 0, 5, 89, 1, 'EDT', -14400), (2002, 10, 27, 3, 0, 0, 6, 300, 1, 'EDT', -14400), (2002, 10, 27, 5, 0, 0, 6, 300, 1, 'EDT', -14400), (2002, 12, 24, 19, 0, 0, 1, 358, 0, 'EST', -18000), (2020, 9, 13, 8, 26, 40, 6, 257, 1, 'EDT', -14400), (2024, 3, 30, 12, 0, 0, 5, 90, 1, 'EDT', -14400), (2024, 9, 28, 19, 0, 0, 5, 272, 1, 'EDT', -14400), (2036, 7, 18, 9, 20, 0, 4, 200, 1, 'EDT', -14400)]",
    'eastern_2007_rule_mktime_misses': '[]',
    'eastern_2007_rule_fromtimestamp': "['1999-12-31T19:00:00', '2000-02-28T19:00:00', '2002-03-30T20:00:00', '2002-03-30T21:59:59', '2002-03-30T22:00:00', '2002-10-27T03:00:00', '2002-10-27T05:00:00', '2002-12-24T19:00:00', '2020-09-13T08:26:40', '2024-03-30T12:00:00', '2024-09-28T19:00:00', '2036-07-18T09:20:00']",
    'std_dst_east_globals': "(('STD', 'DST'), -3600, -7200, 1)",
    'std_dst_east_localtime': "[(2000, 1, 1, 1, 0, 0, 5, 1, 0, 'STD', 3600), (2000, 2, 29, 1, 0, 0, 1, 60, 0, 'STD', 3600), (2002, 3, 31, 1, 0, 0, 6, 90, 0, 'STD', 3600), (2002, 3, 31, 2, 59, 59, 6, 90, 0, 'STD', 3600), (2002, 3, 31, 3, 0, 0, 6, 90, 0, 'STD', 3600), (2002, 10, 27, 8, 0, 0, 6, 300, 0, 'STD', 3600), (2002, 10, 27, 10, 0, 0, 6, 300, 0, 'STD', 3600), (2002, 12, 25, 1, 0, 0, 2, 359, 0, 'STD', 3600), (2020, 9, 13, 14, 26, 40, 6, 257, 1, 'DST', 7200), (2024, 3, 30, 17, 0, 0, 5, 90, 0, 'STD', 3600), (2024, 9, 29, 1, 0, 0, 6, 273, 1, 'DST', 7200), (2036, 7, 18, 15, 20, 0, 4, 200, 1, 'DST', 7200)]",
    'std_dst_east_mktime_misses': '[]',
    'std_dst_east_fromtimestamp': "['2000-01-01T01:00:00', '2000-02-29T01:00:00', '2002-03-31T01:00:00', '2002-03-31T02:59:59', '2002-03-31T03:00:00', '2002-10-27T08:00:00', '2002-10-27T10:00:00', '2002-12-25T01:00:00', '2020-09-13T14:26:40', '2024-03-30T17:00:00', '2024-09-29T01:00:00', '2036-07-18T15:20:00']",
    'mountain_globals': "(('MST', 'MDT'), 25200, 21600, 1)",
    'mountain_localtime': "[(1999, 12, 31, 17, 0, 0, 4, 365, 0, 'MST', -25200), (2000, 2, 28, 17, 0, 0, 0, 59, 0, 'MST', -25200), (2002, 3, 30, 17, 0, 0, 5, 89, 0, 'MST', -25200), (2002, 3, 30, 18, 59, 59, 5, 89, 0, 'MST', -25200), (2002, 3, 30, 19, 0, 0, 5, 89, 0, 'MST', -25200), (2002, 10, 27, 1, 0, 0, 6, 300, 1, 'MDT', -21600), (2002, 10, 27, 2, 0, 0, 6, 300, 0, 'MST', -25200), (2002, 12, 24, 17, 0, 0, 1, 358, 0, 'MST', -25200), (2020, 9, 13, 6, 26, 40, 6, 257, 1, 'MDT', -21600), (2024, 3, 30, 9, 0, 0, 5, 90, 0, 'MST', -25200), (2024, 9, 28, 17, 0, 0, 5, 272, 1, 'MDT', -21600), (2036, 7, 18, 7, 20, 0, 4, 200, 1, 'MDT', -21600)]",
    'mountain_mktime_misses': '[]',
    'mountain_fromtimestamp': "['1999-12-31T17:00:00', '2000-02-28T17:00:00', '2002-03-30T17:00:00', '2002-03-30T18:59:59', '2002-03-30T19:00:00', '2002-10-27T01:00:00', '2002-10-27T02:00:00', '2002-12-24T17:00:00', '2020-09-13T06:26:40', '2024-03-30T09:00:00', '2024-09-28T17:00:00', '2036-07-18T07:20:00']",
    'fixed_east_globals': "(('MSK', 'MSK'), -10800, -10800, 0)",
    'fixed_east_localtime': "[(2000, 1, 1, 3, 0, 0, 5, 1, 0, 'MSK', 10800), (2000, 2, 29, 3, 0, 0, 1, 60, 0, 'MSK', 10800), (2002, 3, 31, 3, 0, 0, 6, 90, 0, 'MSK', 10800), (2002, 3, 31, 4, 59, 59, 6, 90, 0, 'MSK', 10800), (2002, 3, 31, 5, 0, 0, 6, 90, 0, 'MSK', 10800), (2002, 10, 27, 10, 0, 0, 6, 300, 0, 'MSK', 10800), (2002, 10, 27, 12, 0, 0, 6, 300, 0, 'MSK', 10800), (2002, 12, 25, 3, 0, 0, 2, 359, 0, 'MSK', 10800), (2020, 9, 13, 15, 26, 40, 6, 257, 0, 'MSK', 10800), (2024, 3, 30, 19, 0, 0, 5, 90, 0, 'MSK', 10800), (2024, 9, 29, 2, 0, 0, 6, 273, 0, 'MSK', 10800), (2036, 7, 18, 16, 20, 0, 4, 200, 0, 'MSK', 10800)]",
    'fixed_east_mktime_misses': '[]',
    'fixed_east_fromtimestamp': "['2000-01-01T03:00:00', '2000-02-29T03:00:00', '2002-03-31T03:00:00', '2002-03-31T04:59:59', '2002-03-31T05:00:00', '2002-10-27T10:00:00', '2002-10-27T12:00:00', '2002-12-25T03:00:00', '2020-09-13T15:26:40', '2024-03-30T19:00:00', '2024-09-29T02:00:00', '2036-07-18T16:20:00']",
    'fixed_west_globals': "(('EDT', 'EDT'), 14400, 14400, 0)",
    'fixed_west_localtime': "[(1999, 12, 31, 20, 0, 0, 4, 365, 0, 'EDT', -14400), (2000, 2, 28, 20, 0, 0, 0, 59, 0, 'EDT', -14400), (2002, 3, 30, 20, 0, 0, 5, 89, 0, 'EDT', -14400), (2002, 3, 30, 21, 59, 59, 5, 89, 0, 'EDT', -14400), (2002, 3, 30, 22, 0, 0, 5, 89, 0, 'EDT', -14400), (2002, 10, 27, 3, 0, 0, 6, 300, 0, 'EDT', -14400), (2002, 10, 27, 5, 0, 0, 6, 300, 0, 'EDT', -14400), (2002, 12, 24, 20, 0, 0, 1, 358, 0, 'EDT', -14400), (2020, 9, 13, 8, 26, 40, 6, 257, 0, 'EDT', -14400), (2024, 3, 30, 12, 0, 0, 5, 90, 0, 'EDT', -14400), (2024, 9, 28, 19, 0, 0, 5, 272, 0, 'EDT', -14400), (2036, 7, 18, 9, 20, 0, 4, 200, 0, 'EDT', -14400)]",
    'fixed_west_mktime_misses': '[]',
    'fixed_west_fromtimestamp': "['1999-12-31T20:00:00', '2000-02-28T20:00:00', '2002-03-30T20:00:00', '2002-03-30T21:59:59', '2002-03-30T22:00:00', '2002-10-27T03:00:00', '2002-10-27T05:00:00', '2002-12-24T20:00:00', '2020-09-13T08:26:40', '2024-03-30T12:00:00', '2024-09-28T19:00:00', '2036-07-18T09:20:00']",
    'quoted_julian_globals': "(('+0330', '+0430'), -12600, -16200, 1)",
    'quoted_julian_localtime': "[(2000, 1, 1, 3, 30, 0, 5, 1, 0, '+0330', 12600), (2000, 2, 29, 3, 30, 0, 1, 60, 0, '+0330', 12600), (2002, 3, 31, 4, 30, 0, 6, 90, 1, '+0430', 16200), (2002, 3, 31, 6, 29, 59, 6, 90, 1, '+0430', 16200), (2002, 3, 31, 6, 30, 0, 6, 90, 1, '+0430', 16200), (2002, 10, 27, 10, 30, 0, 6, 300, 0, '+0330', 12600), (2002, 10, 27, 12, 30, 0, 6, 300, 0, '+0330', 12600), (2002, 12, 25, 3, 30, 0, 2, 359, 0, '+0330', 12600), (2020, 9, 13, 16, 56, 40, 6, 257, 1, '+0430', 16200), (2024, 3, 30, 20, 30, 0, 5, 90, 1, '+0430', 16200), (2024, 9, 29, 2, 30, 0, 6, 273, 0, '+0330', 12600), (2036, 7, 18, 17, 50, 0, 4, 200, 1, '+0430', 16200)]",
    'quoted_julian_mktime_misses': '[]',
    'quoted_julian_fromtimestamp': "['2000-01-01T03:30:00', '2000-02-29T03:30:00', '2002-03-31T04:30:00', '2002-03-31T06:29:59', '2002-03-31T06:30:00', '2002-10-27T10:30:00', '2002-10-27T12:30:00', '2002-12-25T03:30:00', '2020-09-13T16:56:40', '2024-03-30T20:30:00', '2024-09-29T02:30:00', '2036-07-18T17:50:00']",
    'zero_based_days_globals': "(('XXX', 'YYY'), 10800, 7200, 1)",
    'zero_based_days_localtime': "[(1999, 12, 31, 21, 0, 0, 4, 365, 0, 'XXX', -10800), (2000, 2, 28, 21, 0, 0, 0, 59, 0, 'XXX', -10800), (2002, 3, 30, 22, 0, 0, 5, 89, 1, 'YYY', -7200), (2002, 3, 30, 23, 59, 59, 5, 89, 1, 'YYY', -7200), (2002, 3, 31, 0, 0, 0, 6, 90, 1, 'YYY', -7200), (2002, 10, 27, 5, 0, 0, 6, 300, 1, 'YYY', -7200), (2002, 10, 27, 7, 0, 0, 6, 300, 1, 'YYY', -7200), (2002, 12, 24, 21, 0, 0, 1, 358, 0, 'XXX', -10800), (2020, 9, 13, 10, 26, 40, 6, 257, 1, 'YYY', -7200), (2024, 3, 30, 14, 0, 0, 5, 90, 1, 'YYY', -7200), (2024, 9, 28, 21, 0, 0, 5, 272, 1, 'YYY', -7200), (2036, 7, 18, 11, 20, 0, 4, 200, 1, 'YYY', -7200)]",
    'zero_based_days_mktime_misses': '[]',
    'zero_based_days_fromtimestamp': "['1999-12-31T21:00:00', '2000-02-28T21:00:00', '2002-03-30T22:00:00', '2002-03-30T23:59:59', '2002-03-31T00:00:00', '2002-10-27T05:00:00', '2002-10-27T07:00:00', '2002-12-24T21:00:00', '2020-09-13T10:26:40', '2024-03-30T14:00:00', '2024-09-28T21:00:00', '2036-07-18T11:20:00']",
    'new_zealand_time_of_day_globals': "(('NZST', 'NZDT'), -43200, -46800, 1)",
    'new_zealand_time_of_day_localtime': "[(2000, 1, 1, 13, 0, 0, 5, 1, 1, 'NZDT', 46800), (2000, 2, 29, 13, 0, 0, 1, 60, 1, 'NZDT', 46800), (2002, 3, 31, 13, 0, 0, 6, 90, 1, 'NZDT', 46800), (2002, 3, 31, 14, 59, 59, 6, 90, 1, 'NZDT', 46800), (2002, 3, 31, 15, 0, 0, 6, 90, 1, 'NZDT', 46800), (2002, 10, 27, 20, 0, 0, 6, 300, 1, 'NZDT', 46800), (2002, 10, 27, 22, 0, 0, 6, 300, 1, 'NZDT', 46800), (2002, 12, 25, 13, 0, 0, 2, 359, 1, 'NZDT', 46800), (2020, 9, 14, 0, 26, 40, 0, 258, 0, 'NZST', 43200), (2024, 3, 31, 5, 0, 0, 6, 91, 1, 'NZDT', 46800), (2024, 9, 29, 12, 0, 0, 6, 273, 1, 'NZDT', 46800), (2036, 7, 19, 1, 20, 0, 5, 201, 0, 'NZST', 43200)]",
    'new_zealand_time_of_day_mktime_misses': '[]',
    'new_zealand_time_of_day_fromtimestamp': "['2000-01-01T13:00:00', '2000-02-29T13:00:00', '2002-03-31T13:00:00', '2002-03-31T14:59:59', '2002-03-31T15:00:00', '2002-10-27T20:00:00', '2002-10-27T22:00:00', '2002-12-25T13:00:00', '2020-09-14T00:26:40', '2024-03-31T05:00:00', '2024-09-29T12:00:00', '2036-07-19T01:20:00']",
    'central_europe_globals': "(('CET', 'CEST'), -3600, -7200, 1)",
    'central_europe_localtime': "[(2000, 1, 1, 1, 0, 0, 5, 1, 0, 'CET', 3600), (2000, 2, 29, 1, 0, 0, 1, 60, 0, 'CET', 3600), (2002, 3, 31, 1, 0, 0, 6, 90, 0, 'CET', 3600), (2002, 3, 31, 3, 59, 59, 6, 90, 1, 'CEST', 7200), (2002, 3, 31, 4, 0, 0, 6, 90, 1, 'CEST', 7200), (2002, 10, 27, 8, 0, 0, 6, 300, 0, 'CET', 3600), (2002, 10, 27, 10, 0, 0, 6, 300, 0, 'CET', 3600), (2002, 12, 25, 1, 0, 0, 2, 359, 0, 'CET', 3600), (2020, 9, 13, 14, 26, 40, 6, 257, 1, 'CEST', 7200), (2024, 3, 30, 17, 0, 0, 5, 90, 0, 'CET', 3600), (2024, 9, 29, 1, 0, 0, 6, 273, 1, 'CEST', 7200), (2036, 7, 18, 15, 20, 0, 4, 200, 1, 'CEST', 7200)]",
    'central_europe_mktime_misses': '[]',
    'central_europe_fromtimestamp': "['2000-01-01T01:00:00', '2000-02-29T01:00:00', '2002-03-31T01:00:00', '2002-03-31T03:59:59', '2002-03-31T04:00:00', '2002-10-27T08:00:00', '2002-10-27T10:00:00', '2002-12-25T01:00:00', '2020-09-13T14:26:40', '2024-03-30T17:00:00', '2024-09-29T01:00:00', '2036-07-18T15:20:00']",
}

# Instants on both sides of the changes each rule names in 2000-2002, plus
# a few ordinary ones.
_INSTANTS = (
    946684800, 951782400, 1017532800, 1017539999, 1017540000,
    1035702000, 1035709200, 1040774400, 1600000000, 1711814400,
    1727564400, 2100000000,
)

_SPECS = {
    'eastern_april': 'EST+05EDT,M4.1.0,M10.5.0',
    'victoria': 'AEST-10AEDT-11,M10.5.0,M3.5.0',
    'utc_plus_0': 'UTC+0',
    'eastern_2007_rule': 'EST+05EDT,M3.2.0,M11.1.0',
    'std_dst_east': 'STD-1DST,M4.1.0,M10.1.0',
    'mountain': 'MST+07MDT,M4.1.0,M10.5.0',
    'fixed_east': 'MSK-03',
    'fixed_west': 'EDT4',
    'quoted_julian': '<+0330>-3:30<+0430>,J79/24,J263/24',
    'zero_based_days': 'XXX3YYY,J60/2,300/3',
    'new_zealand_time_of_day': 'NZST-12NZDT,M9.5.0,M4.1.0/3',
    'central_europe': 'CET-1CEST,M3.5.0,M10.5.0/3',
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


def _globals():
    return (tuple(time.tzname), time.timezone, time.altzone, time.daylight)


def _localtimes():
    out = []
    for t in _INSTANTS:
        lt = time.localtime(t)
        out.append(tuple(lt) + (lt.tm_zone, lt.tm_gmtoff))
    return out


def _round_trips():
    return [t for t in _INSTANTS if time.mktime(time.localtime(t)) != t]


def _fromtimestamps():
    return [datetime.datetime.fromtimestamp(t).isoformat() for t in _INSTANTS]


def _test_tzset():
    # CPython's own test_time.test_tzset, in order: UTC, then Eastern, then
    # Victoria, each read as it asserts them.
    xmas2002 = 1040774400.0
    out = []
    out.append(_under('UTC+0', lambda: (
        time.gmtime(xmas2002) == time.localtime(xmas2002),
        time.daylight, time.timezone, time.localtime(xmas2002).tm_isdst)))
    out.append(_under('EST+05EDT,M4.1.0,M10.5.0', lambda: (
        time.gmtime(xmas2002) != time.localtime(xmas2002), tuple(time.tzname),
        time.daylight, time.timezone, time.altzone,
        time.localtime(xmas2002).tm_isdst)))
    out.append(_under('AEST-10AEDT-11,M10.5.0,M3.5.0', lambda: (
        time.gmtime(xmas2002) != time.localtime(xmas2002), tuple(time.tzname),
        time.daylight, time.timezone, time.altzone,
        time.localtime(xmas2002).tm_isdst)))
    return out


def _restored():
    # Back in the zone the run started in, the globals are what they were.
    before = _globals()
    _under('AEST-10AEDT-11,M10.5.0,M3.5.0', _globals)
    return _globals() == before


CHECKS = [('test_time_test_tzset', _test_tzset), ('restored', _restored)]
for _key, _spec in _SPECS.items():
    CHECKS.append((_key + '_globals', lambda s=_spec: _under(s, _globals)))
    CHECKS.append((_key + '_localtime', lambda s=_spec: _under(s, _localtimes)))
    CHECKS.append((_key + '_mktime_misses', lambda s=_spec: _under(s, _round_trips)))
    CHECKS.append((_key + '_fromtimestamp', lambda s=_spec: _under(s, _fromtimestamps)))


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

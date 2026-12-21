"""time's functions read their arguments as CPython's do (#2895, #2896, #2897).

gmtime, localtime and ctime take a timestamp that may be None (now), a float
(floored, so -1.5 is a second before -1) or an integer.  Grail sent
``truncated'' to whatever came, so None ended the program with a Smalltalk
error no ``except'' catches, and -1.5 rounded the wrong way.  NaN, a value no
64-bit time_t holds, and a year the C library cannot break up are each
CPython's own exception.  gmtime did its calendar through GemStone's
DateTime, which holds only the years 1 to a few thousand.

sleep takes a float or an integer through __index__, and anything else is a
TypeError naming both; sleep('a') was float('a')'s ValueError.  asctime
pads the day with a space and formats local time when given no argument.
get_clock_info was missing.

Only what is the same on every platform is checked: errno by name, and no
value of the local zone.  Every EXPECTED value was produced by running this
file under CPython 3.14 (``--emit''), not written by hand.
"""

import errno
import sys
import time

EXPECTED = {
    'gmtime_none': "'struct_time'",
    'localtime_none': "'struct_time'",
    'ctime_none': '24',
    'gmtime_negative_float_floors': '(1969, 12, 31, 23, 59, 58)',
    'gmtime_float_floors': '(1970, 1, 1, 0, 0, 1)',
    'gmtime_bool': '(1970, 1, 1, 0, 0, 1)',
    'gmtime_epoch': '(1970, 1, 1, 0, 0, 0, 3, 1, 0)',
    'gmtime_nan': 'raised ValueError: Invalid value NaN (not a number)',
    'gmtime_inf': 'raised OverflowError: timestamp out of range for platform time_t',
    'gmtime_1e200': 'raised OverflowError: timestamp out of range for platform time_t',
    'gmtime_minus_1e200': 'raised OverflowError: timestamp out of range for platform time_t',
    'gmtime_2_63': 'raised OverflowError: timestamp out of range for platform time_t',
    'gmtime_2_60': "('OSError', 'EOVERFLOW')",
    'localtime_2_60': "'OSError'",
    'ctime_2_60': "'OSError'",
    'localtime_nan': 'raised ValueError: Invalid value NaN (not a number)',
    'ctime_nan': 'raised ValueError: Invalid value NaN (not a number)',
    'ctime_minus_1e200': 'raised OverflowError: timestamp out of range for platform time_t',
    'gmtime_str': "raised TypeError: 'str' object cannot be interpreted as an integer",
    'gmtime_complex': "raised TypeError: 'complex' object cannot be interpreted as an integer",
    'gmtime_last_day_of_year_0': '(0, 12, 31, 0, 0, 0, 6, 366, 0)',
    'gmtime_year_0': '(0, 1, 1, 0, 0, 0, 5, 1, 0)',
    'gmtime_minus_1e11': '(-1199, 2, 15, 14, 13, 20, 3, 46, 0)',
    'gmtime_1e11': '(5138, 11, 16, 9, 46, 40, 2, 320, 0)',
    'gmtime_2_40': '(36812, 2, 20, 0, 36, 16, 0, 51, 0)',
    'gmtime_9999': '(9999, 12, 31, 23, 59, 59, 4, 365, 0)',
    'gmtime_year_1': '(1, 1, 1, 0, 0, 0, 0, 1, 0)',
    'gmtime_leap_day_1600': '(1600, 2, 29, 0, 0, 0, 1, 60, 0)',
    'gmtime_after_leap_day_1900': '(1900, 3, 1, 0, 0, 0, 3, 60, 0)',
    'asctime_year_1': "'Mon Jan  1 00:00:00 1'",
    'asctime_epoch': "'Thu Jan  1 00:00:00 1970'",
    'asctime_2000': "'Sat Jan  1 00:00:00 2000'",
    'asctime_minus_1e11': "'Thu Feb 15 14:13:20 -1199'",
    'asctime_no_argument_is_local': 'True',
    'ctime_is_asctime_of_localtime': 'True',
    'sleep_minus_1': 'raised ValueError: sleep length must be non-negative',
    'sleep_minus_tenth': 'raised ValueError: sleep length must be non-negative',
    'sleep_str': "raised TypeError: 'str' object cannot be interpreted as an integer or float",
    'sleep_list': "raised TypeError: 'list' object cannot be interpreted as an integer or float",
    'sleep_complex': "raised TypeError: 'complex' object cannot be interpreted as an integer or float",
    'sleep_fraction': "raised TypeError: 'fractions.Fraction' object cannot be interpreted as an integer or float",
    'sleep_decimal': "raised TypeError: 'decimal.Decimal' object cannot be interpreted as an integer or float",
    'sleep_nan': 'raised ValueError: Invalid value NaN (not a number)',
    'sleep_inf': 'raised OverflowError: timestamp out of range for C PyTime_t',
    'sleep_2_70': 'raised OverflowError: timestamp out of range for C PyTime_t',
    'sleep_zero_and_tiny': '[None, None, None, None, None]',
    'sleep_index': 'None',
    'clock_time': "(['implementation', 'monotonic', 'adjustable', 'resolution'], 'str', False, True, 'float', True)",
    'clock_monotonic': "(['implementation', 'monotonic', 'adjustable', 'resolution'], 'str', True, False, 'float', True)",
    'clock_perf_counter': "(['implementation', 'monotonic', 'adjustable', 'resolution'], 'str', True, False, 'float', True)",
    'clock_process_time': "(['implementation', 'monotonic', 'adjustable', 'resolution'], 'str', True, False, 'float', True)",
    'clock_namespace_type': "'SimpleNamespace'",
    'clock_unknown': 'raised ValueError: unknown clock',
    'clock_not_str': 'raised TypeError: get_clock_info() argument 1 must be str, not int',
}


def _fields(t, n=9):
    return tuple(t)[:n]


def _os_error(func, arg, with_errno=False):
    try:
        func(arg)
    except OSError as exc:
        if with_errno:
            return type(exc).__name__, errno.errorcode.get(exc.errno)
        return type(exc).__name__
    return 'no error'


def _clock(name):
    info = time.get_clock_info(name)
    return (list(vars(info)), type(info.implementation).__name__,
            info.monotonic, info.adjustable,
            type(info.resolution).__name__, 0.0 < info.resolution <= 1.0)


class _Index:
    def __index__(self):
        return 0


def _sleep_fraction():
    import fractions
    return time.sleep(fractions.Fraction(1, 100))


def _sleep_decimal():
    import decimal
    return time.sleep(decimal.Decimal('0.01'))


def _asctime_no_argument_is_local():
    # The clock may tick between the two reads; try again when it does.
    for _ in range(5):
        before = time.asctime(time.localtime())
        now = time.asctime()
        if before == now:
            return True
    return False


def _ctime_is_asctime_of_localtime():
    t = 1700000000.75
    return time.ctime(t) == time.asctime(time.localtime(t))


CHECKS = [
    ('gmtime_none', lambda: type(time.gmtime(None)).__name__),
    ('localtime_none', lambda: type(time.localtime(None)).__name__),
    ('ctime_none', lambda: len(time.ctime(None))),
    ('gmtime_negative_float_floors', lambda: _fields(time.gmtime(-1.5), 6)),
    ('gmtime_float_floors', lambda: _fields(time.gmtime(1.9), 6)),
    ('gmtime_bool', lambda: _fields(time.gmtime(True), 6)),
    ('gmtime_epoch', lambda: _fields(time.gmtime(0))),
    ('gmtime_nan', lambda: time.gmtime(float('nan'))),
    ('gmtime_inf', lambda: time.gmtime(float('inf'))),
    ('gmtime_1e200', lambda: time.gmtime(1e200)),
    ('gmtime_minus_1e200', lambda: time.gmtime(-1e200)),
    ('gmtime_2_63', lambda: time.gmtime(2 ** 63)),
    ('gmtime_2_60', lambda: _os_error(time.gmtime, 2 ** 60, True)),
    ('localtime_2_60', lambda: _os_error(time.localtime, 2 ** 60)),
    ('ctime_2_60', lambda: _os_error(time.ctime, 2 ** 60)),
    ('localtime_nan', lambda: time.localtime(float('nan'))),
    ('ctime_nan', lambda: time.ctime(float('nan'))),
    ('ctime_minus_1e200', lambda: time.ctime(-1e200)),
    ('gmtime_str', lambda: time.gmtime('x')),
    ('gmtime_complex', lambda: time.gmtime(2.5j)),
    ('gmtime_last_day_of_year_0', lambda: _fields(time.gmtime(-62135596800 - 86400))),
    ('gmtime_year_0', lambda: _fields(time.gmtime(-62135596800 - 86400 * 366))),
    ('gmtime_minus_1e11', lambda: _fields(time.gmtime(-10 ** 11))),
    ('gmtime_1e11', lambda: _fields(time.gmtime(10 ** 11))),
    ('gmtime_2_40', lambda: _fields(time.gmtime(2 ** 40))),
    ('gmtime_9999', lambda: _fields(time.gmtime(253402300799))),
    ('gmtime_year_1', lambda: _fields(time.gmtime(-62135596800))),
    ('gmtime_leap_day_1600', lambda: _fields(time.gmtime(-11670912000 - 86400))),
    ('gmtime_after_leap_day_1900', lambda: _fields(time.gmtime(-2203891200))),
    ('asctime_year_1', lambda: time.asctime((1,) + (0,) * 8)),
    ('asctime_epoch', lambda: time.asctime(time.gmtime(0))),
    ('asctime_2000', lambda: time.asctime((2000, 1, 1, 0, 0, 0, 5, 1, 0))),
    ('asctime_minus_1e11', lambda: time.asctime(time.gmtime(-10 ** 11))),
    ('asctime_no_argument_is_local', _asctime_no_argument_is_local),
    ('ctime_is_asctime_of_localtime', _ctime_is_asctime_of_localtime),
    ('sleep_minus_1', lambda: time.sleep(-1)),
    ('sleep_minus_tenth', lambda: time.sleep(-0.1)),
    ('sleep_str', lambda: time.sleep('a')),
    ('sleep_list', lambda: time.sleep([])),
    ('sleep_complex', lambda: time.sleep(complex(0, 0))),
    ('sleep_fraction', _sleep_fraction),
    ('sleep_decimal', _sleep_decimal),
    ('sleep_nan', lambda: time.sleep(float('nan'))),
    ('sleep_inf', lambda: time.sleep(float('inf'))),
    ('sleep_2_70', lambda: time.sleep(2 ** 70)),
    ('sleep_zero_and_tiny', lambda: [time.sleep(v) for v in (0, 0.0, -0.0, 1e-100, False)]),
    ('sleep_index', lambda: time.sleep(_Index())),
    ('clock_time', lambda: _clock('time')),
    ('clock_monotonic', lambda: _clock('monotonic')),
    ('clock_perf_counter', lambda: _clock('perf_counter')),
    ('clock_process_time', lambda: _clock('process_time')),
    ('clock_namespace_type', lambda: type(time.get_clock_info('time')).__name__),
    ('clock_unknown', lambda: time.get_clock_info('xxx')),
    ('clock_not_str', lambda: time.get_clock_info(1)),
]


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

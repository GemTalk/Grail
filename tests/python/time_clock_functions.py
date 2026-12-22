"""time's clock functions and CLOCK_* constants exist (#2981).

Grail's time had no clock_gettime, clock_gettime_ns, clock_getres,
clock_settime, clock_settime_ns, thread_time or thread_time_ns, and none of
the CLOCK_* ids they take, so test_time skipped six tests -- and on Linux,
where CPython guarantees thread_time, failed test_thread_time.

The ids are the platform's own: each platform's names and numbers are in
_PLATFORM_CLOCKS, and a check answers True when this platform's match, so
EXPECTED is one answer on Darwin and Linux alike.  For the same reason no
check sets a clock that can be set: CI may run as root, so clock_settime is
only ever handed CLOCK_MONOTONIC, which no process can set -- refused after
the arguments are converted, so the conversions are still checked.  The
refusal is EINVAL from a bare kernel and EPERM inside a container, where
Docker's default seccomp profile refuses clock_settime before the kernel
reads the id (CI's SUnit jobs run in one), so a check records only that the
call was refused, with the error class that errno maps to.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit''), not written by hand.
"""

import errno
import sys
import time

EXPECTED = {
    'functions': '[True, True, True, True, True, True, True]',
    'constants_are_the_platforms': 'True',
    'every_constant_is_a_clock': 'True',
    'realtime_is_the_wall_clock': 'True',
    'gettime_ns_agrees': "('int', True)",
    'monotonic_does_not_go_back': 'True',
    'getres': "('float', True)",
    'getres_as_cpython_computes_it': 'True',
    'thread_time_types': "('float', 'int')",
    'thread_time_skips_sleep': 'True',
    'thread_time_counts_work': 'True',
    'thread_time_info': "('clock_gettime(CLOCK_THREAD_CPUTIME_ID)', True, False, True)",
    'gettime_takes_index': "'float'",
    'gettime_refuses_str': 'raised TypeError: clk_id should be integer, not str',
    'gettime_refuses_float': 'raised TypeError: clk_id should be integer, not float',
    'gettime_refuses_2_40': 'raised TypeError: clk_id should be integer, not int',
    'gettime_ns_refuses_none': 'raised TypeError: clk_id should be integer, not NoneType',
    'gettime_unknown_clock': 'raised OSError: [Errno 22] Invalid argument',
    'getres_takes_bool': "'float'",
    'getres_unknown_clock': 'raised OSError: [Errno 22] Invalid argument',
    'getres_refuses_str': "raised TypeError: 'str' object cannot be interpreted as an integer",
    'getres_refuses_2_40': 'raised OverflowError: signed integer is greater than maximum',
    'getres_refuses_below_int_min': 'raised OverflowError: signed integer is less than minimum',
    'settime_monotonic': "'refused'",
    'settime_takes_index_time': "'refused'",
    'settime_refuses_str_time': "raised TypeError: 'str' object cannot be interpreted as an integer or float",
    'settime_refuses_nan': 'raised ValueError: Invalid value NaN (not a number)',
    'settime_refuses_inf': 'raised OverflowError: timestamp out of range for C PyTime_t',
    'settime_refuses_huge': 'raised OverflowError: timestamp out of range for C PyTime_t',
    'settime_refuses_str_clock': "raised TypeError: 'str' object cannot be interpreted as an integer",
    'settime_ns_monotonic': "'refused'",
    'settime_ns_takes_bool': "'refused'",
    'settime_ns_refuses_float': 'raised TypeError: expect int, got float',
    'settime_ns_refuses_index': 'raised TypeError: expect int, got _Index',
    'settime_ns_refuses_huge': 'raised OverflowError: timestamp out of range for C PyTime_t',
}

_PLATFORM_CLOCKS = {
    'darwin': {
        'CLOCK_REALTIME': 0, 'CLOCK_MONOTONIC_RAW': 4,
        'CLOCK_MONOTONIC_RAW_APPROX': 5, 'CLOCK_MONOTONIC': 6,
        'CLOCK_UPTIME_RAW': 8, 'CLOCK_UPTIME_RAW_APPROX': 9,
        'CLOCK_PROCESS_CPUTIME_ID': 12, 'CLOCK_THREAD_CPUTIME_ID': 16,
    },
    'linux': {
        'CLOCK_REALTIME': 0, 'CLOCK_MONOTONIC': 1,
        'CLOCK_PROCESS_CPUTIME_ID': 2, 'CLOCK_THREAD_CPUTIME_ID': 3,
        'CLOCK_MONOTONIC_RAW': 4, 'CLOCK_BOOTTIME': 7, 'CLOCK_TAI': 11,
    },
}

_FUNCTIONS = ('clock_gettime', 'clock_gettime_ns', 'clock_getres',
              'clock_settime', 'clock_settime_ns', 'thread_time',
              'thread_time_ns')


class _Index:
    def __init__(self, value):
        self.value = value

    def __index__(self):
        return self.value


def _clocks():
    return {n: getattr(time, n) for n in dir(time) if n.startswith('CLOCK_')}


def _every_clock_reads():
    return sorted(type(time.clock_gettime(v)).__name__ for v in _clocks().values()) \
        == ['float'] * len(_clocks())


def _thread_time_skips_sleep():
    start = time.thread_time()
    time.sleep(0.2)
    return time.thread_time() - start < 0.1


def _thread_time_counts_work():
    start = time.thread_time_ns()
    total = 0
    for i in range(200000):
        total += i
    return time.thread_time_ns() > start


def _thread_time_info():
    info = time.get_clock_info('thread_time')
    return (info.implementation, info.monotonic, info.adjustable,
            info.resolution == time.clock_getres(time.CLOCK_THREAD_CPUTIME_ID))


def _getres_as_cpython_computes_it():
    # On a Mac CLOCK_REALTIME's resolution is 1000ns, and CPython's
    # tv_sec + tv_nsec * 1e-9 makes that 1.0000000000000002e-06, not 1e-06.
    res = time.clock_getres(time.CLOCK_REALTIME)
    return res == {'darwin': 1.0000000000000002e-06}.get(sys.platform, res)


MONO = time.CLOCK_MONOTONIC if hasattr(time, 'CLOCK_MONOTONIC') else None


def _refused(call):
    """'refused' when call raises the error a clock that cannot be set
    answers: OSError with EINVAL from the kernel, or PermissionError with
    EPERM from a seccomp filter.  Any other error is raised, so a bad
    argument still shows its own TypeError, ValueError or OverflowError."""
    try:
        call()
    except OSError as exc:
        if (exc.errno == errno.EINVAL and type(exc) is OSError
                or exc.errno == errno.EPERM and type(exc) is PermissionError):
            return 'refused'
        raise
    return 'not refused'

CHECKS = [
    ('functions', lambda: [hasattr(time, n) for n in _FUNCTIONS]),
    ('constants_are_the_platforms', lambda: _clocks() == _PLATFORM_CLOCKS.get(sys.platform)),
    ('every_constant_is_a_clock', _every_clock_reads),
    ('realtime_is_the_wall_clock',
     lambda: abs(time.clock_gettime(time.CLOCK_REALTIME) - time.time()) < 1.0),
    ('gettime_ns_agrees',
     lambda: (type(time.clock_gettime_ns(time.CLOCK_REALTIME)).__name__,
              abs(time.clock_gettime_ns(time.CLOCK_REALTIME) - time.time_ns()) < 10 ** 9)),
    ('monotonic_does_not_go_back',
     lambda: time.clock_gettime(MONO) <= time.clock_gettime(MONO)),
    ('getres', lambda: (type(time.clock_getres(time.CLOCK_REALTIME)).__name__,
                        0.0 < time.clock_getres(time.CLOCK_REALTIME) <= 1.0)),
    ('getres_as_cpython_computes_it', _getres_as_cpython_computes_it),
    ('thread_time_types', lambda: (type(time.thread_time()).__name__,
                                   type(time.thread_time_ns()).__name__)),
    ('thread_time_skips_sleep', _thread_time_skips_sleep),
    ('thread_time_counts_work', _thread_time_counts_work),
    ('thread_time_info', _thread_time_info),
    ('gettime_takes_index',
     lambda: type(time.clock_gettime(_Index(time.CLOCK_REALTIME))).__name__),
    ('gettime_refuses_str', lambda: time.clock_gettime('a')),
    ('gettime_refuses_float', lambda: time.clock_gettime(1.5)),
    ('gettime_refuses_2_40', lambda: time.clock_gettime(2 ** 40)),
    ('gettime_ns_refuses_none', lambda: time.clock_gettime_ns(None)),
    ('gettime_unknown_clock', lambda: time.clock_gettime(999)),
    ('getres_takes_bool', lambda: type(time.clock_getres(False)).__name__),
    ('getres_unknown_clock', lambda: time.clock_getres(999)),
    ('getres_refuses_str', lambda: time.clock_getres('a')),
    ('getres_refuses_2_40', lambda: time.clock_getres(2 ** 40)),
    ('getres_refuses_below_int_min', lambda: time.clock_getres(-2 ** 31 - 1)),
    ('settime_monotonic', lambda: _refused(lambda: time.clock_settime(MONO, 0))),
    ('settime_takes_index_time', lambda: _refused(lambda: time.clock_settime(MONO, _Index(0)))),
    ('settime_refuses_str_time', lambda: time.clock_settime(MONO, 'x')),
    ('settime_refuses_nan', lambda: time.clock_settime(MONO, float('nan'))),
    ('settime_refuses_inf', lambda: time.clock_settime(MONO, float('inf'))),
    ('settime_refuses_huge', lambda: time.clock_settime(MONO, 2 ** 62)),
    ('settime_refuses_str_clock', lambda: time.clock_settime('a', 0)),
    ('settime_ns_monotonic', lambda: _refused(lambda: time.clock_settime_ns(MONO, 0))),
    ('settime_ns_takes_bool', lambda: _refused(lambda: time.clock_settime_ns(MONO, True))),
    ('settime_ns_refuses_float', lambda: time.clock_settime_ns(MONO, 1.5)),
    ('settime_ns_refuses_index', lambda: time.clock_settime_ns(MONO, _Index(0))),
    ('settime_ns_refuses_huge', lambda: time.clock_settime_ns(MONO, 2 ** 63)),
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

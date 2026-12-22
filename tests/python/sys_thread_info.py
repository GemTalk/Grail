"""``sys.thread_info.name`` is ``'pthread'``, as CPython's is on every POSIX
platform.

CPython's PyThread_GetInfo (Python/thread.c) names the thread API it was built
on: ``'nt'`` on Windows and ``'pthread'`` wherever ``_POSIX_THREADS`` is
defined, which is every platform GemStone runs on.  Grail answered None, which
test_sys's test_thread_info allows on macOS but not on Linux, where it requires
``'pthread'``: the one failure in CI's test_sys row.

``lock`` and ``version`` stay unknown (None).  CPython's own differ by platform
(``'semaphore'`` on Linux, ``'mutex+cond'`` on macOS; glibc's version or None),
so those checks ask only what every platform answers.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def observe(f):
    try:
        return f()
    except Exception as e:
        return 'raised %s: %s' % (type(e).__name__, e)


info = sys.thread_info

RESULTS = {}

RESULTS['name'] = observe(lambda: info.name)
RESULTS['name by index'] = observe(lambda: info[0])
RESULTS['name as unpacked'] = observe(lambda: tuple(info)[0])
RESULTS['length'] = observe(lambda: len(info))
RESULTS['a tuple'] = observe(lambda: isinstance(info, tuple))
RESULTS['lock is one CPython names'] = observe(
    lambda: info.lock in ('semaphore', 'mutex+cond', None))
RESULTS['version is a str or None'] = observe(
    lambda: info.version is None or isinstance(info.version, str))
RESULTS['repr names pthread'] = observe(
    lambda: repr(info).startswith("sys.thread_info(name='pthread', lock="))
RESULTS['test_sys on Linux'] = observe(
    lambda: info.name in ('nt', 'pthread', 'pthread-stubs', 'solaris', None)
    and info.name == 'pthread')

EXPECTED = {
    'name': 'pthread',
    'name by index': 'pthread',
    'name as unpacked': 'pthread',
    'length': 3,
    'a tuple': True,
    'lock is one CPython names': True,
    'version is a str or None': True,
    'repr names pthread': True,
    'test_sys on Linux': True,
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
